#!/bin/sh
# Seed agent CLI credentials from read-only host mounts into the ephemeral
# tmpfs HOME, then start the daemon. Secrets live only in memory: the rootfs
# is read-only and /home/open-design is a tmpfs, so nothing persists.
set -eu

HOME_DIR="${HOME:-/home/open-design}"

# Codex: host runs through the "fuyao" relay provider (config.toml
# model_provider=fuyao, key in auth.json). The host config.toml itself is NOT
# copied — it references macOS-only MCP servers and absolute paths — so we
# synthesize a minimal container config with just the provider + model.
if [ -f /host-codex/auth.json ]; then
  mkdir -p "$HOME_DIR/.codex"
  cp /host-codex/auth.json "$HOME_DIR/.codex/auth.json"
  chmod 600 "$HOME_DIR/.codex/auth.json"
  FUYAO_KEY="$(node -e 'console.log(JSON.parse(require("fs").readFileSync("/host-codex/auth.json","utf8")).OPENAI_API_KEY||"")')"
  export FUYAO_KEY
  if [ ! -f "$HOME_DIR/.codex/config.toml" ]; then
    cat > "$HOME_DIR/.codex/config.toml" <<'TOML'
model = "gpt-5.6-sol"
model_provider = "fuyao"
disable_response_storage = true
preferred_auth_method = "apikey"

[model_providers.fuyao]
name = "fuyao"
base_url = "https://fuyao.fyi"
wire_api = "responses"
requires_openai_auth = false
env_key = "FUYAO_KEY"

[sandbox_workspace_write]
network_access = true
TOML
  fi
fi

# Claude Code: light up automatically once the host provides credentials.
if [ -f /host-claude/.credentials.json ]; then
  mkdir -p "$HOME_DIR/.claude"
  cp /host-claude/.credentials.json "$HOME_DIR/.claude/.credentials.json"
  chmod 600 "$HOME_DIR/.claude/.credentials.json"
fi

exec node /app/apps/daemon/dist/cli.js --no-open
