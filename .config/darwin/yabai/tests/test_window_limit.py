import subprocess
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'scripts'))
import window_limit as limit


class WindowLimit(unittest.TestCase):
    def simulate(self, focus=True, fail=False, startup=False, floated=False, all_full=False):
        base = dict(space=5, display=1, subrole='AXStandardWindow', **{
            'is-floating': False, 'is-sticky': False, 'is-minimized': False,
            'is-native-fullscreen': False, 'has-focus': focus})
        windows = [dict(base, id=i) for i in range(6)]
        windows[-1]['is-floating'] = floated
        spaces = [dict(index=i, display=d, type='bsp', **{'is-native-fullscreen': full})
                  for i, d, full in [(5, 1, False), (4, 1, True), (8, 1, False),
                                     (6, 2, False), (1, 1, False)]]
        if all_full:
            spaces = spaces[:2]
        data = {('--windows',): windows, ('--windows', '--window', 5): windows[-1],
                ('--spaces',): spaces, ('--spaces', '--space'): {'index': 5}}
        with patch.object(limit, 'query', side_effect=lambda *k: data[k]), patch.object(limit, 'yabai') as run, patch.object(subprocess, 'run') as notify:
            if fail:
                run.side_effect = subprocess.CalledProcessError(1, 'move')
                with self.assertRaises(subprocess.CalledProcessError):
                    limit.enforce(5)
            else:
                limit.enforce(5, startup)
            if not (focus or fail or startup or floated or all_full):
                notify.assert_called_once_with(['sketchybar', '--trigger', 'window_overflow', 'TARGET=8'], check=False)
            else:
                notify.assert_not_called()
            return [c.args for c in run.call_args_list]

    def test_policy(self):
        move = ('window', 5, '--space', 8)
        self.assertEqual(self.simulate(), [move, ('space', '--focus', 8), ('window', '--focus', 5)])
        for options in ({'focus': False}, {'fail': True}, {'startup': True}):
            self.assertEqual(self.simulate(**options), [move])
        self.assertEqual(self.simulate(floated=True), [])
        self.assertEqual(self.simulate(all_full=True), [('window', 5, '--toggle', 'float')])
