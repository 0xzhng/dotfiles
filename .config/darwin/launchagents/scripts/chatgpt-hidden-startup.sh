#!/bin/zsh

# Wait for Hammerspoon, then suppress delayed startup windows for a bounded period.
# Ctrl+Space cancels the guard inside Hammerspoon before showing the app.
for attempt in {1..60}; do
    result=$(/opt/homebrew/bin/hs -c 'return dofile(hs.configdir .. "/chatgpt-start-hidden.lua")' 2>/dev/null | /usr/bin/tail -n 1)
    case "$result" in
        stop) exit 0 ;;
        failed) exit 1 ;;
    esac
    /bin/sleep 0.25
done
[[ "$result" == guarding ]]
