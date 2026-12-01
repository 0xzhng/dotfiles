export PATH="$PATH:$HOME/.spicetify"
export PATH="$(brew --prefix)/opt/openjdk@21/bin:$PATH"
export JAVA_HOME=$(/usr/libexec/java_home -v 21)

export CLICOLOR=1
alias ls='eza --icons=always --git'
alias ll='ls -lah'
alias tree='eza --tree --icons=always --git'
alias mcp-reactbits='mcp reactbits'
alias mcp-kill-reactbits='mcp-kill reactbits'
alias gcc='gcc-16'
alias g++='g++-16'

export GGML_METAL_TENSOR_DISABLE=1

zen() {
  command open -a "/Applications/Zen.app" -- "$@"
}
export PATH="$HOME/.local/bin:$PATH"

export PATH="$PATH:$HOME/.lmstudio/bin"

# OpenCode remote vLLM endpoint.
export VLLM_BASE_URL="http://127.0.0.1:8000/v1"
export VLLM_API_KEY="dummy"

# Load machine-specific values, but do not expose them to every child process.
if [[ -r "$HOME/dotfiles/.env" ]]; then
  source "$HOME/dotfiles/.env"
  typeset +x LOCAL_LLM_API_KEY DECODO_PROXY_URL \
    MLX_WHISPER_SMALL_MODEL MLX_WHISPER_MEDIUM_MODEL MLX_WHISPER_LARGE_MODEL
fi

mlx-whisper() {
  MLX_WHISPER_SMALL_MODEL="$MLX_WHISPER_SMALL_MODEL" \
  MLX_WHISPER_MEDIUM_MODEL="$MLX_WHISPER_MEDIUM_MODEL" \
  MLX_WHISPER_LARGE_MODEL="$MLX_WHISPER_LARGE_MODEL" \
    python3 "$HOME/dotfiles/.config/darwin/zsh/mlx_whisper.py" "$@"
}


inkling-server() (
  local key_file="$HOME/.omlx/inkling-api-key" models
  [[ -s "$key_file" ]] || { print -u2 "Missing oMLX API key: $key_file"; return 1; }
  export OMLX_API_KEY="$(<"$key_file")"
  if models=$(curl -fs --max-time 2 -H "Authorization: Bearer $OMLX_API_KEY" http://127.0.0.1:8089/v1/models); then
    if ! jq -e '[.data[]?.id] | (index("Inkling-2-Mini-Uncensored-oQ6-mtp") != null and index("Inkling-2-Mini-Uncensored-oQ4-mtp") != null)' >/dev/null 2>&1 <<< "$models"; then
      print -u2 "Port 8089 is serving a different model set; stop that server before starting Inkling."
      return 1
    fi
    if (( $# )); then
      print -u2 "Inkling is already serving on port 8089; stop it before changing options."
      return 1
    fi
    print "Inkling oQ6 and oQ4 are already serving on port 8089."
    return 0
  fi
  # CLI host, port and model-dir flags would rewrite shared oMLX settings.
  export OMLX_HOST=127.0.0.1 OMLX_PORT=8089 OMLX_MODEL_DIR="$HOME/.omlx/models,$HOME/.omlx/models-oq4"
  exec /opt/homebrew/bin/omlx serve "$@"
)

inkling-oq4() {
  inkling-server "$@"
}

inkling-bare-speed() {
  /opt/homebrew/bin/mtplx serve \
    --model Youssofal/Inkling-2-Mini-MTPLX-Bare-Speed \
    --host 127.0.0.1 --port 8000 "$@"
}

inkling-3bit() (
  export HF_HUB_OFFLINE=1
  exec "$HOME/.local/share/inkling-3bit/venv/bin/python" \
    "$HOME/dotfiles/.config/darwin/zsh/inkling_server.py" \
    --model barozp/Inkling-2-Mini-Uncensored-MLX-3bit \
    --host 127.0.0.1 --port 8091 --allowed-origins '' \
    --prefill-step-size 512 --decode-concurrency 1 --prompt-concurrency 1 \
    --prompt-cache-size 2 --prompt-cache-bytes 2GB \
    --max-tokens 4096 --temp 1.0 --chat-template-args '{"reasoning_effort":"medium"}' "$@"
)

list() {
  if [[ "$#" -eq 1 && ( "$1" == "--models" || "$1" == "--model" ) ]]; then
    printf '%-20s %s\n' \
      "inkling-server" "Inkling 2 Mini oQ6 and oQ4 — oMLX + DSpark on :8089" \
      "inkling-oq4" "Alias for inkling-server (shared oMLX on :8089)" \
      "inkling-bare-speed" "Inkling 2 Mini Bare Speed — MTPLX on :8000" \
      "inkling-3bit" "Inkling 2 Mini Abliterated 3-bit — MLX-LM on :8091" \
      "mlx-whisper-server" "MLX Whisper dictation — F5 while enabled"
    return 0
  fi

  echo "Usage: list --model (or --models)"
  return 2
}

# Remove retired launchers when this file is sourced in an existing shell.
unfunction qwen3.8-mlx qwen3.8-mlx6 qwen3.8-mlx8 _qwen38_mlx \
  qwen-server qwenmlx-server qwen3.6-mlx prism-server \
  qwen2.1-image qwen3.8-GGUF qwen3.8-flash-next \
  qwen3.8-splash8 qwen3.8-splash6 _qwen38_splash \
  llm-server-local _mtplx_server_local _mlx_vlm_primary_local \
  _mlx_vlm_secondary_local _register_private_command 2>/dev/null || true

# AWS credentials for Pi (amazon-bedrock provider)
export AWS_PROFILE=default
export AWS_REGION=us-east-1

pi() {
  LOCAL_LLM_API_KEY="$LOCAL_LLM_API_KEY" \
  NVIDIA_API_KEY="$(security find-generic-password -a "$USER" -s nvidia-nim -w)" \
    command pi "$@"
}

opencode() {
  LOCAL_LLM_API_KEY="$LOCAL_LLM_API_KEY" command opencode "$@"
}

# AIChat via NVIDIA NIM (API key remains in macOS Keychain)
aichat() {
  local nvidia_api_key
  nvidia_api_key="$(security find-generic-password -a "$USER" -s nvidia-nim -w)" || {
    echo "Unable to read the NVIDIA API key from macOS Keychain." >&2
    return 1
  }
  NVIDIA_API_KEY="$nvidia_api_key" command aichat "$@"
}
alias ai='aichat'

[[ -r "$HOME/.config/aichat/integration.zsh" ]] && source "$HOME/.config/aichat/integration.zsh"

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"
eval "$(zoxide init zsh)"

# Center Markdown with native margins; never pipe the interactive screen.
# Use `command glow` for the unmodified CLI.
glow() {
  if [[ ! -t 1 ]]; then
    command glow "$@"
    return
  fi

  # ponytail: margins are set on launch; reopen Glow after resizing.
  local columns=${COLUMNS:-80}
  local padding=$(( columns > 100 ? (columns - 92 + 1) / 2 : columns > 8 ? 4 : 0 ))
  command glow --width "$columns" --style =(jq --argjson margin "$padding" \
    '.document.margin = $margin' "$HOME/.config/glow/dark.json") "$@"
}

# CloakBrowser — stealth Chromium with Decodo proxy
cloak() {
  local URL="${1:-about:blank}"
  local PROFILE="$HOME/.cloakbrowser/profile"
  mkdir -p "$PROFILE"
  local proxy_url="${DECODO_PROXY_URL:-}"
  if [[ -z "$proxy_url" ]]; then
    echo "Set DECODO_PROXY_URL in $HOME/dotfiles/.env."
    return 1
  fi

  open -a "Chromium" --args \
    --proxy-server="$proxy_url" \
    --fingerprint-platform=macos \
    --no-sandbox \
    --ignore-gpu-blocklist \
    --user-data-dir="$PROFILE" \
    "$URL"
}
setopt extended_glob
source <(fzf --zsh)
bindkey '^R' fzf-history-widget
