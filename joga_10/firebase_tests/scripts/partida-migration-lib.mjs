import { createHash } from 'node:crypto';

import { FieldValue } from 'firebase-admin/firestore';

export const TARGET_SCHEMA_VERSION = 2;

const managedFields = [
  'capacidade',
  'membrosCount',
  'membrosTime1Count',
  'membrosTime2Count',
  'schemaVersion',
];

function documentKey(id) {
  return createHash('sha256').update(id).digest('hex').slice(0, 12);
}

export function capacityFor(modalidade, formato) {
  if (modalidade === 'VOLEI') return formato === '2x2' ? 4 : 12;
  if (formato === '11x11') return 22;
  if (formato === '7x7') return 14;
  return 10;
}

function managedState(data) {
  const present = {};
  const values = {};
  for (const field of managedFields) {
    present[field] = Object.hasOwn(data, field);
    if (present[field]) values[field] = data[field];
  }
  return { present, values };
}

function statesEqual(left, right) {
  return managedFields.every((field) => (
    left.present[field] === right.present[field]
      && (!left.present[field] || left.values[field] === right.values[field])
  ));
}

function desiredState(analysis) {
  return {
    capacidade: analysis.capacity,
    membrosCount: analysis.total,
    membrosTime1Count: analysis.time1,
    membrosTime2Count: analysis.time2,
    schemaVersion: TARGET_SCHEMA_VERSION,
  };
}

function stateFromDesired(desired) {
  return {
    present: Object.fromEntries(managedFields.map((field) => [field, true])),
    values: { ...desired },
  };
}

export function analyzeMatch(matchSnapshot, memberSnapshots) {
  const data = matchSnapshot.data() ?? {};
  let time1 = 0;
  let time2 = 0;
  let invalidTeamCount = 0;
  let memberIdMismatchCount = 0;
  const userIds = new Set();
  let duplicateUserCount = 0;

  for (const member of memberSnapshots.docs) {
    const memberData = member.data() ?? {};
    if (memberData.equipe === 'TIME_1') time1 += 1;
    else if (memberData.equipe === 'TIME_2') time2 += 1;
    else invalidTeamCount += 1;

    if (typeof memberData.usuarioId === 'string' && memberData.usuarioId) {
      if (userIds.has(memberData.usuarioId)) duplicateUserCount += 1;
      userIds.add(memberData.usuarioId);
      if (member.id !== memberData.usuarioId) memberIdMismatchCount += 1;
    }
  }

  const participants = Array.isArray(data.participantesUids)
    ? data.participantesUids.filter((item) => typeof item === 'string')
    : [];
  const duplicateParticipantCount = participants.length - new Set(participants).size;
  const memberMissingFromParentCount = [...userIds]
    .filter((uid) => !participants.includes(uid)).length;
  const total = memberSnapshots.size;
  const capacity = capacityFor(data.modalidade, data.formato);

  const fatalIssues = [];
  const warningIssues = [];
  if (invalidTeamCount > 0) fatalIssues.push('INVALID_TEAM');
  if (duplicateUserCount > 0) fatalIssues.push('DUPLICATE_USER_MEMBERSHIP');
  if (total > capacity) fatalIssues.push('CAPACITY_EXCEEDED');
  if (typeof data.schemaVersion === 'number'
      && data.schemaVersion > TARGET_SCHEMA_VERSION) {
    fatalIssues.push('NEWER_SCHEMA_PRESENT');
  }
  if (duplicateParticipantCount > 0) warningIssues.push('DUPLICATE_PARENT_PARTICIPANT');
  if (memberMissingFromParentCount > 0) warningIssues.push('MEMBER_MISSING_FROM_PARENT');
  if (memberIdMismatchCount > 0) warningIssues.push('LEGACY_MEMBER_DOCUMENT_ID');
  if (data.membrosCount !== undefined && data.membrosCount !== total) {
    warningIssues.push('STALE_MEMBER_COUNT');
  }

  return {
    documentKey: documentKey(matchSnapshot.id),
    time1,
    time2,
    invalidTeamCount,
    total,
    capacity,
    fatalIssues,
    warningIssues,
    desired: {
      capacidade: capacity,
      membrosCount: total,
      membrosTime1Count: time1,
      membrosTime2Count: time2,
      schemaVersion: TARGET_SCHEMA_VERSION,
    },
  };
}

async function inspectReference(reference) {
  const [matchSnapshot, memberSnapshots] = await Promise.all([
    reference.get(),
    reference.collection('membros').get(),
  ]);
  return {
    snapshot: matchSnapshot,
    analysis: analyzeMatch(matchSnapshot, memberSnapshots),
  };
}

async function applyReference(db, reference) {
  return db.runTransaction(async (transaction) => {
    const matchSnapshot = await transaction.get(reference);
    const memberSnapshots = await transaction.get(reference.collection('membros'));
    const analysis = analyzeMatch(matchSnapshot, memberSnapshots);
    if (analysis.fatalIssues.length > 0) return { status: 'skipped', analysis };

    const before = managedState(matchSnapshot.data() ?? {});
    const desired = desiredState(analysis);
    const after = stateFromDesired(desired);
    if (statesEqual(before, after)) return { status: 'unchanged', analysis };
    transaction.update(reference, desired);
    return {
      status: 'updated',
      analysis,
      rollbackItem: {
        id: reference.id,
        before,
        after,
      },
    };
  });
}

export async function migratePartidas({ db, projectId, apply = false }) {
  const matches = await db.collection('partidas').get();
  const report = {
    projectId,
    targetSchemaVersion: TARGET_SCHEMA_VERSION,
    mode: apply ? 'apply' : 'dry-run',
    scanned: matches.size,
    eligible: 0,
    updated: 0,
    unchanged: 0,
    skipped: 0,
    documents: [],
  };
  const rollbackPlan = {
    version: 1,
    projectId,
    targetSchemaVersion: TARGET_SCHEMA_VERSION,
    items: [],
  };

  for (const match of matches.docs) {
    const reference = match.ref;
    const result = apply
      ? await applyReference(db, reference)
      : await inspectReference(reference).then(({ snapshot, analysis }) => {
          const current = managedState(snapshot.data() ?? {});
          const target = stateFromDesired(desiredState(analysis));
          if (analysis.fatalIssues.length > 0) return { status: 'skipped', analysis };
          return {
            status: statesEqual(current, target) ? 'unchanged' : 'would-update',
            analysis,
            ...(statesEqual(current, target) ? {} : {
              rollbackItem: {
                id: reference.id,
                before: current,
                after: target,
              },
            }),
          };
        });

    if (result.analysis.fatalIssues.length === 0) report.eligible += 1;
    if (result.status === 'updated') report.updated += 1;
    else if (result.status === 'unchanged') report.unchanged += 1;
    else if (result.status === 'skipped') report.skipped += 1;
    if (result.rollbackItem) rollbackPlan.items.push(result.rollbackItem);
    report.documents.push({
      documentKey: result.analysis.documentKey,
      status: result.status,
      counts: {
        time1: result.analysis.time1,
        time2: result.analysis.time2,
        total: result.analysis.total,
        capacity: result.analysis.capacity,
      },
      fatalIssues: result.analysis.fatalIssues,
      warningIssues: result.analysis.warningIssues,
    });
  }

  if (apply) {
    for (const item of rollbackPlan.items) {
      const persisted = await db.collection('partidas').doc(item.id).get();
      if (!statesEqual(managedState(persisted.data() ?? {}), item.after)) {
        throw new Error(`Migration re-read failed for document ${documentKey(item.id)}`);
      }
    }
  }
  return { report, rollbackPlan };
}

export async function rollbackPartidas({ db, plan }) {
  const result = { restored: 0, unchanged: 0, conflicts: 0 };
  for (const item of plan.items ?? []) {
    const reference = db.collection('partidas').doc(item.id);
    const status = await db.runTransaction(async (transaction) => {
      const snapshot = await transaction.get(reference);
      const current = managedState(snapshot.data() ?? {});
      if (statesEqual(current, item.before)) return 'unchanged';
      if (!statesEqual(current, item.after)) return 'conflict';
      const update = {};
      for (const field of managedFields) {
        update[field] = item.before.present[field]
          ? item.before.values[field]
          : FieldValue.delete();
      }
      transaction.update(reference, update);
      return 'restored';
    });
    if (status === 'restored') result.restored += 1;
    else if (status === 'unchanged') result.unchanged += 1;
    else result.conflicts += 1;
  }
  return result;
}
