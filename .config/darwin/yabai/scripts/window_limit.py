"""Keep five tiled windows per desktop without following background windows."""
import fcntl
import json
from pathlib import Path
import subprocess
import sys


def yabai(*args):
    return subprocess.check_output(['yabai', '-m', *map(str, args)], text=True)


def query(*args):
    return json.loads(yabai('query', *args))


def tiled(w):
    return (w['subrole'] == 'AXStandardWindow' and not any(w[k] for k in
            ('is-floating', 'is-minimized', 'is-sticky', 'is-native-fullscreen')))


def enforce(wid, startup=False):
    windows = [w for w in query('--windows') if tiled(w)]
    w = next((w for w in windows if w['id'] == wid), None)
    if not w:
        return
    source = w['space']
    counts = {}
    for win in windows:
        counts[win['space']] = counts.get(win['space'], 0) + 1
    if counts[source] <= 5:
        return
    spaces = query('--spaces')
    candidates = [s for s in spaces if not s['is-native-fullscreen'] and
                  s['type'] != 'float' and counts.get(s['index'], 0) < 5]
    current = query('--windows', '--window', wid)
    if current['space'] != source or not tiled(current):
        return
    if not candidates:
        yabai('window', wid, '--toggle', 'float')
        return
    target = min(candidates, key=lambda s: (s['display'] != w['display'],
                 abs(s['index'] - source), s['index']))['index']
    follow = not startup and w['has-focus'] and current['has-focus']
    yabai('window', wid, '--space', target)  # Failure must not change focus.
    if follow and query('--spaces', '--space')['index'] == source:
        yabai('space', '--focus', target)
        yabai('window', '--focus', wid)
    elif not startup:
        try:
            subprocess.run(['sketchybar', '--trigger', 'window_overflow', f'TARGET={target}'], check=False)
        except FileNotFoundError:
            pass  # The bar is optional; the window already moved.


def main(action):
    lock = Path.home() / 'Library/Caches/yabai-window-limit.lock'
    with lock.open('a') as stream:
        fcntl.flock(stream, fcntl.LOCK_EX)  # Concurrent creations must not fill the same last slot.
        if action != 'startup':
            enforce(int(action))
            return
        groups = {}
        for w in query('--windows'):
            if tiled(w):
                groups.setdefault(w['space'], []).append(w['id'])
        for ids in groups.values():
            for wid in sorted(ids)[5:]:
                try:
                    enforce(wid, startup=True)
                except subprocess.CalledProcessError:
                    continue  # One closed window must not stop the startup sweep.


if __name__ == '__main__':
    main(sys.argv[1])
