"""Exercise the real macOS lock with a harmless stand-in for the system actions."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
import unittest


class PowerPrompt(unittest.TestCase):
    def test_shared_lock_and_crash_recovery(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'Library/Caches').mkdir(parents=True)
            script = root / 'power_prompt.py'
            shutil.copy(Path(__file__).resolve().parents[1] / 'plugins' / script.name, script)
            dialog = root / 'apple_menu.applescript'
            dialog.write_text('delay 20\n')
            for name, body in [('yabai', '''echo '{"index":5}' '''),
                               ('osascript', 'for arg do last=$arg; done; printf "%s" "$last" > "$HOME/notice"')]:
                shim = root / name
                shim.write_text('#!/bin/sh\n' + body)
                shim.chmod(0o755)
            env = dict(os.environ, HOME=tmp, PATH=tmp + ':' + os.environ['PATH'])
            cmd = [sys.executable, str(script)]
            first = subprocess.Popen(cmd + ['restart'], env=env)
            try:
                for _ in range(100):
                    if 'osascript' in subprocess.check_output(['ps', '-p', str(first.pid), '-o', 'comm='], text=True):
                        break
                    time.sleep(.03)
                else:
                    self.fail('first confirmation did not start')
                subprocess.run(cmd + ['shutdown'], env=env, timeout=3, check=True)
                self.assertEqual((root / 'notice').read_text(), 'Restart confirmation already open on desktop 5')
            finally:
                first.kill()
                first.wait()
            dialog.write_text('return "new confirmation"\n')
            self.assertEqual(subprocess.check_output(cmd + ['shutdown'], env=env, timeout=3, text=True).strip(), 'new confirmation')
