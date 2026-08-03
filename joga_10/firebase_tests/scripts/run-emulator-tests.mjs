import { spawn, spawnSync } from 'node:child_process';
import net from 'node:net';
import { fileURLToPath } from 'node:url';

const harnessDir = fileURLToPath(new URL('..', import.meta.url));
const firebaseCli = fileURLToPath(
  new URL('../node_modules/firebase-tools/lib/bin/firebase.js', import.meta.url),
);
const ports = [8080, 9099, 9199];

function portIsOpen(port) {
  return new Promise((resolve) => {
    const socket = net.createConnection({ host: '127.0.0.1', port });
    socket.setTimeout(300);
    socket.once('connect', () => {
      socket.destroy();
      resolve(true);
    });
    socket.once('timeout', () => {
      socket.destroy();
      resolve(false);
    });
    socket.once('error', () => resolve(false));
  });
}

async function waitUntilReady(timeoutMs = 150_000) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if ((await Promise.all(ports.map(portIsOpen))).every(Boolean)) return;
    await new Promise((resolve) => setTimeout(resolve, 500));
  }
  throw new Error('Firebase emulators did not become ready within 150 seconds.');
}

async function run(command, args) {
  return new Promise((resolve, reject) => {
    const child = spawn(command, args, {
      cwd: harnessDir,
      stdio: 'inherit',
      windowsHide: true,
    });
    child.once('error', reject);
    child.once('exit', (code, signal) => {
      if (code === 0) resolve();
      else reject(new Error(`Test process exited with ${code ?? signal}`));
    });
  });
}

if ((await Promise.all(ports.map(portIsOpen))).some(Boolean)) {
  throw new Error('One or more emulator ports are already in use.');
}

const emulator = spawn(
  process.execPath,
  [
    firebaseCli,
    'emulators:start',
    '--project',
    'demo-joga10',
    '--config',
    '../firebase.json',
    '--only',
    'auth,firestore,storage',
  ],
  { cwd: harnessDir, stdio: 'inherit', windowsHide: true },
);

try {
  await waitUntilReady();
  await run(process.execPath, [
    '--test',
    '--test-concurrency=1',
    'test/rules.test.mjs',
    'test/partida-migration.test.mjs',
  ]);
} finally {
  if (process.platform === 'win32') {
    // Kill only the exact process tree started above (CLI + emulator children).
    spawnSync('taskkill', ['/pid', String(emulator.pid), '/T', '/F'], {
      stdio: 'ignore',
      windowsHide: true,
    });
  } else {
    emulator.kill('SIGINT');
  }
}
