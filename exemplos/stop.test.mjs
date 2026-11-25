import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const config = JSON.parse(readFileSync(new URL('./settings.json', import.meta.url), 'utf8'));
const { command, args } = config.hooks.Stop[0].hooks[0];
const projectDir = fileURLToPath(new URL('../', import.meta.url));
const hookArgs = args.map(arg => arg.replace('${CLAUDE_PROJECT_DIR}/', projectDir));

test('Stop respeita o BOM, o status do evento e a checagem do projeto', t => {
  const cwd = mkdtempSync(join(tmpdir(), 'stop teste '));
  t.after(() => rmSync(cwd, { recursive: true, force: true }));
  const run = input => {
    const result = spawnSync(command, hookArgs, { input, encoding: 'utf8', timeout: 5000 });
    assert.ifError(result.error);
    assert.equal(result.stdout, '');
    return result;
  };

  assert.equal(run(JSON.stringify({ cwd, stop_hook_active: false })).status, 0);
  writeFileSync(join(cwd, 'PENDENCIAS.txt'), 'Revisar o exemplo.');
  for (const bom of ['', '\uFEFF']) {
    for (const stop_hook_active of [false, true]) {
      const { status, stderr } = run(bom + JSON.stringify({ cwd, stop_hook_active }));
      const expected = stop_hook_active ? 0 : 2;
      assert.equal(status, expected);
      assert.equal(stderr.includes('PENDENCIAS.txt'), !stop_hook_active);
      console.log('BOM=' + Boolean(bom) + ' stop_hook_active=' + stop_hook_active + ' exit=' + status);
    }
  }
  assert.equal(run('{').status, 2);
});
