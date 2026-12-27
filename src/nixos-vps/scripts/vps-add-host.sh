if [ "$#" -ne 2 ]; then
  echo "Usage: vps-add-host <name> <user>@<address>" >&2
  echo "Run it from the project root against a fresh provider NixOS image, usually as root." >&2
  exit 2
fi

name=$1
target=$2
hostDir="hosts/$name"
secretsFile="secrets/$name.yaml"
pathRegex="^secrets/${name}\\.yaml\$"

if ! [[ $name =~ ^[a-z][a-z0-9-]*$ ]]; then
  echo "Host name '$name' must be lowercase letters, digits and hyphens, because it becomes the hostname and a flake attribute." >&2
  exit 2
fi

if [ ! -f flake.nix ] || [ ! -d modules ]; then
  echo "Run vps-add-host from the project root, where flake.nix and modules/ live." >&2
  exit 2
fi

if [ -e "$hostDir" ]; then
  echo "$hostDir already exists; edit it instead, or remove it to start over. Secrets in $secretsFile are kept." >&2
  exit 1
fi

ageKeyFile=${SOPS_AGE_KEY_FILE:-${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt}
if [ ! -f "$ageKeyFile" ]; then
  mkdir -p "$(dirname "$ageKeyFile")"
  age-keygen -o "$ageKeyFile"
  echo "Created your age key at $ageKeyFile. Back it up outside this repository: without it, no one can edit this server's secrets."
fi
adminRecipient=$(age-keygen -y "$ageKeyFile")

sopsWithKey() {
  env -u SOPS_AGE_KEY -u SOPS_AGE_KEY_CMD -u SOPS_AGE_SSH_PRIVATE_KEY_FILE -u SOPS_AGE_SSH_PRIVATE_KEY_CMD \
    HOME=/nonexistent XDG_CONFIG_HOME=/nonexistent SOPS_AGE_KEY_FILE="$ageKeyFile" sops "$@"
}

rulesJson='{"creation_rules":[]}'
if [ -f .sops.yaml ]; then
  if ! rulesJson=$(yq -o=json '.' .sops.yaml); then
    echo "Could not read .sops.yaml; nothing was changed." >&2
    exit 1
  fi
  if [ -z "$rulesJson" ] || [ "$rulesJson" = "null" ]; then
    rulesJson='{"creation_rules":[]}'
  fi
fi

if ! jq -e 'type == "object" and ((.creation_rules // []) | type == "array") and ((.creation_rules // []) | all(type == "object"))' >/dev/null <<<"$rulesJson"; then
  echo ".sops.yaml does not have a creation_rules list; fix it before adding $name." >&2
  exit 1
fi

exactIndices=()
while IFS= read -r index; do
  if [ -n "$index" ]; then
    exactIndices+=("$index")
  fi
done < <(jq -r --arg exact "$pathRegex" '(.creation_rules // []) | to_entries[] | select(.value.path_regex == $exact) | .key' <<<"$rulesJson")

for index in "${exactIndices[@]}"; do
  if ! jq -e --argjson index "$index" '
    (.creation_rules[$index] as $rule
      | (($rule | keys | sort) == ["key_groups", "path_regex"])
      and (($rule.key_groups | type) == "array")
      and (($rule.key_groups | length) == 1)
      and (($rule.key_groups[0] | type) == "object")
      and (($rule.key_groups[0] | keys | sort) == ["age"])
      and (($rule.key_groups[0].age | type) == "array")
      and (($rule.key_groups[0].age | length) == 2)
      and ($rule.key_groups[0].age | all(type == "string"))
    )
  ' >/dev/null <<<"$rulesJson"; then
    echo "The rule for $pathRegex in .sops.yaml has extra recipients, key groups or key types; vps-add-host will not guess which recipient to replace. Edit the recipients in .sops.yaml by hand and run: sops updatekeys $secretsFile" >&2
    exit 1
  fi
done

if [ "${#exactIndices[@]}" -gt 0 ]; then
  limit=${exactIndices[0]}
else
  limit=$(jq '(.creation_rules // []) | length' <<<"$rulesJson")
fi

if ! earlierMatches=$(jq -r --arg path "$secretsFile" --argjson limit "$limit" '
  (.creation_rules // []) | to_entries[]
  | select(.key < $limit)
  | (.value.path_regex) as $regex
  | select((try ($regex | type) catch "") != "string" or (try ($path | test($regex)) catch true))
  | .key
' <<<"$rulesJson"); then
  echo "Could not check the creation rules in .sops.yaml; nothing was changed." >&2
  exit 1
fi
if [ -n "$earlierMatches" ]; then
  echo "A creation rule in .sops.yaml matches $secretsFile before its own rule; sops uses the first match, so the new host could not read it. Edit .sops.yaml so the rule for $pathRegex comes before broader rules, then run vps-add-host again. Nothing was changed." >&2
  exit 1
fi

if [ -f "$secretsFile" ]; then
  if ! sopsWithKey decrypt "$secretsFile" >/dev/null 2>&1; then
    echo "Cannot decrypt $secretsFile with $ageKeyFile. Restore that key or fix the file's recipients before adding $name; nothing was changed." >&2
    exit 1
  fi
fi

echo "Reading $target's SSH host key and hardware configuration. Check the host fingerprint against your provider's console."
hostRecipient=$(ssh "$target" cat /etc/ssh/ssh_host_ed25519_key.pub | ssh-to-age)
hardware=$(ssh "$target" cat /etc/nixos/hardware-configuration.nix)
provider=$(ssh "$target" cat /etc/nixos/configuration.nix)

sshKey=""
for candidate in "$HOME/.ssh/id_ed25519.pub" "$HOME/.ssh/id_ecdsa.pub" "$HOME/.ssh/id_rsa.pub"; do
  if [ -f "$candidate" ]; then
    sshKey=$(cat "$candidate")
    break
  fi
done
if [ -z "$sshKey" ]; then
  echo "No public key found in ~/.ssh; add one to vps.admin.sshKeys in $hostDir/default.nix before deploying." >&2
fi

echo "Choose the admin password. sudo asks for it on every deploy."
hashedPassword=$(mkpasswd --method=yescrypt)

workDir=""
cleanup() {
  if [ -n "$workDir" ]; then
    rm -rf "$workDir"
  fi
}
trap cleanup EXIT
workDir=$(mktemp -d ".vps-add-host.XXXXXX")

mkdir -p "$workDir/host"

stripComments() {
  sed -E -e '/^[[:space:]]*#/d' -e "s/[[:space:]]+#[^\"']*$//"
}

printf '%s\n' "$hardware" | stripComments >"$workDir/host/hardware.nix"
printf '%s\n' "$provider" | stripComments | sed 's|\./hardware-configuration\.nix|./hardware.nix|' >"$workDir/host/provider.nix"

cat >"$workDir/host/default.nix" <<EOF
{
  sops.defaultSopsFile = ../../$secretsFile;

  vps.admin = {
    sshKeys = [ "$sshKey" ];
    hashedPassword = "$hashedPassword";
  };
}
EOF

if [ -f .sops.yaml ]; then
  cp .sops.yaml "$workDir/.sops.yaml"
else
  printf 'creation_rules: []\n' >"$workDir/.sops.yaml"
fi
if jq -e '.creation_rules == null' >/dev/null <<<"$rulesJson"; then
  yq -i '.creation_rules = []' "$workDir/.sops.yaml"
fi

if [ "${#exactIndices[@]}" -eq 0 ]; then
  pathRegex="$pathRegex" adminRecipient="$adminRecipient" hostRecipient="$hostRecipient" \
    yq -i '.creation_rules += [{"path_regex": strenv(pathRegex), "key_groups": [{"age": [strenv(adminRecipient), strenv(hostRecipient)]}]}]' "$workDir/.sops.yaml"
else
  for ((i = ${#exactIndices[@]} - 1; i >= 1; i--)); do
    yq -i "del(.creation_rules[${exactIndices[$i]}])" "$workDir/.sops.yaml"
  done
  pathRegex="$pathRegex" adminRecipient="$adminRecipient" hostRecipient="$hostRecipient" \
    yq -i ".creation_rules[${exactIndices[0]}] = {\"path_regex\": strenv(pathRegex), \"key_groups\": [{\"age\": [strenv(adminRecipient), strenv(hostRecipient)]}]}" "$workDir/.sops.yaml"
fi
mv "$workDir/.sops.yaml" .sops.yaml
cp .sops.yaml "$workDir/.sops.yaml"

mkdir -p "$workDir/secrets"
newSecrets="$workDir/secrets/$name.yaml"
if [ -f "$secretsFile" ]; then
  cp "$secretsFile" "$newSecrets"
  if ! (cd "$workDir" && sopsWithKey updatekeys --yes "secrets/$name.yaml" >/dev/null 2>&1); then
    echo "Could not re-encrypt $secretsFile for the new host; $secretsFile was left unchanged. Fix the sops updatekeys error and run vps-add-host again." >&2
    exit 1
  fi
else
  if ! printf 'created: "%s"\n' "$(date -u +%Y-%m-%d)" |
    sopsWithKey encrypt --filename-override "$secretsFile" --input-type yaml --output-type yaml --output "$newSecrets" /dev/stdin >/dev/null 2>&1; then
    echo "Could not encrypt $secretsFile; run vps-add-host again after fixing the sops error." >&2
    exit 1
  fi
fi

if ! yq -o=json '.' "$newSecrets" | jq -e --arg host "$hostRecipient" '(.sops.age // []) | any(.recipient == $host)' >/dev/null; then
  echo "sops did not add $hostRecipient to the recipients of $secretsFile; $secretsFile was left unchanged. Edit the rule in .sops.yaml by hand and run: sops updatekeys $secretsFile" >&2
  exit 1
fi
if ! sopsWithKey decrypt "$newSecrets" >/dev/null 2>&1; then
  echo "Could not decrypt the updated $secretsFile with $ageKeyFile; $secretsFile was left unchanged." >&2
  exit 1
fi
mkdir -p "$(dirname "$secretsFile")"
mv "$newSecrets" "$secretsFile"

mkdir -p "$(dirname "$hostDir")"
mv "$workDir/host" "$hostDir"

git add "$hostDir" "$secretsFile" .sops.yaml

echo
echo "Added $hostDir and $secretsFile."
echo "Next:"
echo "  1. Read $hostDir/provider.nix. Keep the boot, network and system.stateVersion settings the provider needs; delete users, SSH and anything modules/ already sets. Every .nix file in $hostDir is part of the server."
echo "  2. nix build .#nixosConfigurations.$name.config.system.build.toplevel"
echo "  3. vps-deploy $name $target"
