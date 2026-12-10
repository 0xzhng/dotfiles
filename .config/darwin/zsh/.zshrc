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


_omlx_model_server() (
  local model="$1" port="$2" base="$3" model_dir="$4" key_file="$5" models
  shift 5
  [[ -s "$key_file" ]] || { print -u2 "Missing oMLX API key: $key_file"; return 1; }
  [[ -f "$model_dir/$model/config.json" ]] || { print -u2 "Missing oMLX model: $model_dir/$model"; return 1; }
  export OMLX_API_KEY="$(<"$key_file")"
  if models=$(curl -fs --max-time 2 -H "Authorization: Bearer $OMLX_API_KEY" "http://127.0.0.1:$port/v1/models"); then
    if ! jq -e --arg model "$model" 'any(.data[]?; .id == $model and .owned_by == "omlx")' >/dev/null <<< "$models"; then
      print -u2 "Port $port is serving a different backend or model set."
      return 1
    fi
    if (( $# )); then
      print -u2 "$model is already serving on port $port; stop it before changing options."
      return 1
    fi
    print "$model is already serving on port $port."
    return 0
  fi
  # Environment overrides leave the saved listener and model-directory settings intact.
  export OMLX_HOST=127.0.0.1 OMLX_PORT="$port" OMLX_MODEL_DIR="$model_dir"
  exec /opt/homebrew/bin/omlx serve --base-path "$base" "$@"
)

inkling-omlx-server() {
  _omlx_model_server Inkling-2-Mini-Uncensored-oQ6-mtp 8089 "$HOME/.omlx" \
    "$HOME/.omlx/models" "$HOME/.omlx/inkling-api-key" "$@"
}

inkling-server() (
  local base="$HOME/.local/state/inkling-omlx" model=Inkling-2-Mini-Uncensored-oQ6-mtp models
  local runtime="$HOME/.local/state/omlx-qwen4/splash-1.7.7/runtime"
  local target="$HOME/.omlx/models/$model" key_file="$HOME/.omlx/inkling-api-key"
  local draft="$HOME/.cache/huggingface/hub/models--incoai--Inkling-2-Mini-DFlash2/snapshots/4f9088ea66c21f2b99ed657d1941c306b03e84d2"
  [[ -x "$runtime/python/bin/python3" && -s "$key_file" && -f "$target/config.json" && -f "$draft/config.json" ]] || {
    print -u2 'Missing Inkling Splash runtime, API key, model, or DFlash2 draft.'; return 1
  }
  umask 077
  export SPLASH_API_KEY="$(<"$key_file")" SPLASH_DATA_DIR="$base/splash-data"
  if models=$(curl -fs --max-time 2 -H "Authorization: Bearer $SPLASH_API_KEY" http://127.0.0.1:8089/v1/models); then
    if (( $# )) || ! jq -e --arg model "$model" 'any(.data[]?; .id == $model and .owned_by == "splash")' >/dev/null <<< "$models"; then
      print -u2 'Port 8089 is in use; stop the current server before changing the backend or options.'; return 1
    fi
    print 'Inkling Splash is already serving on port 8089.'
    return 0
  fi
  exec "$runtime/python/bin/python3" -s -u "$runtime/install/launcher.py" serve \
    --model "TokenAI-zer/$model" --model-dir "$target" --served-model-name "$model" --announce-served-name \
    --draft-model "$draft" --offline --host 127.0.0.1 --port 8089 --no-webui \
    --allowed-host 100.115.35.125 --allowed-host mb-001.tail3f2aef.ts.net --allowed-host os-001.tail3f2aef.ts.net \
    --max-context 1010000 --max-concurrent-requests 1 --weights original --kv-format int8 \
    --sampling-default temperature=1.0 --sampling-default top_p=0.95 \
    --persistent-cache --cache-dir "$base/splash-prefix-cache" "$@"
)

qwen4-server() (
  local base="$HOME/.local/state/omlx-qwen4"
  local splash="$base/splash-1.7.7" model=Qwen4-35B-A3B-Uncensored-oQ6e-mtp models
  local draft="$HOME/.cache/huggingface/hub/models--RadixArk--Qwen4-35B-A3B-Dflash2/snapshots/cb9d9b21871526620506c9a6fb4d3f5ffff1bdc7"
  [[ -x "$splash/runtime/python/bin/python3" && -s "$base/api-key" && -f "$draft/config.json" ]] || {
    print -u2 'Missing Qwen4 Splash runtime, API key, or DFlash2 draft.'; return 1
  }
  export SPLASH_API_KEY="$(<"$base/api-key")" HF_HOME="$splash/hf" HF_HUB_CACHE="$splash/hf/hub"
  if models=$(curl -fs --max-time 2 -H "Authorization: Bearer $SPLASH_API_KEY" http://127.0.0.1:8092/v1/models); then
    if (( $# )) || ! jq -e --arg model "$model" 'any(.data[]?; .id == $model and .owned_by == "splash")' >/dev/null <<< "$models" ||
      ! curl -fs --max-time 2 -H "Authorization: Bearer $SPLASH_API_KEY" http://127.0.0.1:8092/status | jq -e 'has("maximum_context_tokens") and has("verify_rows")' >/dev/null; then
      print -u2 'Port 8092 is in use; stop the current server before changing the backend or options.'; return 1
    fi
    print 'Qwen4 Splash is already serving on port 8092.'
    return 0
  fi
  exec "$splash/runtime/python/bin/python3" -s -u "$splash/runtime/install/launcher.py" serve \
    --model "vanch007/$model" --served-model-name "$model" --announce-served-name \
    --draft-model "$draft" --offline --host 127.0.0.1 --port 8092 --no-webui \
    --allowed-host 100.115.35.125 --max-context 1048576 --max-concurrent-requests 1 --weights original --kv-format int8 "$@"
)

llm() {
  local helper="$HOME/dotfiles/.config/darwin/zsh/llm_servers.py" launcher
  case "${1:-status}" in
    models) (( $# == 1 )) || { llm help >&2; return 2; }; list --models ;;
    status|stop) python3 "$helper" "${@:-status}" ;;
    start)
      launcher=$(python3 "$helper" "$@") || return $?
      [[ -z "$launcher" ]] || "$launcher"
      ;;
    help|-h|--help)
      print -r -- 'llm status [inkling|qwen4]   Show listeners, weight residency and requests (default).
llm models                   List configured launchers.
llm start inkling|qwen4      Start in this terminal; Ctrl+C stops it.
llm stop inkling|qwen4       Gracefully stop the verified local server if idle.'
      ;;
    *) llm help >&2; return 2 ;;
  esac
}

list() {
  if [[ "$#" -eq 1 && ( "$1" == "--servers" || "$1" == "--server" ) ]]; then
    llm status
    return $?
  fi
  if [[ "$#" -eq 1 && ( "$1" == "--models" || "$1" == "--model" ) ]]; then
    printf '%-20s %s\n' \
      "inkling-server" "Inkling 2 Mini oQ6 — Splash + INT8 KV + DFlash2 on :8089" \
      "inkling-omlx-server" "Inkling oMLX rollback — stop Splash first (same port)" \
      "qwen4-server" "Qwen4 35B A3B oQ6e — Splash + INT8 KV + DFlash2 on :8092" \
      "mlx-whisper-server" "Remote Arch Whisper dictation — F5 while enabled"
    return 0
  fi

  print -u2 'Usage: list --models | list --servers (or llm help)'
  return 2
}

# Remove retired launchers when this file is sourced in an existing shell.
unfunction qwen4-omlx-server qwen3.8-mlx qwen3.8-mlx6 qwen3.8-mlx8 _qwen38_mlx \
  qwen-server qwenmlx-server qwen3.6-mlx prism-server \
  qwen2.1-image qwen3.8-GGUF qwen3.8-flash-next \
  qwen3.8-splash8 qwen3.8-splash6 _qwen38_splash \
  inkling-bare-speed inkling-3bit inkling-oq4 \
  llm-server-local _mtplx_server_local _mlx_vlm_primary_local \
  _mlx_vlm_secondary_local _register_private_command 2>/dev/null || true

# AWS credentials for Pi (amazon-bedrock provider)
export AWS_PROFILE=default
export AWS_REGION=us-east-1

pi() {
  if [[ ${1:-} == clean ]]; then
    shift
    local base="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}" profile="$HOME/.pi/agent-clean"
    local modules="$base/npm/node_modules" config file
    mkdir -p -m 700 "$profile" || return
    for file in auth.json models.json; do
      [[ -e "$profile/$file" || -L "$profile/$file" || ! -e "$base/$file" ]] ||
        ln -s "$base/$file" "$profile/$file" || return
    done
    if [[ ! -e "$profile/settings.json" ]]; then
      local settings
      settings=$(jq '{defaultProvider, defaultModel, defaultThinkingLevel, transport} | with_entries(select(.value != null))' \
        "$base/settings.json") || return
      print -r -- "$settings" > "$profile/settings.json" || return
    fi
    config=$(mktemp "$profile/mcp.XXXXXXXX") || return
    if ! jq -e '.mcpServers.firecrawl | select(type == "object") | {mcpServers: {firecrawl: (. + {exposure: "deferred"})}}' \
      "$base/mcp.json" > "$config" || ! mv -f "$config" "$profile/mcp.json"; then
      rm -f "$config"
      print -u2 'pi clean: could not load the Firecrawl MCP configuration'
      return 1
    fi
    set -- --agent-dir "$profile" --no-approve --no-extensions --no-skills --no-context-files --no-prompt-templates \
      -e builtin:mcp -e builtin:tool-search \
      -e "$modules/context-mode/pi/index.js" -e "$modules/pi-subagents/bundle/index.js" \
      -e "$HOME/dotfiles/.config/darwin/zsh/pi-clean.mjs" \
      --tools 'ctx_*,subagent,tool_search,mcp__firecrawl__*' "$@"
  fi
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
