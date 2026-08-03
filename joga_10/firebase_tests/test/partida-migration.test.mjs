import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { after, before, beforeEach, describe, test } from 'node:test';
import { fileURLToPath } from 'node:url';

import { deleteApp, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

import {
  migratePartidas,
  rollbackPartidas,
} from '../scripts/partida-migration-lib.mjs';

const projectId = 'demo-joga10';
const cli = fileURLToPath(
  new URL('../scripts/migrate-v1-partidas.mjs', import.meta.url),
);
let app;
let db;

before(() => {
  process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
  app = initializeApp({ projectId }, 'partida-migration-test');
  db = getFirestore(app);
});

beforeEach(async () => {
  await db.recursiveDelete(db.collection('partidas'));
});

after(async () => {
  await deleteApp(app);
});

async function seedLegacyMatches() {
  const valid = db.collection('partidas').doc('legacy-valid');
  await valid.set({
    organizadorId: 'organizador-a',
    modalidade: 'FUTEBOL',
    formato: '5x5',
    participantesUids: ['organizador-a', 'participante-b'],
  });
  await valid.collection('membros').doc('old-random-a').set({
    usuarioId: 'organizador-a',
    equipe: 'TIME_1',
  });
  await valid.collection('membros').doc('old-random-b').set({
    usuarioId: 'participante-b',
    equipe: 'TIME_2',
  });

  const duplicate = db.collection('partidas').doc('legacy-duplicate');
  await duplicate.set({
    organizadorId: 'organizador-a',
    modalidade: 'FUTEBOL',
    formato: '5x5',
    participantesUids: ['participante-b'],
  });
  await duplicate.collection('membros').doc('old-1').set({
    usuarioId: 'participante-b',
    equipe: 'TIME_1',
  });
  await duplicate.collection('membros').doc('old-2').set({
    usuarioId: 'participante-b',
    equipe: 'TIME_2',
  });
}

describe('migração administrativa Partida V1 para V2', () => {
  test('dry-run não escreve; apply relê; repetição é idempotente; rollback restaura', async () => {
    await seedLegacyMatches();
    const validRef = db.collection('partidas').doc('legacy-valid');
    const before = (await validRef.get()).data();

    const dryRun = await migratePartidas({ db, projectId, apply: false });
    assert.equal(dryRun.report.mode, 'dry-run');
    assert.equal(dryRun.report.scanned, 2);
    assert.equal(dryRun.report.updated, 0);
    assert.equal(dryRun.report.skipped, 1);
    assert.deepEqual((await validRef.get()).data(), before);

    const applied = await migratePartidas({ db, projectId, apply: true });
    assert.equal(applied.report.updated, 1);
    assert.equal(applied.report.skipped, 1);
    assert.equal(applied.rollbackPlan.items.length, 1);
    assert.ok(!JSON.stringify(applied.rollbackPlan).includes('participante-b'));
    const migrated = (await validRef.get()).data();
    assert.equal(migrated.schemaVersion, 2);
    assert.equal(migrated.capacidade, 10);
    assert.equal(migrated.membrosCount, 2);
    assert.equal(migrated.membrosTime1Count, 1);
    assert.equal(migrated.membrosTime2Count, 1);

    const repeated = await migratePartidas({ db, projectId, apply: true });
    assert.equal(repeated.report.updated, 0);
    assert.equal(repeated.report.unchanged, 1);
    assert.equal(repeated.report.skipped, 1);
    assert.equal(repeated.rollbackPlan.items.length, 0);

    const rolledBack = await rollbackPartidas({
      db,
      plan: applied.rollbackPlan,
    });
    assert.deepEqual(rolledBack, { restored: 1, unchanged: 0, conflicts: 0 });
    assert.deepEqual((await validRef.get()).data(), before);
    const repeatedRollback = await rollbackPartidas({
      db,
      plan: applied.rollbackPlan,
    });
    assert.deepEqual(
      repeatedRollback,
      { restored: 0, unchanged: 1, conflicts: 0 },
    );
  });

  test('CLI recusa projeto com aparência de produção antes de abrir conexão', () => {
    const result = spawnSync(
      process.execPath,
      [cli, '--project', 'joga10-production', '--dry-run'],
      { encoding: 'utf8', env: { ...process.env, FIRESTORE_EMULATOR_HOST: '' } },
    );
    assert.notEqual(result.status, 0);
    assert.match(result.stderr, /Production-like project IDs are forbidden/);
  });
});
