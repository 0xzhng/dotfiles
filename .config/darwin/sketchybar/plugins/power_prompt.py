"""Only one SketchyBar restart/shutdown confirmation per login user."""
import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys

LABELS = {'restart': 'Restart', 'shutdown': 'Shut Down'}


def main(action):
    label = LABELS[action]
    path = Path.home() / 'Library/Caches/sketchybar-power-prompt.lock'
    with path.open('a+') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            lock.seek(0)
            owner = lock.read().strip() or 'Power confirmation already open'
            # Pass the message as data, never as executable AppleScript.
            subprocess.run(['osascript', '-e', 'on run argv', '-e',
                            'display notification (item 1 of argv) with title "Apple menu"',
                            '-e', 'end run', owner], check=True)
            return
        lock.seek(0)
        lock.truncate()
        message = f'{label} confirmation already open'
        try:
            space = json.loads(subprocess.check_output(['yabai', '-m', 'query', '--spaces', '--space']))
            message += f" on desktop {int(space['index'])}"
        except (OSError, ValueError, KeyError, subprocess.CalledProcessError):
            pass  # Confirmation still works without yabai.
        lock.write(message)
        lock.flush()
        # Keep the kernel lock alive for exactly the dialog process lifetime, including abnormal exits.
        os.set_inheritable(lock.fileno(), True)
        os.execl('/usr/bin/osascript', 'osascript', str(Path(__file__).with_name('apple_menu.applescript')), action)


if __name__ == '__main__':
    main(sys.argv[1])
