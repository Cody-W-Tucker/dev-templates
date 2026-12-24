import posixpath
import re
import sys
from pathlib import Path

MAX_README_LINES = 40
MAX_SENTENCE_WORDS = 35
MAX_ITEM_WORDS = 65
MAX_SOURCE_LINKS = 6

LINK_RE = re.compile(r"!?\[([^\]]*)\]\(([^)]+)\)")
INLINE_CODE_RE = re.compile(r"`([^`]+)`")
URL_RE = re.compile(r"https?://[^\s`)\]>]+")
FENCE_RE = re.compile(r"^(\s*)(`{3,}|~{3,})(.*)$")
NUMBERED_LIST_RE = re.compile(r"^\s*\d+\.\s+")
BULLET_RE = re.compile(r"^(\s*)[-*+]\s+(.*)$")
H2_RE = re.compile(r"^##\s+(.+?)\s*$")
TABLE_SEP_RE = re.compile(r"^\s*\|?(?:\s*:?-{3,}:?\s*\|)+\s*$")
WORD_RE = re.compile(r"[A-Za-z0-9][A-Za-z0-9'_-]*")

OPERATOR_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("systemctl", re.compile(r"\bsystemctl\b")),
    ("journalctl", re.compile(r"\bjournalctl\b")),
    ("sops edit", re.compile(r"\bsops\s+edit\b")),
    ("git revert", re.compile(r"\bgit\s+revert\b")),
    ("curl http", re.compile(r"\bcurl\s+https?://")),
)


def count_words(text: str) -> int:
    cleaned = LINK_RE.sub(r"\1", text)
    cleaned = INLINE_CODE_RE.sub(lambda m: m.group(1), cleaned)
    cleaned = URL_RE.sub("link", cleaned)
    return len(WORD_RE.findall(cleaned))


def split_sentences(paragraph: str) -> list[str]:
    normalized = LINK_RE.sub(r"\1", paragraph)
    normalized = INLINE_CODE_RE.sub(
        lambda m: m.group(1).replace(".", " "), normalized
    )
    normalized = URL_RE.sub("link", normalized)
    normalized = re.sub(r"(?<=\w)\.(?=\w)", " ", normalized)
    parts = re.split(r"[.!?]+(?:\s+|$)", normalized)
    return [part.strip() for part in parts if part.strip()]


def summary_pages(summary_path: Path) -> set[str]:
    pages: set[str] = set()
    text = summary_path.read_text(encoding="utf-8")
    for _, target in LINK_RE.findall(text):
        path = target.split("#", 1)[0].strip()
        if not path or path.startswith(("http://", "https://", "mailto:")):
            continue
        pages.add(posixpath.normpath(path))
    return pages


def extract_repo_links(rel: str, lines: list[str]) -> list[str]:
    targets: list[str] = []
    rel_dir = posixpath.dirname(rel)
    for line in lines:
        for _, raw_target in LINK_RE.findall(line):
            target = raw_target.split("#", 1)[0].strip()
            if not target or target.startswith(("http://", "https://", "mailto:")):
                continue
            normalized = posixpath.normpath(
                posixpath.join(rel_dir, target) if rel_dir else target
            )
            targets.append(normalized)
    return targets


def flush_paragraph(
    rel: str, start_line: int, para_lines: list[str], errors: list[str]
) -> None:
    if not para_lines:
        return
    paragraph = " ".join(part.strip() for part in para_lines)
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
    words = count_words(body)
    if words > MAX_ITEM_WORDS:
        errors.append(
            f"docs/src/{rel}:{start_line}: bullet item has {words} words "
            f"(max {MAX_ITEM_WORDS}); summarize the experience instead of code detail"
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
    h2_sections: list[tuple[str, int]] = []

    for idx, line in enumerate(lines, start=1):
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
                lang = info.split()[0].lower() if info else ""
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
                continue

        if in_fence:
            continue

        stripped = line.strip()
        if not stripped:
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_lines = []
            continue

        for label, pattern in OPERATOR_PATTERNS:
            if pattern.search(line):
                errors.append(
                    f'docs/src/{rel}:{idx}: operator command "{label}" belongs in a skill, '
                    f"not the human manual"
                )

        h2_match = H2_RE.match(stripped)
        if h2_match:
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_lines = []
            heading = h2_match.group(1)
            h2_sections.append((heading, idx))
            if heading.lower() == "changing it":
                errors.append(
                    f'docs/src/{rel}:{idx}: rename "## Changing it" to "## How it\'s built"'
                )
            continue

        if stripped.startswith("#") or stripped.startswith(">"):
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_lines = []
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
            flush_paragraph(rel, para_start, para_lines, errors)
            flush_bullet(rel, bullet_start, bullet_lines, errors)
            para_lines = []
            bullet_start = idx
            bullet_lines = [bullet_match.group(2)]
            continue

        if bullet_lines and line.startswith((" ", "\t")):
            bullet_lines.append(stripped)
            continue

        flush_bullet(rel, bullet_start, bullet_lines, errors)
        bullet_lines = []

        if stripped.startswith("|"):
            flush_paragraph(rel, para_start, para_lines, errors)
            para_lines = []
            if TABLE_SEP_RE.match(stripped):
                continue
            cells = [cell.strip() for cell in stripped.strip("|").split("|")]
            for cell in cells:
                words = count_words(cell)
                if words > MAX_ITEM_WORDS:
                    errors.append(
                        f"docs/src/{rel}:{idx}: table cell has {words} words "
                        f"(max {MAX_ITEM_WORDS}); keep tables conceptual instead of code detail"
                    )
            continue

        if not para_lines:
            para_start = idx
        para_lines.append(line)

    flush_paragraph(rel, para_start, para_lines, errors)
    flush_bullet(rel, bullet_start, bullet_lines, errors)

    if rel == "index.md":
        return

    built_indices = [
        i
        for i, (heading, _) in enumerate(h2_sections)
        if heading.lower() == "how it's built"
    ]
    if not built_indices:
        if not any(heading.lower() == "changing it" for heading, _ in h2_sections):
            errors.append(
                f'docs/src/{rel}:1: feature page must end with a "## How it\'s built" '
                f"section linking 1-{MAX_SOURCE_LINKS} top-level source files"
            )
        return

    built_pos = built_indices[-1]
    _, built_line = h2_sections[built_pos]
    if built_pos != len(h2_sections) - 1:
        errors.append(
            f'docs/src/{rel}:{built_line}: "## How it\'s built" must be the final section'
        )
        next_line = h2_sections[built_pos + 1][1] - 1
    else:
        next_line = len(lines)

    section_lines = lines[built_line:next_line]
    targets = extract_repo_links(rel, section_lines)
    if not targets:
        errors.append(
            f'docs/src/{rel}:{built_line}: "## How it\'s built" needs at least one '
            f"repository file link"
        )
    elif len(targets) > MAX_SOURCE_LINKS:
        errors.append(
            f'docs/src/{rel}:{built_line}: "## How it\'s built" has {len(targets)} links '
            f"(max {MAX_SOURCE_LINKS}); link top-level entry points only"
        )

    seen: set[str] = set()
    for target in targets:
        if target in seen:
            errors.append(
                f'docs/src/{rel}:{built_line}: duplicate link "{target}" in '
                f'"## How it\'s built"'
            )
        seen.add(target)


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
