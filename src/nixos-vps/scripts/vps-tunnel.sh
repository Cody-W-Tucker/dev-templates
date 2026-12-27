if [ "$#" -ne 1 ]; then
  echo "Usage: vps-tunnel <name>" >&2
  echo "Creates the server's Cloudflare Tunnel if it has none and routes DNS for every hostname in vps.cloudflared.ingress." >&2
  exit 2
fi

name=$1
hostDir="hosts/$name"
secretsFile="secrets/$name.yaml"
tunnelFile="$hostDir/cloudflared.nix"

if [ ! -d "$hostDir" ] || [ ! -f "$secretsFile" ]; then
  echo "$hostDir or $secretsFile is missing; run vps-add-host first, from the project root." >&2
  exit 2
fi

if [ -f "$tunnelFile" ]; then
  git add "$tunnelFile"
fi

hostnames=$(nix eval --json ".#nixosConfigurations.$name.config.vps.cloudflared.ingress" --apply builtins.attrNames | jq -r '.[]')
if [ -z "$hostnames" ]; then
  echo "vps.cloudflared.ingress is empty for $name; add a hostname, such as ingress.\"app.example.com\" = \"http://127.0.0.1:8080\";, then run vps-tunnel again." >&2
  exit 2
fi

workDir=""
secretsTmp=""
tunnelTmp=""
cleanup() {
  if [ -n "$workDir" ]; then
    rm -rf "$workDir"
  fi
  if [ -n "$secretsTmp" ]; then
    rm -f "$secretsTmp"
  fi
  if [ -n "$tunnelTmp" ]; then
    rm -f "$tunnelTmp"
  fi
}
trap cleanup EXIT

writeTunnelFile() {
  tunnelTmp=$(mktemp "$hostDir/.cloudflared.nix.XXXXXX")
  printf '{\n  vps.cloudflared.tunnelId = "%s";\n}\n' "$1" >"$tunnelTmp"
  mv "$tunnelTmp" "$tunnelFile"
  tunnelTmp=""
}

certReady=false
ensureCert() {
  if [ "$certReady" = false ]; then
    if [ ! -f "$HOME/.cloudflared/cert.pem" ]; then
      echo "Log in to Cloudflare once on this machine and pick the zone your hostnames belong to."
      cloudflared tunnel login
    fi
    certReady=true
  fi
}

if [ -f "$tunnelFile" ]; then
  tunnelId=$(nix eval --raw ".#nixosConfigurations.$name.config.vps.cloudflared.tunnelId")
  echo "Using $name's tunnel $tunnelId."
else
  workDir=$(mktemp -d)
  preflight="$workDir/preflight.yaml"
  cp "$secretsFile" "$preflight"
  if ! printf '"{}"' | sops set --input-type yaml --output-type yaml --value-stdin "$preflight" '["cloudflared-credentials"]' >/dev/null; then
    echo "Cannot decrypt and edit $secretsFile; nothing was created. Restore the age key that can edit it and run vps-tunnel again." >&2
    exit 1
  fi

  if ! savedCredentials=$(sops decrypt --output-type json "$secretsFile" | jq -r '.["cloudflared-credentials"] // empty'); then
    echo "Cannot read $secretsFile; nothing was created." >&2
    exit 1
  fi
  savedTunnelId=""
  if [ -n "$savedCredentials" ]; then
    if ! savedTunnelId=$(printf '%s' "$savedCredentials" | jq -r 'if (.TunnelID | type) == "string" then .TunnelID else empty end' 2>/dev/null); then
      echo "$secretsFile has cloudflared-credentials that are not valid JSON; fix them before creating another tunnel." >&2
      exit 1
    fi
    if [ -z "$savedTunnelId" ]; then
      echo "$secretsFile has cloudflared-credentials without a TunnelID; fix them before creating another tunnel." >&2
      exit 1
    fi
  fi

  if [ -n "$savedTunnelId" ]; then
    tunnelId=$savedTunnelId
    writeTunnelFile "$tunnelId"
    git add "$tunnelFile" "$secretsFile"
    echo "Using tunnel $tunnelId stored in $secretsFile; wrote $tunnelFile."
  else
    ensureCert
    credentials="$workDir/credentials.json"
    if ! cloudflared tunnel create --credentials-file "$credentials" "$name"; then
      echo "Cloudflare refused to create a tunnel named $name. If one already exists from an earlier attempt, delete it with cloudflared tunnel delete $name and run vps-tunnel again." >&2
      exit 1
    fi
    tunnelId=""
    if ! tunnelId=$(jq -r 'if (.TunnelID | type) == "string" then .TunnelID else empty end' "$credentials" 2>/dev/null); then
      tunnelId=""
    fi
    if [ -z "$tunnelId" ]; then
      if cloudflared tunnel delete "$name"; then
        echo "cloudflared created a tunnel named $name but did not write a usable TunnelID to $credentials; deleted the tunnel." >&2
      else
        echo "cloudflared created a tunnel named $name but did not write a usable TunnelID to $credentials, and deleting it failed. Delete it with: cloudflared tunnel delete $name" >&2
      fi
      exit 1
    fi
    secretsTmp=$(mktemp ".vps-secrets.XXXXXX")
    cp "$secretsFile" "$secretsTmp"
    if ! jq -Rs . <"$credentials" | sops set --input-type yaml --output-type yaml --value-stdin "$secretsTmp" '["cloudflared-credentials"]' >/dev/null 2>&1; then
      rm -f "$secretsTmp"
      secretsTmp=""
      if cloudflared tunnel delete "$tunnelId"; then
        echo "Could not store the credentials for tunnel $tunnelId in $secretsFile; deleted the tunnel and left $secretsFile unchanged." >&2
      else
        echo "Could not store the credentials for tunnel $tunnelId in $secretsFile, and deleting it failed. Delete it with: cloudflared tunnel delete $tunnelId" >&2
      fi
      exit 1
    fi
    mv "$secretsTmp" "$secretsFile"
    secretsTmp=""
    writeTunnelFile "$tunnelId"
    git add "$tunnelFile" "$secretsFile"
    echo "Created tunnel $tunnelId; its credentials are in $secretsFile and its ID in $tunnelFile."
  fi
fi

ensureCert

failed=""
for hostname in $hostnames; do
  if cloudflared tunnel route dns "$tunnelId" "$hostname"; then
    echo "Routed $hostname."
  else
    failed="$failed $hostname"
  fi
done

if [ -n "$failed" ]; then
  echo >&2
  echo "Could not route:$failed." >&2
  echo "A record that already points at this tunnel is fine. One that points elsewhere must be removed in Cloudflare DNS, or replaced with cloudflared tunnel route dns --overwrite-dns $tunnelId <hostname>." >&2
  exit 1
fi

echo
echo "Deploy to start the tunnel: vps-deploy $name <user>@<address>"
