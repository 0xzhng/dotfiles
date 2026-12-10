#!/usr/bin/env sh

# ============================================================
# Secondary Display BSP Script
# Sets all spaces on non-primary displays to BSP layout so
# windows auto-tile. Yabai's BSP picks the split axis from
# the container's aspect ratio, so:
#   - landscape (horizontal) monitors → side-by-side splits
#   - portrait  (vertical)   monitors → stacked top/bottom splits
# Orientation is handled implicitly; no extra logic needed.
# ============================================================

DISPLAYS_JSON=$(yabai -m query --displays 2>/dev/null) || exit 0
DISPLAY_COUNT=$(printf '%s' "$DISPLAYS_JSON" | jq 'length')

[ "$DISPLAY_COUNT" -lt 2 ] && exit 0

PRIMARY=1

SECONDARY_DISPLAYS=$(printf '%s' "$DISPLAYS_JSON" | jq -r --arg p "$PRIMARY" '.[] | select(.index != ($p | tonumber)) | .index')

for disp_idx in $SECONDARY_DISPLAYS; do
    SPACES=$(yabai -m query --spaces 2>/dev/null | jq -r --arg d "$disp_idx" '.[] | select(.display == ($d | tonumber)) | .index')
    for spc_idx in $SPACES; do
        yabai -m config --space "$spc_idx" layout bsp 2>/dev/null || true

        yabai -m config --space "$spc_idx" split_type auto
    done

done
