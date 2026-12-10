import contextlib
import io
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import threading
import unittest
from unittest.mock import patch

import llm_servers as cli


class ServerTests(unittest.TestCase):
    def test_idle_start_and_unknown_name(self):
        with patch.object(cli, 'listener', return_value=None), contextlib.redirect_stdout(io.StringIO()) as out:
            self.assertEqual(cli.main(['start', 'qwen4']), 0)
            self.assertEqual(out.getvalue().strip(), 'qwen4-server')
        with patch.object(cli, 'listener') as probe, contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(cli.main(['stop', 'not-a-profile']), 2)
            probe.assert_not_called()

    def test_changed_identity_never_signalled(self):
        with patch.object(cli, 'listener', side_effect=[(123, 'old'), (123, 'new')]), \
             patch.object(cli, 'status', return_value=(0, 'resident')), patch('os.kill') as kill:
            with self.assertRaisesRegex(ValueError, 'changed'):
                cli.manage('stop', 'qwen4', cli.SERVERS['qwen4'])
            kill.assert_not_called()

    def test_real_listener_only_stops_when_verified_and_idle(self):
        # An inherited ephemeral loopback socket keeps the fixture off the real model ports.
        with tempfile.TemporaryDirectory(dir=os.getenv('PI_SCRATCHPAD_DIR')) as td, socket.socket() as sock:
            home = Path(td)
            (home / 'server').mkdir()
            (home / 'server/__init__.py').touch()
            (home / 'server/server.py').write_text('''
from http.server import HTTPServer, BaseHTTPRequestHandler
from pathlib import Path
import os, socket
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        ok = self.path == '/status' and self.headers.get('Authorization') == 'Bearer fixture'
        self.send_response(200 if ok else 401); self.end_headers()
        self.wfile.write(Path('response.json').read_bytes())
    def log_message(self, *args): pass
s = HTTPServer(('127.0.0.1', 0), Handler, bind_and_activate=False)
s.socket.close(); s.socket = socket.socket(fileno=int(os.environ['FD']))
s.server_activate(); print('ready', flush=True); s.serve_forever()
''')
            sock.bind(('127.0.0.1', 0)); port = sock.getsockname()[1]
            spec = cli.Server(port, 'fixture/model', 'key')
            (home / 'key').write_text('fixture')
            proc = subprocess.Popen([sys.executable, '-m', 'server.server', '--model', spec.model, '--port', str(port)],
                                    cwd=home, env={**os.environ, 'FD': str(sock.fileno())}, pass_fds=(sock.fileno(),),
                                    stdout=subprocess.PIPE, text=True)
            sock.close()
            try:
                self.assertEqual(proc.stdout.readline().strip(), 'ready')
                lock = home / f'Library/Application Support/Splash/runtime/serve-{port}.lock'
                lock.parent.mkdir(parents=True)
                record = dict(pid=proc.pid, model=spec.model, port=port, host='127.0.0.1')
                response = home / 'response.json'
                with patch.dict(os.environ, HOME=td), contextlib.redirect_stdout(io.StringIO()):
                    lock.write_text(json.dumps({**record, 'model': 'unrelated'}))
                    with self.assertRaisesRegex(ValueError, 'no matching Splash lock'):
                        cli.manage('stop', 'fixture', spec)
                    lock.write_text(json.dumps(record))
                    response.write_text('{}')
                    with self.assertRaisesRegex(ValueError, 'active requests'):
                        cli.manage('stop', 'fixture', spec)
                    response.write_text(json.dumps({'active_requests': [{}], 'weights': {'released': False}}))
                    with self.assertRaisesRegex(ValueError, 'wait and retry'):
                        cli.manage('stop', 'fixture', spec)
                    self.assertIsNone(proc.poll())
                    response.write_text(json.dumps({'active_requests': [], 'weights': {'released': True}}))
                    self.assertEqual(cli.status(spec), (0, 'released'))
                    waiter = threading.Thread(target=proc.wait); waiter.start()
                    cli.manage('stop', 'fixture', spec)
                    waiter.join(timeout=2)
                    self.assertEqual(proc.returncode, -15)
            finally:
                if proc.poll() is None:
                    proc.terminate(); proc.wait(timeout=3)
                proc.stdout.close()


if __name__ == '__main__':
    unittest.main()
