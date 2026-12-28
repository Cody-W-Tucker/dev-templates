import posixpath
import re
import sys
import tomllib
from pathlib import Path

MAX_README_LINES = 40
MAX_SENTENCE_WORDS = 35
MAX_ITEM_WORDS = 65

LINK_RE = re.compile(r"!?\[([^\]]*)\]\(([^)]+)\)")
INLINE_CODE_RE = re.compile(r"`([^`]+)`")
URL_RE = re.compile(r"https?://[^\s`)\]>]+")
FENCE_RE = re.compile(r"^(\s*)(`{3,}|~{3,})(.*)$")
NUMBERED_LIST_RE = re.compile(r"^\s*\d+[.)](?:\s+|$)")
BULLET_RE = re.compile(r"^(\s*)[-*+]\s+(.*)$")
GAP_NODE_RE = re.compile(r"[\[({]+\s*\"?\s*GAP:[^\n]*")
GAP_STYLED_RE = re.compile(r"GAP:[^\n]*?[\])}]+:::gap\b")
GAP_CLASS_RE = re.compile(
    r"^\s*classDef\s+gap\s+stroke:#d33,stroke-width:3px,color:#d33\b", re.MULTILINE
)
H2_RE = re.compile(r"^##\s+(.+?)\s*$")
TABLE_SEP_RE = re.compile(r"^\s*\|?(?:\s*:?-{3,}:?\s*\|)+\s*$")
WORD_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9'_-]*")

OPERATOR_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("systemctl", re.compile(r"\bsystemctl\b")),
    ("journalctl", re.compile(r"\bjournalctl\b")),
    ("sops edit", re.compile(r"\bsops\b(?:\s+-\S+(?:\s+\S+)?)*\s+edit\b")),
    ("git revert", re.compile(r"\bgit\b(?:\s+-\S+(?:\s+\S+)?)*\s+revert\b")),
    ("curl http", re.compile(r"\bcurl\b(?:\s+-\S+(?:\s+\S+)?)*\s+[\"'`]?https?://")),
)


def strip_blockquote(line: str) -> tuple[str, bool]:
    stripped = re.sub(r"^\s*(?:> ?)+", "", line)
    return stripped, stripped != line


def count_words(text: str) -> int:
    cleaned = LINK_RE.sub(r"\1", text)
    cleaned = INLINE_CODE_RE.sub(lambda m: m.group(1), cleaned)
    cleaned = URL_RE.sub("link", cleaned)
    return len(WORD_RE.findall(cleaned))


ABBR_ALWAYS = (
    r"e\.g|i\.e|dr|mr|mrs|ms|prof|sr|jr|st|vs|cf|viz|approx|dept"
)
ABBR_CONDITIONAL = r"etc|fig|al|inc|ltd|corp"


def _protect_abbreviations(text: str) -> str:
    placeholder = "\x00"

    def following_continues(s: str, end: int) -> bool:
        rest = s[end:].lstrip()
        return bool(rest) and (
            rest[0].islower() or rest[0].isdigit() or rest[0] in "(["
        )

    def always_repl(m: re.Match[str]) -> str:
        return m.group(0).replace(".", placeholder)

    def conditional_repl(m: re.Match[str]) -> str:
        if following_continues(m.string, m.end()):
            return m.group(0).replace(".", placeholder)
        return m.group(0)

    text = re.sub(
        rf"\b(?:{ABBR_ALWAYS})\.", always_repl, text, flags=re.IGNORECASE
    )
    text = re.sub(
        rf"\b(?:{ABBR_CONDITIONAL})\.", conditional_repl, text, flags=re.IGNORECASE
    )

    def acronym_repl(m: re.Match[str]) -> str:
        token = m.group(0)
        if following_continues(m.string, m.end()):
            return token.replace(".", placeholder)
        return token[:-1].replace(".", placeholder) + "."

    text = re.sub(r"(?:\b[A-Za-z]\.){2,}", acronym_repl, text)

    def initial_repl(m: re.Match[str]) -> str:
        if following_continues(m.string, m.end()):
            return m.group(1) + placeholder
        return m.group(0)

    text = re.sub(r"\b([A-Za-z])\.", initial_repl, text)
    return text


def split_sentences(paragraph: str) -> list[str]:
    normalized = LINK_RE.sub(r"\1", paragraph)
    normalized = INLINE_CODE_RE.sub(
        lambda m: m.group(1).replace(".", " "), normalized
    )
    normalized = URL_RE.sub("link", normalized)
    normalized = _protect_abbreviations(normalized)
    normalized = re.sub(r"(?<=\w)\.(?=\w)", " ", normalized)
    closers = "\"'\u201d\u2019)]}*_~`"
    parts: list[str] = []
    start = 0
    i = 0
    n = len(normalized)
    while i < n:
        if normalized[i] in ".!?":
            j = i
            while j < n and normalized[j] in ".!?":
                j += 1
            k = j
            while k < n and normalized[k] in closers:
                k += 1
            if k >= n:
                parts.append(normalized[start:k])
                start = k
                i = k
                continue
            if normalized[k].isspace():
                parts.append(normalized[start:k])
                start = k
                i = k
                continue
            i = j
            continue
        i += 1
    if start < n:
        parts.append(normalized[start:])
    return [
        part.replace("\x00", ".").strip() for part in parts if part.strip()
    ]


def normalize_heading(text: str) -> str:
    normalized = text.strip()
    normalized = re.sub(r"\s*#+\s*$", "", normalized)
    for curly in "\u2019\u2018\u02bc`\u00b4":
        normalized = normalized.replace(curly, "'")
    return re.sub(r"\s+", " ", normalized).strip()


def split_table_cells(stripped: str) -> list[str]:
    cells: list[str] = []
    current: list[str] = []
    in_code = False
    code_run = 0
    i = 0
    n = len(stripped)
    while i < n:
        ch = stripped[i]
        if ch == "\\" and i + 1 < n:
            current.append(stripped[i + 1])
            i += 2
            continue
        if ch == "`":
            j = i
            while j < n and stripped[j] == "`":
                j += 1
            run = j - i
            if not in_code:
                in_code = True
                code_run = run
            elif run == code_run:
                in_code = False
                code_run = 0
            current.append(stripped[i:j])
            i = j
            continue
        if ch == "|" and not in_code:
            cells.append("".join(current))
            current = []
            i += 1
            continue
        current.append(ch)
        i += 1
    cells.append("".join(current))
    if stripped.startswith("|") and cells and not cells[0].strip():
        cells.pop(0)
    if cells and not cells[-1].strip() and len(stripped) > 1 and stripped.rstrip().endswith("|") and not stripped.rstrip().endswith("\\|") and not in_code:
        cells.pop()
    return [cell.strip() for cell in cells]


def summary_pages(summary_path: Path) -> set[str]:
    pages: set[str] = set()
    text = summary_path.read_text(encoding="utf-8")
    for _, target in LINK_RE.findall(text):
        path = target.split("#", 1)[0].strip()
        if not path or path.startswith(("http://", "https://", "mailto:")):
            continue
        pages.add(posixpath.normpath(path))
    return pages


LINK_TOKEN_RE = re.compile(r"(!?)\[[^\]]*\]\(([^)]+)\)")
INLINE_CODE_SPAN_RE = re.compile(r"(`+)(.+?)\1")


def extract_repo_links(rel: str, lines: list[str]) -> list[str]:
    targets: list[str] = []
    page_repo_dir = posixpath.dirname(posixpath.join("docs/src", rel))
    in_fence = False
    fence_char = ""
    fence_len = 0
    for raw_line in lines:
        line, _ = strip_blockquote(raw_line)
        fence_match = FENCE_RE.match(line)
        if fence_match:
            marker = fence_match.group(2)
            info = fence_match.group(3).strip()
            if not in_fence:
                in_fence = True
                fence_char = marker[0]
                fence_len = len(marker)
            elif marker[0] == fence_char and len(marker) >= fence_len and not info:
                in_fence = False
                fence_char = ""
                fence_len = 0
            continue
        if in_fence:
            continue
        without_code = INLINE_CODE_SPAN_RE.sub(" ", line)
        for is_image, raw_target in LINK_TOKEN_RE.findall(without_code):
            if is_image:
                continue
            raw = raw_target.strip()
            if raw.startswith("<"):
                end = raw.find(">")
                target = raw[1:end] if end != -1 else raw.strip("<>")
            else:
                target = raw.split()[0] if raw.split() else ""
            target = target.split("#", 1)[0].strip()
            if not target or target.startswith(
                ("http://", "https://", "mailto:", "/", "#")
            ):
                continue
            normalized = posixpath.normpath(posixpath.join(page_repo_dir, target))
            if normalized in (".", "") or normalized.startswith("../") or normalized == "..":
                continue
            if normalized == "docs/src" or normalized.startswith("docs/src/"):
                continue
            targets.append(normalized)
    return targets


def extract_lives_in_links(rel: str, lines: list[str]) -> list[str]:
    cells_lines: list[str] = []
    in_fence = False
    fence_char = ""
    fence_len = 0
    in_table = False
    lives_in_cols: list[int] = []
    for raw_line in lines:
        line, _ = strip_blockquote(raw_line)
        fence_match = FENCE_RE.match(line)
        if fence_match:
            marker = fence_match.group(2)
            info = fence_match.group(3).strip()
            if not in_fence:
                in_fence = True
                fence_char = marker[0]
                fence_len = len(marker)
                in_table = False
                lives_in_cols = []
            elif marker[0] == fence_char and len(marker) >= fence_len and not info:
                in_fence = False
                fence_char = ""
                fence_len = 0
            continue
        if in_fence:
            continue
        stripped = line.strip()
        if not stripped.startswith("|"):
            in_table = False
            lives_in_cols = []
            continue
        if TABLE_SEP_RE.match(stripped):
            continue
        cells = split_table_cells(stripped)
        if not in_table:
            in_table = True
            lives_in_cols = [
                i
                for i, cell in enumerate(cells)
                if cell.strip().strip("*`_").lower() == "lives in"
            ]
            continue
        for col in lives_in_cols:
            if col < len(cells):
                cells_lines.append(cells[col])
    return extract_repo_links(rel, cells_lines)


def check_operator_commands(
    rel: str, start_line: int, text: str, errors: list[str]
) -> None:
    plain = re.sub(r"[`*_]+", "", text)
    for label, pattern in OPERATOR_PATTERNS:
        if pattern.search(plain):
            errors.append(
                f'docs/src/{rel}:{start_line}: operator command "{label}" belongs in a skill, '
                f"not the manual"
            )


def flush_paragraph(
    rel: str, start_line: int, para_lines: list[str], errors: list[str]
) -> None:
    if not para_lines:
        return
    paragraph = " ".join(part.strip() for part in para_lines)
    check_operator_commands(rel, start_line, paragraph, errors)
    for sentence in split_sentences(paragraph):
        words = count_words(sentence)
        if words > MAX_SENTENCE_WORDS:
            errors.append(
                f"docs/src/{rel}:{start_line}: prose sentence has {words} words "
                f"(max {MAX_SENTENCE_WORDS}); split or cut implementation detail"
            )


def flush_bullet(
    rel: str, start_line: int, bullet_lines: list[str], errors: list[str]
) -> None:
    if not bullet_lines:
        return
    body = " ".join(part.strip() for part in bullet_lines)
    check_operator_commands(rel, start_line, body, errors)
    words = count_words(body)
    if words > MAX_ITEM_WORDS:
        errors.append(
            f"docs/src/{rel}:{start_line}: bullet item has {words} words "
            f"(max {MAX_ITEM_WORDS}); say what it amounts to instead of code detail"
        )


def check_map(
    rel: str, diagrams: list[tuple[int, str]], gaps_line: int | None, errors: list[str]
) -> None:
    if not diagrams:
        errors.append(
            f"docs/src/{rel}:1: page has no map; add a mermaid flowchart of its parts "
            f"and what passes between them"
        )
        return
    has_gap = False
    for line, diagram in diagrams:
        gaps = len(GAP_NODE_RE.findall(diagram))
        if not gaps:
            continue
        has_gap = True
        if len(GAP_STYLED_RE.findall(diagram)) < gaps or not GAP_CLASS_RE.search(diagram):
            errors.append(
                f'docs/src/{rel}:{line}: every "GAP:" box needs ":::gap", and the diagram '
                f'needs "classDef gap stroke:#d33,stroke-width:3px,color:#d33"'
            )
    if has_gap and gaps_line is None:
        errors.append(
            f'docs/src/{rel}:1: the map shows a gap; explain it under "## Gaps"'
        )
    if gaps_line is not None and not has_gap:
        errors.append(
            f'docs/src/{rel}:{gaps_line}: "## Gaps" has no "GAP:" box on the map; '
            f"draw the gap or remove the section"
        )


def check_page(rel: str, path: Path, errors: list[str]) -> None:
    lines = path.read_text(encoding="utf-8").splitlines()
    in_fence = False
    fence_char = ""
    fence_len = 0
    para_lines: list[str] = []
    para_start = 0
    bullet_lines: list[str] = []
    bullet_start = 0
    bullet_indent = 0
    bullet_content_indent = 0
    bullet_after_blank = False
    prev_blank = True
    in_indented_code = False
    h2_sections: list[tuple[str, int]] = []
    diagrams: list[tuple[int, str]] = []
    diagram_lines: list[str] | None = None
    fence_start = 0

    for idx, raw_line in enumerate(lines, start=1):
        line, is_blockquote = strip_blockquote(raw_line)
        fence_match = FENCE_RE.match(line)
        if fence_match:
            marker = fence_match.group(2)
            info = fence_match.group(3).strip()
            if not in_fence:
                flush_paragraph(rel, para_start, para_lines, errors)
                flush_bullet(rel, bullet_start, bullet_lines, errors)
                para_lines = []
                bullet_lines = []
                in_fence = True
                fence_char = marker[0]
                fence_len = len(marker)
                fence_start = idx
                lang = info.split()[0].lower() if info else ""
                diagram_lines = [] if lang == "mermaid" else None
                if lang != "mermaid":
                    errors.append(
                        f"docs/src/{rel}:{idx}: fenced code blocks are banned in the manual "
                        f"(only mermaid diagrams are allowed); keep snippets and procedures in skills"
                    )
                continue
            if marker[0] == fence_char and len(marker) >= fence_len and not info:
                in_fence = False
                fence_char = ""
                fence_len = 0
                if diagram_lines is not None:
                    diagrams.append((fence_start, "\n".join(diagram_lines)))
                diagram_lines = None
                continue

        if in_fence:
            if diagram_lines is not None:
                diagram_lines.append(line)
            continue

        stripped = line.strip()
        if not stripped:
            flush_paragraph(rel, para_start, para_lines, errors)
            para_lines = []
            if bullet_lines:
                bullet_after_blank = True
            prev_blank = True
            continue

        was_after_blank = prev_blank
        prev_blank = False
        indent_prefix = line[: len(line) - len(line.lstrip())]
        line_indent = len(indent_prefix.expandtabs(4))
        if line_indent < 4:
            in_indented_code = False

        was_bullet_after_blank = bullet_after_blank
        if bullet_after_blank:
            bullet_after_blank = False
            if not line.startswith((" ", "\t")):
                flush_bullet(rel, bullet_start, bullet_lines, errors)
                bullet_lines = []

        h2_match = H2_RE.match(stripped)
        if h2_match and not is_blockquote:
            check_operator_commands(rel, idx, stripped, errors)
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_lines = []
            prev_blank = True
            in_indented_code = False
            heading = normalize_heading(h2_match.group(1))
            h2_sections.append((heading, idx))
            continue

        if stripped.startswith("#"):
            check_operator_commands(rel, idx, stripped, errors)
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_lines = []
            prev_blank = True
            in_indented_code = False
            continue

        if NUMBERED_LIST_RE.match(line):
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_lines = []
            errors.append(
                f"docs/src/{rel}:{idx}: numbered step lists are banned in the manual; "
                f"move procedures into a skill"
            )
            continue

        bullet_match = BULLET_RE.match(line)
        if bullet_match:
            indent = len(bullet_match.group(1).expandtabs(4))
            if bullet_lines and indent > bullet_indent:
                bullet_lines.append(bullet_match.group(2))
                continue
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_start = idx
            bullet_indent = indent
            bullet_content_indent = len(
                line[: bullet_match.start(2)].expandtabs(4)
            )
            bullet_lines = [bullet_match.group(2)]
            bullet_after_blank = False
            continue

        if bullet_lines and not stripped.startswith("|"):
            if was_bullet_after_blank and line_indent >= bullet_content_indent + 4:
                flush_bullet(rel, bullet_start, bullet_lines, errors)
                bullet_lines = []
                if not in_indented_code:
                    errors.append(
                        f"docs/src/{rel}:{idx}: indented code blocks are banned in the manual "
                        f"(only mermaid diagrams are allowed); keep snippets and procedures in skills"
                    )
                in_indented_code = True
                continue
            bullet_lines.append(stripped)
            continue

        flush_bullet(rel, bullet_start, bullet_lines, errors)
        bullet_lines = []

        if stripped.startswith("|"):
            flush_paragraph(rel, para_start, para_lines, errors)
            para_lines = []
            if TABLE_SEP_RE.match(stripped):
                continue
            cells = split_table_cells(stripped)
            for cell in cells:
                check_operator_commands(rel, idx, cell, errors)
                words = count_words(cell)
                if words > MAX_ITEM_WORDS:
                    errors.append(
                        f"docs/src/{rel}:{idx}: table cell has {words} words "
                        f"(max {MAX_ITEM_WORDS}); say what it amounts to instead of code detail"
                    )
            continue

        if (
            line_indent >= 4
            and not para_lines
            and not bullet_lines
            and (was_after_blank or in_indented_code)
        ):
            if not in_indented_code:
                errors.append(
                    f"docs/src/{rel}:{idx}: indented code blocks are banned in the manual "
                    f"(only mermaid diagrams are allowed); keep snippets and procedures in skills"
                )
            in_indented_code = True
            continue

        in_indented_code = False
        if not para_lines:
            para_start = idx
        para_lines.append(line)

    flush_paragraph(rel, para_start, para_lines, errors)
    flush_bullet(rel, bullet_start, bullet_lines, errors)

    if in_fence:
        errors.append(f"docs/src/{rel}:{fence_start}: code fence is never closed")

    if rel == "index.md":
        return

    gaps_line = next(
        (line for heading, line in h2_sections if heading.lower() == "gaps"), None
    )
    check_map(rel, diagrams, gaps_line, errors)
    if not extract_lives_in_links(rel, lines):
        errors.append(
            f"docs/src/{rel}:1: page links no repository file; link the source of each "
            f'part under "Lives in"'
        )


def check_coverage(root: Path, pages: list[tuple[str, Path]], errors: list[str]) -> None:
    config_path = root / "docs" / "coverage.toml"
    if not config_path.is_file():
        return
    try:
        config = tomllib.loads(config_path.read_text(encoding="utf-8"))
    except (tomllib.TOMLDecodeError, UnicodeDecodeError, OSError) as error:
        errors.append(f"docs/coverage.toml:1: {error}")
        return

    def matching(key: str) -> set[str]:
        files: set[str] = set()
        globs = config.get(key, [])
        if not isinstance(globs, list) or not all(isinstance(g, str) for g in globs):
            errors.append(f'docs/coverage.toml:1: "{key}" must be a list of globs')
            return files
        for pattern in globs:
            if (
                not pattern.strip()
                or "\x00" in pattern
                or Path(pattern).is_absolute()
                or ".." in Path(pattern).parts
            ):
                errors.append(
                    f'docs/coverage.toml:1: "{pattern}" in {key} must be a non-empty glob inside the repository'
                )
                continue
            found = {
                path.relative_to(root).as_posix()
                for path in root.glob(pattern)
                if path.is_file()
            }
            if not found:
                errors.append(f'docs/coverage.toml:1: "{pattern}" in {key} matches no file')
            files |= found
        return files

    if not config.get("covers"):
        errors.append('docs/coverage.toml:1: "covers" must list at least one glob')
        return
    linked = {
        target
        for rel, path in pages
        for target in extract_lives_in_links(
            rel, path.read_text(encoding="utf-8").splitlines()
        )
    }
    for file in sorted(matching("covers") - matching("except")):
        parents = {parent.as_posix() for parent in Path(file).parents}
        if file not in linked and not parents & linked:
            errors.append(
                f"{file}:1: no manual page links this file under \"Lives in\"; add it there on the page for its "
                f"purpose, or to except in docs/coverage.toml if it is plumbing"
            )


def lint_book(root: Path) -> list[str]:
    errors: list[str] = []
    docs_src = root / "docs" / "src"
    summary_path = docs_src / "SUMMARY.md"
    if not summary_path.is_file():
        return ["docs/src/SUMMARY.md:1: missing summary file"]

    readme_path = root / "README.md"
    if readme_path.is_file():
        readme_lines = readme_path.read_text(encoding="utf-8").splitlines()
        while readme_lines and not readme_lines[-1].strip():
            readme_lines.pop()
        if len(readme_lines) > MAX_README_LINES:
            errors.append(
                f"README.md:1: README has {len(readme_lines)} lines "
                f"(max {MAX_README_LINES} when docs/book.toml exists); "
                f"keep it as a short entry point to the manual"
            )

    listed = summary_pages(summary_path)
    actual = {
        path.relative_to(docs_src).as_posix()
        for path in sorted(docs_src.rglob("*.md"))
        if path.name != "SUMMARY.md"
    }
    for orphan in sorted(actual - listed):
        errors.append(
            f"docs/src/{orphan}:1: page is not listed in docs/src/SUMMARY.md"
        )

    for rel in sorted(listed & actual):
        check_page(rel, docs_src / rel, errors)
    check_coverage(
        root, [(rel, docs_src / rel) for rel in sorted(listed & actual)], errors
    )

    return errors


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        print("usage: lint.py <repo-root>", file=sys.stderr)
        return 2
    root = Path(argv[1]).resolve()
    errors = lint_book(root)
    if errors:
        for error in errors:
            print(f"playbook-docs: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
