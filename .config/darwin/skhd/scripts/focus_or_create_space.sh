#!/bin/zsh

# Numbered workspaces are ordinary desktops on display 1. Zero is display 2.
script_dir=${0:A:h}
workspace=$1
mode=${2:-focus}
case "$workspace:$mode" in
    (startup:focus|next:focus|[0-9]:focus|[0-9]:move) ;;
    (*) exit 1 ;;
esac

if [[ $mode == move ]]; then
    window=$(yabai -m query --windows --window mouse 2>/dev/null || yabai -m query --windows --window) || exit 1
    window_id=$(jq -er '.id' <<< "$window") || exit 1
fi

# skhd launches a separate process per keypress; serialize Space mutations.
lock=$HOME/Library/Caches/yabai-workspaces.lock
touch "$lock" && zmodload zsh/system && zsystem flock -t 10 -f lockfd "$lock" || exit 1

read_spaces() {
    spaces=$(yabai -m query --spaces) || return 1
    desktops=$(jq -ce '[.[] | select(."is-native-fullscreen" == false)] | sort_by(.index)' <<< "$spaces")
}

mission_control() {
    local display_info x y count
    display_info=$(yabai -m query --displays --display "$1") || return 1
    read -r x y count <<< "$(jq -er '[.frame.x, .frame.y, (.spaces | length)] | @tsv' <<< "$display_info")" || return 1
    /usr/bin/osascript "$script_dir/mission_control_space.applescript" "$x" "$y" "$count"
}

wait_for_count() {
    local i
    for i in {1..10}; do
        read_spaces || return 1
        [[ $(count_desktops "$1") == "$2" ]] && return 0
        sleep 0.05
    done
    return 1
}

count_desktops() {
    jq -r --argjson display "$1" '[.[] | select(.display == $display)] | length' <<< "$desktops"
}

read_spaces || exit 1
if [[ $workspace == 0 ]]; then
    target=$(jq -r '.[] | select(.display == 2 and ."is-visible") | .index' <<< "$spaces")
    [[ -n $target ]] || exit 0 # No secondary display connected.
    if [[ $mode == move ]]; then
        yabai -m window "$window_id" --space "$target" || exit 1
    fi
    yabai -m display --focus 2
    exit $?
fi

count=$(count_desktops 1) || exit 1
(( count > 0 )) || exit 1
case $workspace in
    (startup) target_count=9 ;;
    (next) target_count=$((count + 1)) ;;
    (*) target_count=$workspace ;;
esac
# shortcut: jumping ahead fills intermediate desktop numbers; add persistent IDs if sparse numbering is needed.
while (( count < target_count )); do
    expected=$((count + 1))
    yabai -m space --create 1 2>/dev/null
    if ! wait_for_count 1 "$expected"; then
        # Some Tahoe builds report success without actually adding a Space.
        mission_control 1 && wait_for_count 1 "$expected" || exit 1
    fi
    count=$expected
done

[[ $workspace == startup ]] && exit 0
target=$(jq -er --argjson workspace "$target_count" '[.[] | select(.display == 1)][$workspace - 1].index' <<< "$desktops") || exit 1
if [[ $mode == move ]]; then
    yabai -m window "$window_id" --space "$target" || exit 1
fi
if ! jq -e --argjson target "$target" 'any(.[]; .index == $target and ."has-focus")' <<< "$spaces" >/dev/null; then
    yabai -m space --focus "$target"
fi
