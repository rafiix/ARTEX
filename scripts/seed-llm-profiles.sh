#!/usr/bin/env bash
# seed-llm-profiles.sh - set the default LLM setup of the kali-toolbox branch:
#   primary / active : DeepSeek V4.1 Flash  (profile "deepseek-v4.1-flash", model deepseek-v4.1-flash:cloud)
#   first failover   : MiniMax M3.1 Flash   (profile "minimax-m3.1-flash",  model minimax-m3.1-flash:cloud)
# both as keyless "ollama" profiles pointing at YOUR Ollama server, and turn on
# the LLM failover pool (llm_pool_enabled).
#
# Run it once, AFTER ARTEX is up and you have set the console password.
# It is idempotent: profiles with these names are updated, not duplicated.
# When a profile already exists, its other settings (rates, prices, retries,
# timeouts, proxy, ...) are kept; only format, model, base URL, priority and
# pool_exclude are set.
#
# Usage (from the ARTEX project directory):
#   scripts/seed-llm-profiles.sh --ollama-host <ollama-host>
#   ARTEX_ADMIN_PASSWORD=... scripts/seed-llm-profiles.sh        # host read from .env
#
# Options:
#   --ollama-host HOST     Ollama server host name or IP (no scheme). Default: host
#                          from ARTEX_LLM_BASE_URL in .env (or in the environment).
#   --ollama-port PORT     Default: port from ARTEX_LLM_BASE_URL, else 11434.
#   --ollama-scheme SCHEME http (default) or https; default taken from ARTEX_LLM_BASE_URL.
#   --base-url URL         Full OpenAI-compatible base URL, e.g. http://<ollama-host>:11434/v1.
#                          Overrides host/port/scheme.
#   --primary-model TAG    Default: deepseek-v4.1-flash:cloud
#   --backup-model TAG     Default: minimax-m3.1-flash:cloud
#   --url URL              ARTEX panel URL. Default: http://127.0.0.1:8787
#   --env-file FILE        .env to read defaults from. Default: ./.env
#   -h, --help             Show this help.
#
# Environment:
#   ARTEX_ADMIN_PASSWORD   Console password of user ARTEX. If unset, it is asked
#                          for without echo. It is never printed or put on a
#                          command line.
#
# Requirements: bash, curl, python3.
# Note: a private/LAN Ollama address must be listed in ARTEX_LLM_PRIVATE_ENDPOINTS
# (e.g. <ollama-host>:11434) in .env, otherwise ARTEX refuses to save the profiles.
set -euo pipefail

PRIMARY_NAME="deepseek-v4.1-flash"
BACKUP_NAME="minimax-m3.1-flash"
PRIMARY_MODEL="deepseek-v4.1-flash:cloud"
BACKUP_MODEL="minimax-m3.1-flash:cloud"
OLLAMA_HOST=""
OLLAMA_PORT=""
OLLAMA_SCHEME=""
BASE_URL=""
PANEL_URL="${ARTEX_URL:-http://127.0.0.1:8787}"
ENV_FILE=".env"

usage() { sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case "$1" in
    --ollama-host) OLLAMA_HOST="${2:?--ollama-host needs a value}"; shift 2 ;;
    --ollama-port) OLLAMA_PORT="${2:?--ollama-port needs a value}"; shift 2 ;;
    --ollama-scheme) OLLAMA_SCHEME="${2:?--ollama-scheme needs a value}"; shift 2 ;;
    --base-url) BASE_URL="${2:?--base-url needs a value}"; shift 2 ;;
    --primary-model) PRIMARY_MODEL="${2:?--primary-model needs a value}"; shift 2 ;;
    --backup-model) BACKUP_MODEL="${2:?--backup-model needs a value}"; shift 2 ;;
    --url) PANEL_URL="${2:?--url needs a value}"; shift 2 ;;
    --env-file) ENV_FILE="${2:?--env-file needs a value}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done

for tool in curl python3; do
  command -v "$tool" >/dev/null 2>&1 || { echo "error: $tool is required" >&2; exit 1; }
done

# Read KEY=value from .env without executing it.
env_file_value() {
  local key="$1" line
  [ -f "$ENV_FILE" ] || return 0
  line="$(grep -E "^[[:space:]]*(export[[:space:]]+)?${key}=" "$ENV_FILE" | tail -n 1 || true)"
  [ -n "$line" ] || return 0
  line="${line#*=}"
  line="${line%$''}"
  line="${line#"${line%%[![:space:]]*}"}"
  case "$line" in
    '"'*'"'*) line="${line#\"}"; line="${line%%\"*}" ;;
    "'"*"'"*) line="${line#\'}"; line="${line%%\'*}" ;;
    *) line="${line%%[[:space:]]#*}"; line="${line%"${line##*[![:space:]]}"}" ;;
  esac
  printf '%s' "$line"
}

ENV_BASE_URL="${ARTEX_LLM_BASE_URL:-}"
[ -n "$ENV_BASE_URL" ] || ENV_BASE_URL="$(env_file_value ARTEX_LLM_BASE_URL)"

if [ -z "$BASE_URL" ]; then
  if [ -z "$OLLAMA_HOST" ] && [ -z "$ENV_BASE_URL" ]; then
    echo "error: no Ollama address. Pass --ollama-host <ollama-host> or set ARTEX_LLM_BASE_URL in .env" >&2
    exit 2
  fi
  BASE_URL="$(python3 - "$OLLAMA_HOST" "$OLLAMA_PORT" "$OLLAMA_SCHEME" "$ENV_BASE_URL" <<'PY'
import sys
from urllib.parse import urlsplit
host, port, scheme, env_url = sys.argv[1:5]
env = urlsplit(env_url) if env_url else None
if not host and env is not None:
    host = env.hostname or ""
    if ":" in host:
        host = "[" + host + "]"
if not port:
    try:
        port = str(env.port) if env is not None and env.port else ""
    except ValueError:
        port = ""
    port = port or "11434"
if not scheme:
    scheme = env.scheme if env is not None and env.scheme in ("http", "https") else "http"
if not host or "<" in host or ">" in host or "<" in port:
    sys.exit("error: Ollama host is missing or still a placeholder (<ollama-host>); set your real address")
if scheme not in ("http", "https"):
    sys.exit("error: scheme must be http or https")
if not port.isdigit():
    sys.exit("error: Ollama port must be a number")
print(f"{scheme}://{host}:{port}/v1")
PY
)"
fi
case "$BASE_URL" in
  *"<"*|*">"*) echo "error: base URL still contains a placeholder: $BASE_URL" >&2; exit 2 ;;
  http://*|https://*) ;;
  *) echo "error: base URL must start with http:// or https://" >&2; exit 2 ;;
esac

if [ -z "${ARTEX_ADMIN_PASSWORD:-}" ]; then
  if [ -t 0 ]; then
    read -r -s -p "ARTEX console password (user ARTEX): " ARTEX_ADMIN_PASSWORD
    echo >&2
  else
    echo "error: set ARTEX_ADMIN_PASSWORD or run interactively to be prompted" >&2
    exit 2
  fi
fi
export ARTEX_ADMIN_PASSWORD

PANEL_URL="${PANEL_URL%/}"
echo "ARTEX panel : $PANEL_URL"
echo "Ollama URL  : $BASE_URL"
echo "Primary     : $PRIMARY_NAME ($PRIMARY_MODEL)"
echo "Backup      : $BACKUP_NAME ($BACKUP_MODEL)"

python3 - "$PANEL_URL" "$BASE_URL" "$PRIMARY_NAME" "$PRIMARY_MODEL" "$BACKUP_NAME" "$BACKUP_MODEL" <<'PY'
import json, os, sys, urllib.error, urllib.request

panel, base_url, primary_name, primary_model, backup_name, backup_model = sys.argv[1:7]
password = os.environ.get("ARTEX_ADMIN_PASSWORD", "")

def call(method, path, body=None, token=None):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(panel + path, data=data, method=method)
    req.add_header("Accept", "application/json")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    if token:
        req.add_header("Authorization", "Bearer " + token)
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read().decode()
            return resp.status, (json.loads(raw) if raw.strip() else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode(errors="replace")
        try:
            return e.code, json.loads(raw)
        except ValueError:
            return e.code, {"error": raw.strip()}
    except urllib.error.URLError as e:
        sys.exit(f"error: cannot reach {panel}{path}: {e.reason}")

def fail(msg, status, resp):
    detail = resp.get("error") if isinstance(resp, dict) else resp
    hint = ""
    if isinstance(detail, str) and ("private" in detail.lower() or "loopback" in detail.lower()):
        hint = "\n  hint: add the Ollama host:port to ARTEX_LLM_PRIVATE_ENDPOINTS in .env and restart ARTEX"
    sys.exit(f"error: {msg} (HTTP {status}): {detail}{hint}")

status, resp = call("POST", "/api/auth/login", {"username": "ARTEX", "password": password})
if status != 200 or not isinstance(resp, dict) or not resp.get("token"):
    fail("login failed", status, resp)
token = resp["token"]
del password

status, resp = call("GET", "/api/llm/profiles", token=token)
if status != 200:
    fail("cannot list LLM profiles", status, resp)
profiles = resp.get("profiles") or []
by_name = {p.get("name"): p for p in profiles}

# Keep MiniMax ahead of every other non-default profile in the failover order.
others = [int(p.get("priority") or 0) for p in profiles if p.get("name") not in (backup_name,)]
backup_priority = max([100] + [v + 1 for v in others])

PRESERVE = [
    "rate_per_second", "rate_per_minute", "context_window_k", "thinking_type",
    "reasoning_effort", "streaming", "max_tokens", "max_tokens_field",
    "request_timeout_seconds", "extra_body", "session_header_key", "user_agent",
    "session_header_mode", "session_recovery_mode", "prompt_cache_key_mode",
    "price_input_per_m", "price_output_per_m", "price_cache_read_per_m",
    "price_cache_write_per_m", "retry",
]

def upsert(name, model, priority):
    existing = by_name.get(name)
    body = {}
    if existing:
        for k in PRESERVE:
            if k in existing and existing[k] is not None:
                body[k] = existing[k]
        if existing.get("proxy_set") and existing.get("proxy"):
            body["proxy"] = existing["proxy"]  # masked placeholder: server keeps the stored proxy
        body["id"] = int(existing["id"])
    body.update({
        "name": name,
        "format": "ollama",
        "model": model,
        "base_url": base_url,
        "priority": priority,
        "pool_exclude": False,
    })
    status, resp = call("POST", "/api/llm/profiles", body, token)
    if status != 200:
        fail(f"cannot save profile {name}", status, resp)
    pid = int(resp["id"])
    print(f"{'updated' if existing else 'created'} profile {name} (id {pid})")
    return pid

primary_existing = by_name.get(primary_name)
primary_priority = int(primary_existing.get("priority") or 0) if primary_existing else 0
primary_id = upsert(primary_name, primary_model, primary_priority)
upsert(backup_name, backup_model, backup_priority)

status, resp = call("POST", "/api/llm/profiles/active", {"id": primary_id}, token)
if status != 200:
    fail(f"cannot activate profile {primary_name}", status, resp)
print(f"active profile: {primary_name}")

status, resp = call("PUT", "/api/settings", {"llm_pool_enabled": True}, token)
if status != 200:
    fail("cannot enable the LLM failover pool", status, resp)
print("llm_pool_enabled:", resp.get("llm_pool_enabled"))

status, resp = call("GET", "/api/llm/pool", token=token)
if status == 200:
    print("failover pool enabled:", resp.get("enabled"))
    for i, m in enumerate(resp.get("chain") or [], 1):
        flags = []
        if m.get("active"):
            flags.append("active")
        if m.get("excluded"):
            flags.append("excluded")
        print(f"  {i}. {m.get('name')} [{m.get('model')}] priority={m.get('priority')}" + (f" ({', '.join(flags)})" if flags else ""))
print("done. Check System -> LLM in the panel.")
PY
