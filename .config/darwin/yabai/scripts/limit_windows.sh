#!/usr/bin/env bash
set -eu
sleep 0.1 # Allow yabai to register the new window.
exec /usr/bin/python3 "$(dirname "$0")/window_limit.py" "${YABAI_WINDOW_ID:?}"
