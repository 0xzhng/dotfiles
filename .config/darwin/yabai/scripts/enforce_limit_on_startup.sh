#!/usr/bin/env bash
set -eu
sleep 1
exec /usr/bin/python3 "$(dirname "$0")/window_limit.py" startup
