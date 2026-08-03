import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';

const manifest = JSON.parse(
  await readFile(new URL('../rules-version.json', import.meta.url), 'utf8'),
);

for (const [file, expected] of Object.entries(manifest.sha256)) {
  const contents = await readFile(new URL(`../../${file}`, import.meta.url));
  const actual = createHash('sha256').update(contents).digest('hex');
  if (actual !== expected) {
    throw new Error(`Rules hash mismatch for ${file}`);
  }
}

console.log(`Rules version ${manifest.version} verified for demo-joga10.`);
