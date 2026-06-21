#!/usr/bin/env bash
set -Eeuo pipefail

MODEL="${MODEL:-mlx-community/VibeThinker-3B-8bit}"
MLX_LM_VERSION="${MLX_LM_VERSION:-0.31.3}"
OPEN_WEBUI_VERSION="${OPEN_WEBUI_VERSION:-0.9.6}"
MLX_PORT="${MLX_PORT:-8081}"
UI_PORT="${UI_PORT:-3000}"
MAX_TOKENS="${MAX_TOKENS:-8192}"
TEMPERATURE="${TEMPERATURE:-0.1}"
TOP_P="${TOP_P:-0.95}"
VIBETHINKER_HOME="${VIBETHINKER_HOME:-$HOME/.vibethinker-openwebui}"
RUN_DIR="$VIBETHINKER_HOME/run"
LOG_DIR="$VIBETHINKER_HOME/logs"
DATA_DIR="$VIBETHINKER_HOME/open-webui-data"

mkdir -p "$RUN_DIR" "$LOG_DIR" "$DATA_DIR"

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

port_in_use() {
  local port="$1"
  if command -v lsof >/dev/null 2>&1; then
    lsof -nP -iTCP:"$port" -sTCP:LISTEN >/dev/null 2>&1
  else
    return 1
  fi
}

wait_for_url() {
  local url="$1"
  local attempts="${2:-90}"
  local i
  for i in $(seq 1 "$attempts"); do
    if curl -fsS "$url" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  return 1
}

run_detached() {
  local session="$1"
  local log_file="$2"
  shift 2

  if command -v tmux >/dev/null 2>&1; then
    tmux kill-session -t "$session" >/dev/null 2>&1 || true
    local quoted_cmd=""
    printf -v quoted_cmd "%q " "$@"
    tmux new-session -d -s "$session" "exec $quoted_cmd > \"$log_file\" 2>&1"
    printf '%s\n' "$session" > "$RUN_DIR/$session.session"
  else
    nohup "$@" > "$log_file" 2>&1 &
    echo "$!" > "$RUN_DIR/$session.pid"
  fi
}

model_api_ready() {
  curl -fsS "http://127.0.0.1:$MLX_PORT/v1/models" 2>/dev/null | grep -F "$MODEL" >/dev/null
}

open_webui_ready() {
  curl -fsS "http://127.0.0.1:$UI_PORT/api/config" 2>/dev/null | grep -F '"Open WebUI"' >/dev/null
}

if [[ "$(uname -s)" != "Darwin" || "$(uname -m)" != "arm64" ]]; then
  die "this setup is intended for Apple Silicon macOS with MLX"
fi

need_cmd curl

if ! command -v uv >/dev/null 2>&1; then
  printf 'Installing uv...\n'
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi

need_cmd uv

if model_api_ready; then
  printf 'Using existing VibeThinker MLX API on http://127.0.0.1:%s/v1\n' "$MLX_PORT"
elif port_in_use "$MLX_PORT"; then
  die "port $MLX_PORT is already in use by something that is not serving $MODEL"
else
  printf 'Starting VibeThinker MLX API on http://127.0.0.1:%s/v1...\n' "$MLX_PORT"
  run_detached vibethinker-mlx "$LOG_DIR/mlx-server-$MLX_PORT.log" \
    env HF_HUB_DISABLE_XET=1 \
    uvx --from "mlx-lm==$MLX_LM_VERSION" mlx_lm.server \
      --model "$MODEL" \
      --host 127.0.0.1 \
      --port "$MLX_PORT" \
      --max-tokens "$MAX_TOKENS" \
      --temp "$TEMPERATURE" \
      --top-p "$TOP_P"

  if ! wait_for_url "http://127.0.0.1:$MLX_PORT/v1/models" 120 || ! model_api_ready; then
    tail -80 "$LOG_DIR/mlx-server-$MLX_PORT.log" >&2 || true
    die "VibeThinker MLX API did not become ready"
  fi
fi

if open_webui_ready; then
  printf 'Using existing Open WebUI on http://127.0.0.1:%s\n' "$UI_PORT"
elif port_in_use "$UI_PORT"; then
  die "port $UI_PORT is already in use by something that is not Open WebUI"
else
  printf 'Starting Open WebUI on http://127.0.0.1:%s...\n' "$UI_PORT"
  run_detached vibethinker-openwebui "$LOG_DIR/open-webui-$UI_PORT.log" \
    env HF_HUB_DISABLE_XET=1 \
    DATA_DIR="$DATA_DIR" \
    WEBUI_AUTH=False \
    WEBUI_SECRET_KEY=vibethinker-local-only-secret \
    OPENAI_API_BASE_URLS="http://127.0.0.1:$MLX_PORT/v1" \
    OPENAI_API_KEYS=anything \
    uvx --python 3.11 "open-webui==$OPEN_WEBUI_VERSION" serve \
      --host 127.0.0.1 \
      --port "$UI_PORT"

  if ! wait_for_url "http://127.0.0.1:$UI_PORT" 180 || ! open_webui_ready; then
    tail -120 "$LOG_DIR/open-webui-$UI_PORT.log" >&2 || true
    die "Open WebUI did not become ready"
  fi
fi

if command -v open >/dev/null 2>&1; then
  open "http://127.0.0.1:$UI_PORT"
fi

cat <<EOF

Ready.

Open WebUI:       http://127.0.0.1:$UI_PORT
VibeThinker API:  http://127.0.0.1:$MLX_PORT/v1
Model:            $MODEL
Max tokens:       $MAX_TOKENS
Temperature:      $TEMPERATURE
Top-p:            $TOP_P
Logs:             $LOG_DIR

EOF
