import { readFile } from 'node:fs/promises';
import { after, before, beforeEach, describe, test } from 'node:test';

import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';
import {
  deleteObject,
  getBytes,
  ref,
  uploadBytes,
} from 'firebase/storage';

const projectId = 'demo-joga10';
const A = 'organizador-a';
const B = 'participante-b';
const C = 'intruso-c';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: await readFile(new URL('../../firestore.rules', import.meta.url), 'utf8'),
    },
    storage: {
      host: '127.0.0.1',
      port: 9199,
      rules: await readFile(new URL('../../storage.rules', import.meta.url), 'utf8'),
    },
  });
});

beforeEach(async () => {
  await env.clearFirestore();
  if (typeof env.clearStorage === 'function') {
    await env.clearStorage();
  }
});

after(async () => {
  await env.cleanup();
});

function firestore(uid) {
  return env.authenticatedContext(uid).firestore();
}

function storage(uid) {
  return env.authenticatedContext(uid).storage();
}

function matchData({
  organizer = A,
  visibility = 'PUBLICA',
  participants = [A],
  memberCount = participants.length,
  capacity = 2,
} = {}) {
  return {
    organizadorId: organizer,
    organizadorNome: 'Organizador',
    estabelecimentoId: null,
    estabelecimentoNome: null,
    quadraId: null,
    quadraNome: null,
    duracao: '60 min',
    dataHora: new Date('2030-01-01T12:00:00Z'),
    status: 'AGENDADA',
    preco: 100,
    visibilidade: visibility,
    participantesUids: participants,
    modalidade: 'FUTEBOL',
    formato: '5x5',
    capacidade: capacity,
    membrosCount: memberCount,
    grupoRecorrencia: null,
    recorrencia: 'NENHUMA',
    recorrenciaAte: null,
    ambiente: 'EMULATOR',
    criadoEm: serverTimestamp(),
    atualizadoEm: serverTimestamp(),
  };
}

function memberData({ uid = null, organizer = A, name = 'Jogador' } = {}) {
  return {
    ...(uid === null ? {} : { usuarioId: uid }),
    organizadorId: organizer,
    nome: name,
    equipe: 'TIME_1',
    capitao: false,
    gols: 0,
    ambiente: 'EMULATOR',
    criadoEm: serverTimestamp(),
  };
}

async function seedMatch(id = 'partida-1', options = {}) {
  await env.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    const data = matchData(options);
    await setDoc(doc(db, 'partidas', id), data);
    for (const uid of data.participantesUids) {
      await setDoc(
        doc(db, 'partidas', id, 'membros', uid),
        memberData({ uid, organizer: data.organizadorId, name: `Jogador ${uid}` }),
      );
    }
  });
}

describe('perfil privado, role e biometria', () => {
  test('dono grava perfil mínimo e outro usuário não lê', async () => {
    const own = doc(firestore(A), 'usuarios', A);
    await assertSucceeds(setDoc(own, {
      firebaseUid: A,
      primeiroNome: 'A',
      role: 'USER',
      criadoEm: serverTimestamp(),
      atualizadoEm: serverTimestamp(),
    }));
    await assertSucceeds(getDoc(own));
    await assertFails(getDoc(doc(firestore(B), 'usuarios', A)));
  });

  test('cliente não cria ADMIN nem escreve biometria', async () => {
    await assertFails(setDoc(doc(firestore(A), 'usuarios', A), {
      firebaseUid: A,
      primeiroNome: 'A',
      role: 'ADMIN',
      criadoEm: serverTimestamp(),
    }));
    await assertFails(setDoc(doc(firestore(A), 'usuarios', A), {
      firebaseUid: A,
      primeiroNome: 'A',
      role: 'USER',
      faceMatchScore: 0.99,
      criadoEm: serverTimestamp(),
    }));
  });
});

describe('partidas e membership atômica', () => {
  test('organizador cria partida e membro inicial no mesmo batch', async () => {
    const db = firestore(A);
    const batch = writeBatch(db);
    batch.set(doc(db, 'partidas', 'nova'), matchData());
    batch.set(
      doc(db, 'partidas', 'nova', 'membros', A),
      memberData({ uid: A }),
    );
    await assertSucceeds(batch.commit());
    await assertSucceeds(getDoc(doc(db, 'partidas', 'nova')));
    await assertSucceeds(getDoc(doc(db, 'partidas', 'nova', 'membros', A)));
  });

  test('organizador convida B; C não pode forjar convite ou organizadorId', async () => {
    await seedMatch();
    const dbA = firestore(A);
    const invite = writeBatch(dbA);
    invite.update(doc(dbA, 'partidas', 'partida-1'), {
      participantesUids: [A, B],
      membrosCount: 2,
      atualizadoEm: serverTimestamp(),
    });
    invite.set(
      doc(dbA, 'partidas', 'partida-1', 'membros', B),
      memberData({ uid: B, organizer: A, name: 'Convidado B' }),
    );
    await assertSucceeds(invite.commit());

    await seedMatch('partida-2');
    const dbC = firestore(C);
    const forged = writeBatch(dbC);
    forged.update(doc(dbC, 'partidas', 'partida-2'), {
      participantesUids: [A, B],
      membrosCount: 2,
      atualizadoEm: serverTimestamp(),
    });
    forged.set(
      doc(dbC, 'partidas', 'partida-2', 'membros', B),
      memberData({ uid: B, organizer: C }),
    );
    await assertFails(forged.commit());
  });

  test('B entra e sai; repetição/última vaga não duplica', async () => {
    await seedMatch();
    const dbB = firestore(B);
    const join = writeBatch(dbB);
    join.update(doc(dbB, 'partidas', 'partida-1'), {
      participantesUids: [A, B],
      membrosCount: 2,
      atualizadoEm: serverTimestamp(),
    });
    join.set(
      doc(dbB, 'partidas', 'partida-1', 'membros', B),
      memberData({ uid: B }),
    );
    await assertSucceeds(join.commit());

    const duplicate = writeBatch(dbB);
    duplicate.update(doc(dbB, 'partidas', 'partida-1'), {
      participantesUids: [A, B],
      membrosCount: 3,
      atualizadoEm: serverTimestamp(),
    });
    duplicate.set(
      doc(dbB, 'partidas', 'partida-1', 'membros', B),
      memberData({ uid: B }),
    );
    await assertFails(duplicate.commit());

    const dbC = firestore(C);
    const lastSlotRaceLoser = writeBatch(dbC);
    lastSlotRaceLoser.update(doc(dbC, 'partidas', 'partida-1'), {
      participantesUids: [A, B, C],
      membrosCount: 3,
      atualizadoEm: serverTimestamp(),
    });
    lastSlotRaceLoser.set(
      doc(dbC, 'partidas', 'partida-1', 'membros', C),
      memberData({ uid: C }),
    );
    await assertFails(lastSlotRaceLoser.commit());

    const leave = writeBatch(dbB);
    leave.update(doc(dbB, 'partidas', 'partida-1'), {
      participantesUids: [A],
      membrosCount: 1,
      atualizadoEm: serverTimestamp(),
    });
    leave.delete(doc(dbB, 'partidas', 'partida-1', 'membros', B));
    await assertSucceeds(leave.commit());
  });

  test('partida privada não é enumerável por intruso', async () => {
    await seedMatch('privada', {
      visibility: 'PRIVADA',
      participants: [A, B],
      memberCount: 2,
    });
    await assertSucceeds(getDoc(doc(firestore(B), 'partidas', 'privada')));
    await assertFails(getDoc(doc(firestore(C), 'partidas', 'privada')));
    const publicQuery = query(
      collection(firestore(C), 'partidas'),
      where('visibilidade', '==', 'PUBLICA'),
    );
    const result = await assertSucceeds(getDocs(publicQuery));
    if (!result.empty) throw new Error('Private match leaked through public query');
  });

  test('V1 permanece atualizável e cliente não rebaixa schema V2', async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      const legacy = matchData();
      delete legacy.capacidade;
      delete legacy.membrosCount;
      await setDoc(doc(db, 'partidas', 'legacy-v1'), legacy);
      await setDoc(doc(db, 'partidas', 'schema-v2'), {
        ...matchData(),
        membrosTime1Count: 1,
        membrosTime2Count: 0,
        schemaVersion: 2,
      });
    });
    await assertSucceeds(updateDoc(doc(firestore(A), 'partidas', 'legacy-v1'), {
      status: 'EM_ANDAMENTO',
      atualizadoEm: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(firestore(A), 'partidas', 'schema-v2'), {
      status: 'EM_ANDAMENTO',
      atualizadoEm: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(firestore(A), 'partidas', 'schema-v2'), {
      schemaVersion: 1,
      atualizadoEm: serverTimestamp(),
    }));
  });
});

describe('amizade determinística e transições', () => {
  test('pairId único; só destinatário responde; ACEITO não regride', async () => {
    const id = `${A}_${B}`;
    const request = {
      solicitanteId: A,
      destinatarioId: B,
      usuarios: [A, B],
      status: 'PENDENTE',
      criadoEm: serverTimestamp(),
      atualizadoEm: serverTimestamp(),
    };
    await assertSucceeds(setDoc(doc(firestore(A), 'amizades', id), request));
    await assertFails(setDoc(doc(firestore(A), 'amizades', `${id}-duplicado`), request));
    await assertFails(getDoc(doc(firestore(C), 'amizades', id)));
    await assertFails(updateDoc(doc(firestore(A), 'amizades', id), {
      status: 'ACEITO',
      atualizadoEm: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(firestore(B), 'amizades', id), {
      status: 'ACEITO',
      atualizadoEm: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(firestore(B), 'amizades', id), {
      status: 'RECUSADO',
      atualizadoEm: serverTimestamp(),
    }));
  });

  test('RECUSADO pode virar novo PENDENTE, sem duplicar pair', async () => {
    const id = `${A}_${B}`;
    await assertSucceeds(setDoc(doc(firestore(A), 'amizades', id), {
      solicitanteId: A,
      destinatarioId: B,
      usuarios: [A, B],
      status: 'PENDENTE',
      criadoEm: serverTimestamp(),
      atualizadoEm: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(firestore(B), 'amizades', id), {
      status: 'RECUSADO',
      atualizadoEm: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(firestore(B), 'amizades', id), {
      solicitanteId: B,
      destinatarioId: A,
      status: 'PENDENTE',
      criadoEm: serverTimestamp(),
      atualizadoEm: serverTimestamp(),
    }));
  });
});

describe('audiência social', () => {
  beforeEach(async () => {
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'postagens', 'publico'), {
        autorId: A,
        visibilidade: 'PUBLICO',
        visivelPara: [A],
        curtidoPor: [],
        comentariosCount: 0,
      });
      await setDoc(doc(db, 'postagens', 'amigos'), {
        autorId: A,
        visibilidade: 'AMIGOS',
        visivelPara: [A, B],
        curtidoPor: [],
        comentariosCount: 0,
      });
    });
  });

  test('público é legível; AMIGOS só para audiência', async () => {
    await assertSucceeds(getDoc(doc(firestore(C), 'postagens', 'publico')));
    await assertSucceeds(getDoc(doc(firestore(B), 'postagens', 'amigos')));
    await assertFails(getDoc(doc(firestore(C), 'postagens', 'amigos')));
  });

  test('comentário respeita audiência do post', async () => {
    await assertSucceeds(setDoc(
      doc(firestore(B), 'postagens', 'amigos', 'comentarios', 'comentario-b'),
      {
        autorId: B,
        autorNome: 'B',
        texto: 'Dentro da audiência',
        criadoEm: serverTimestamp(),
      },
    ));
    await assertFails(setDoc(
      doc(firestore(C), 'postagens', 'amigos', 'comentarios', 'comentario-c'),
      {
        autorId: C,
        autorNome: 'C',
        texto: 'Fora da audiência',
        criadoEm: serverTimestamp(),
      },
    ));
  });
});

describe('goleiros, rateio e pagamento', () => {
  test('goleiro controla perfil/resposta e intruso não lê contratação', async () => {
    await assertSucceeds(setDoc(doc(firestore(B), 'goleiros', B), {
      usuarioId: B,
      nome: 'Goleiro B',
      cidade: 'Cidade',
      precoJogo: 50,
      nivel: 4,
      disponivel: true,
      observacao: null,
      ambiente: 'EMULATOR',
      atualizadoEm: serverTimestamp(),
    }));
    const hiring = {
      goleiroId: B,
      goleiroUid: B,
      solicitanteId: A,
      solicitanteNome: 'A',
      partidaId: null,
      partidaQuadra: null,
      partidaData: null,
      valor: 50,
      status: 'PENDENTE',
      ambiente: 'EMULATOR',
      criadoEm: serverTimestamp(),
      atualizadoEm: serverTimestamp(),
    };
    await assertSucceeds(setDoc(
      doc(firestore(A), 'contratacoesGoleiro', 'hire-1'),
      hiring,
    ));
    await assertFails(getDoc(doc(firestore(C), 'contratacoesGoleiro', 'hire-1')));
    await assertFails(updateDoc(doc(firestore(A), 'contratacoesGoleiro', 'hire-1'), {
      status: 'ACEITA',
      atualizadoEm: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(firestore(B), 'contratacoesGoleiro', 'hire-1'), {
      status: 'ACEITA',
      atualizadoEm: serverTimestamp(),
    }));
  });

  test('organizador cria rateio/cobrança; ninguém forja PAGO', async () => {
    await seedMatch('rateio-match', {
      participants: [A, B],
      memberCount: 2,
      capacity: 2,
    });
    await assertSucceeds(setDoc(doc(firestore(A), 'rateios', 'rateio-match'), {
      partidaId: 'rateio-match',
      organizadorId: A,
      visibilidade: 'PUBLICA',
      participantesUids: [A, B],
      valorQuadra: 100,
      taxaPercentual: 0,
      status: 'ABERTO',
      atualizadoEm: serverTimestamp(),
    }));
    await assertSucceeds(setDoc(
      doc(firestore(A), 'cobrancas', 'rateio-match_participante-b'),
      {
        rateioPartidaId: 'rateio-match',
        organizadorId: A,
        visibilidade: 'PUBLICA',
        participantesUids: [A, B],
        partidaMembroId: 1,
        partidaMembroDocId: B,
        idUserCompat: 2,
        idUserUid: B,
        nome: 'B',
        valorQuadra: 50,
        taxaServico: 0,
        valorTotal: 50,
        status: 'PENDENTE',
        atualizadoEm: serverTimestamp(),
      },
    ));
    await assertSucceeds(getDoc(
      doc(firestore(B), 'cobrancas', 'rateio-match_participante-b'),
    ));
    await assertFails(getDoc(
      doc(firestore(C), 'cobrancas', 'rateio-match_participante-b'),
    ));
    for (const uid of [A, B]) {
      await assertFails(updateDoc(
        doc(firestore(uid), 'cobrancas', 'rateio-match_participante-b'),
        { status: 'PAGO', atualizadoEm: serverTimestamp() },
      ));
    }
    await assertSucceeds(updateDoc(
      doc(firestore(A), 'cobrancas', 'rateio-match_participante-b'),
      { status: 'ISENTO', atualizadoEm: serverTimestamp() },
    ));
  });
});

describe('Storage owner, MIME, tamanho e delete', () => {
  test('owner cria/lê/remove; outro usuário é negado', async () => {
    const ownerRef = ref(storage(A), `perfis/${A}/foto.jpg`);
    await assertSucceeds(uploadBytes(
      ownerRef,
      new Uint8Array([1, 2, 3]),
      { contentType: 'image/jpeg' },
    ));
    await assertSucceeds(getBytes(ownerRef));
    await assertFails(getBytes(ref(storage(B), `documentos/${A}/doc.jpg`)));
    await assertFails(deleteObject(ref(storage(B), `perfis/${A}/foto.jpg`)));
    await assertSucceeds(deleteObject(ownerRef));
  });

  test('MIME inválido e arquivo acima de 8 MiB são negados', async () => {
    await assertFails(uploadBytes(
      ref(storage(A), `postagens/${A}/arquivo.txt`),
      new Uint8Array([1]),
      { contentType: 'text/plain' },
    ));
    await assertFails(uploadBytes(
      ref(storage(A), `postagens/${A}/grande.jpg`),
      new Uint8Array(8 * 1024 * 1024 + 1),
      { contentType: 'image/jpeg' },
    ));
  });

  test('documento de identidade só é legível pelo dono', async () => {
    const ownerRef = ref(storage(A), `documentos/${A}/doc.png`);
    await assertSucceeds(uploadBytes(
      ownerRef,
      new Uint8Array([1, 2]),
      { contentType: 'image/png' },
    ));
    await assertSucceeds(getBytes(ownerRef));
    await assertFails(getBytes(ref(storage(B), `documentos/${A}/doc.png`)));
  });
});
