import { readFile, writeFile } from 'node:fs/promises';
import { isAbsolute, relative, resolve } from 'node:path';
import process from 'node:process';
import { fileURLToPath } from 'node:url';

import { applicationDefault, deleteApp, initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';

import { migratePartidas, rollbackPartidas } from './partida-migration-lib.mjs';

function argsFrom(argv) {
  const options = {
    projectId: 'demo-joga10',
    apply: false,
    allowStaging: false,
    planOut: null,
    rollback: null,
  };
  for (let index = 0; index < argv.length; index += 1) {
    const item = argv[index];
    const [flag, inline] = item.split('=', 2);
    const value = inline ?? argv[index + 1];
    if (flag === '--apply') options.apply = true;
    else if (flag === '--allow-staging') options.allowStaging = true;
    else if (flag === '--project') {
      options.projectId = value;
      if (inline === undefined) index += 1;
    } else if (flag === '--plan-out') {
      options.planOut = value;
      if (inline === undefined) index += 1;
    } else if (flag === '--rollback') {
      options.rollback = value;
      if (inline === undefined) index += 1;
    } else if (flag !== '--dry-run') {
      throw new Error(`Unknown argument: ${item}`);
    }
  }
  return options;
}

function safeTarget(options) {
  const emulator = process.env.FIRESTORE_EMULATOR_HOST;
  const demo = options.projectId.startsWith('demo-');
  const staging = /(?:staging|homolog|sandbox|development|dev)$/i.test(options.projectId);
  if (!demo && !staging) throw new Error('Production-like project IDs are forbidden.');
  if (demo && !emulator) throw new Error('demo-* requires FIRESTORE_EMULATOR_HOST.');
  if (staging && (!options.allowStaging
      || process.env.JOGA10_ALLOW_STAGING_MIGRATION !== 'YES')) {
    throw new Error('Staging requires --allow-staging and JOGA10_ALLOW_STAGING_MIGRATION=YES.');
  }
  if ((options.apply || options.rollback) && !options.planOut && !options.rollback) {
    throw new Error('--apply requires --plan-out outside the repository.');
  }
  if (options.apply) {
    const harnessDir = fileURLToPath(new URL('..', import.meta.url));
    const planPath = resolve(options.planOut);
    const relativePlan = relative(harnessDir, planPath);
    if (!isAbsolute(relativePlan)
        && relativePlan !== '..'
        && !relativePlan.startsWith(`..${process.platform === 'win32' ? '\\' : '/'}`)) {
      throw new Error('--plan-out must be outside firebase_tests.');
    }
  }
  return { emulator: Boolean(emulator), staging };
}

const options = argsFrom(process.argv.slice(2));
const target = safeTarget(options);
const app = initializeApp({
  projectId: options.projectId,
  ...(target.staging ? { credential: applicationDefault() } : {}),
});

try {
  const db = getFirestore(app);
  if (options.rollback) {
    const plan = JSON.parse(await readFile(options.rollback, 'utf8'));
    if (plan.projectId !== options.projectId) throw new Error('Rollback project mismatch.');
    const result = await rollbackPartidas({ db, plan });
    console.log(JSON.stringify({ mode: 'rollback', projectId: options.projectId, ...result }, null, 2));
  } else {
    if (options.apply) {
      // Journal the rollback state before the first write. `wx` also prevents
      // accidentally overwriting an earlier recovery plan.
      const preview = await migratePartidas({ db, projectId: options.projectId });
      await writeFile(options.planOut, `${JSON.stringify(preview.rollbackPlan, null, 2)}\n`, {
        encoding: 'utf8',
        flag: 'wx',
      });
      const { report, rollbackPlan } = await migratePartidas({
        db,
        projectId: options.projectId,
        apply: true,
      });
      await writeFile(options.planOut, `${JSON.stringify(rollbackPlan, null, 2)}\n`, 'utf8');
      console.log(JSON.stringify(report, null, 2));
    } else {
      const { report } = await migratePartidas({
        db,
        projectId: options.projectId,
      });
      console.log(JSON.stringify(report, null, 2));
    }
  }
} finally {
  await deleteApp(app);
}
