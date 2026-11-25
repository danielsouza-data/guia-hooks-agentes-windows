import { readFileSync, statSync } from 'node:fs';
import { isAbsolute, join } from 'node:path';

try {
  const event = JSON.parse(readFileSync(0, 'utf8').replace(/^\uFEFF/u, ''));
  if (typeof event?.stop_hook_active !== 'boolean') {
    throw new Error('stop_hook_active precisa ser booleano.');
  }
  if (event.stop_hook_active) process.exit(0);

  if (typeof event.cwd !== 'string' || !isAbsolute(event.cwd)) {
    throw new Error('cwd precisa ser um caminho absoluto.');
  }
  if (statSync(join(event.cwd, 'PENDENCIAS.txt'), { throwIfNoEntry: false })) {
    throw new Error('Resolva as pendências registradas em PENDENCIAS.txt.');
  }
} catch (error) {
  console.error('Stop: ' + error.message);
  process.exitCode = 2;
}
