# Projeto e módulos

## Objetivo do produto

O Joga10 conecta jogadores e organiza a jornada esportiva: encontrar pessoas e
locais, criar partidas, formar equipes, registrar resultados, compartilhar
atividades e dividir custos. O produto ativo é o aplicativo Flutter integrado
ao Firebase.

## Atores

| Ator | Responsabilidades principais |
| --- | --- |
| Visitante | iniciar autenticação; não acessa dados privados |
| Jogador autenticado | manter perfil, amizades, partidas, feed e rateios permitidos |
| Organizador | criar e administrar a própria partida e seu rateio |
| Participante/capitão | entrar/sair e atuar apenas no escopo permitido da equipe |
| Goleiro | publicar perfil esportivo e responder contratações próprias |
| Administrador confiável | operações sensíveis fora do cliente; não é uma role autoatribuída pelo APK |
| Admin demo | dados locais de desenvolvimento, somente em modo `demo` debug |

## Módulos funcionais

| Módulo | Telas/entrada | Dados e integrações | Estado |
| --- | --- | --- | --- |
| Bootstrap e sessão | `main`, `BootstrapGate`, `AuthGate`, login | Firebase Core/Auth/App Check, cache local | PARCIAL; correção de autoridade contínua em gate |
| Perfil e identidade | perfil, dados cadastrais, foto, verificação | `usuarios`, `usuariosPublicos`, plugins de câmera/ML | Perfil ativo; mídia remota bloqueada |
| Partidas | listar, criar, detalhe, escalação, finalizar | `partidas/{id}/membros`, contatos, deep links | Migração V1→V2 em validação |
| Locais | locais, detalhe, mapa, parceiro | estabelecimentos, quadras, Places/Maps/ViaCEP/GPS | Ativo, com adaptadores legados ainda presentes |
| Social | amigos, feed, criar post, detalhe/comentários | `amizades`, `postagens/{id}/comentarios` | Rules e queries em endurecimento |
| Goleiros | lista, perfil, contratações | `goleiros`, `contratacoesGoleiro` | Parcial |
| Competições | campeonatos, clubes, ligas, confrontos | `clubes`, `ligas`, `confrontos` e relacionamentos | Legado adaptado ao Firestore |
| Monetização | rateio, cobranças, cartões, assinatura | `rateios`, `cobrancas`, `cartoes` | Cliente não confirma `PAGO`; backend confiável pendente |
| Mídia | avatar, posts, documentos/comprovantes | Firebase Storage | Regras testadas localmente; produto desabilitado sem bucket |

## Inventário técnico

```text
lib/
  app/                    bootstrap e estado de aplicação
  application/            casos de uso e autenticação
  config/                 seleção explícita de backend
  core/                   composição e inicialização Firebase
  domain/                 contratos e regras sem infraestrutura
  pages/                  telas Flutter
  repositories/           adaptadores de dados, ainda híbridos em partes
  services/               Firebase, plugins e legado isolado
  model/                   modelos transitórios, muitos ainda com IDs inteiros
  theme/, widgets/, util/  apresentação e utilitários
```

Existem 36 arquivos de página, 19 modelos, 11 repositórios e 18 serviços no
inventário de 2026-08-03. O número é informativo; o código é a fonte atual.

## Legado

- `joga10-backend`: Spring Boot histórico.
- `db/` e código PostgreSQL: implementação anterior e modo demo explícito.
- imagens AWS e documentação antiga: evidência histórica, não alvo.
- `FirestoreCompatIds`: ponte temporária entre IDs `int` antigos e documentos
  Firebase; não deve crescer em novas funcionalidades.

