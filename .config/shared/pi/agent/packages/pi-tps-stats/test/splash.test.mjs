import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { mkdtemp, mkdir, rm, writeFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createInterface } from 'node:readline';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

// Exercise the installed Pi's raw stream hook, normalizer, and actual widget together.
test('local final TPS uses only matching, valid server timings', { timeout: 45_000 }, async (t) => {
  const home = await mkdtemp(join(process.env.PI_SCRATCHPAD_DIR || tmpdir(), 'pi-tps-test-'));
  t.after(() => rm(home, { recursive: true, force: true }));
  let rate, timingId, n = 0;
  const server = createServer(async (req, res) => {
    for await (const _ of req) { /* drain request */ }
    res.writeHead(200, { 'content-type': 'text/event-stream' });
    const id = `fixture-${++n}`;
    function chunk(choices, extra) {
      res.write(`data: ${JSON.stringify({ id, object: 'chat.completion.chunk', model: 'fixture', choices, ...extra })}\n\n`);
    }
    chunk([{ index: 0, delta: { role: 'assistant', content: 'ok' }, finish_reason: null }]);
    chunk([{ index: 0, delta: {}, finish_reason: 'stop' }], rate === undefined ? {} : {
      id: timingId || id, timings: { predicted_per_second: rate, predicted_ms: 1000 },
    });
    chunk([], { usage: { prompt_tokens: 20, completion_tokens: 80, total_tokens: 100 } });
    res.end('data: [DONE]\n\n');
  });
  server.listen(0, '127.0.0.1'); await once(server, 'listening');
  t.after(() => { server.closeAllConnections(); server.close(); });
  const agent = join(home, '.pi', 'agent'); await mkdir(agent, { recursive: true });
  const model = { baseUrl: `http://127.0.0.1:${server.address().port}/v1`, api: 'openai-completions', apiKey: 'test', models: [{ id: 'fixture', contextWindow: 8192, maxTokens: 256 }] };
  await writeFile(join(agent, 'models.json'), JSON.stringify({ providers: { omlx: model, 'splash-qwen4': model, 'other-local': model } }));
  const pi = spawn('pi', ['--mode', 'rpc', '--offline', '--no-mcp', '--no-session', '--no-tools', '--no-skills', '-ne', '-e', fileURLToPath(new URL('../src/index.ts', import.meta.url)), '--provider', 'omlx', '--model', 'fixture'], {
    cwd: home, env: { PATH: process.env.PATH, HOME: home, PI_CODING_AGENT_DIR: agent, PI_OFFLINE: '1' }, stdio: ['pipe', 'pipe', 'inherit'],
  });
  t.after(() => pi.kill());
  const lines = createInterface({ input: pi.stdout })[Symbol.asyncIterator]();
  async function command(cmd, until) {
    pi.stdin.write(JSON.stringify(cmd) + '\n'); let widget = '';
    for (;;) {
      const { value, done } = await lines.next(); assert.ok(!done, 'Pi exited before the response');
      const e = JSON.parse(value); assert.notEqual(e.success, false, e.error);
      if (e.widgetKey === 'tps-stats' && e.widgetLines?.[0]) widget = e.widgetLines[0];
      if (until(e)) return widget;
    }
  }
  const prompt = () => command({ type: 'prompt', message: 'test' }, e => e.type === 'agent_end');
  const select = provider => command({ type: 'set_model', provider, modelId: 'fixture' }, e => e.type === 'response' && e.command === 'set_model');
  rate = 42; assert.match(await prompt(), /TPS 42\.0 tok\/s \(server\), avg 42\.0 tok\/s, TTFT/);
  await select('splash-qwen4'); rate = 60; assert.match(await prompt(), /TPS 60\.0 tok\/s \(server\), avg 51\.0 tok\/s, TTFT/);
  for (rate of [undefined, 0, -1, '42']) assert.match(await prompt(), /tok\/s \(client\), avg .*TTFT/);
  rate = 42; timingId = 'other-request'; assert.match(await prompt(), /tok\/s \(client\)/);
  timingId = undefined; await select('other-local'); const other = await prompt();
  assert.match(other, /TPS .*TTFT/); assert.doesNotMatch(other, /\((server|client)\)/);
});
