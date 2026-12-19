# Relatório — S9.1 Biblioteca de recortes e objetos soltos na sala

## Identificação

- **Data:** 2026-12-19
- **Ciclo:** 02
- **Branch:** `main`
- **Base:** `eb23c28 S8.5.1: gaveta recolhivel, camera reenquadra, dica unica, roteiro`
- **Commits:**
  - `ecd9618 S9.1: schema v12 e backup v8 (cutouts, room_objects)`
  - `808577e S9.1: geometria dos recortes na sala (snap, limites, ordem, hit-test)`
  - `0521f8b S9.1: biblioteca de recortes e objetos na planta da sala`
  - `S9.1: recortes visíveis ao andar na sala + docs` (hash no `git log`)
- **Escopo:** biblioteca de recortes PNG da galeria e objetos soltos no interior da sala, com planta editável, snap opcional de 0,25 m, visualização texturizada no modo Andar e persistência/backup. Sem alterar recortes do exterior (`structure_3d_view.dart`/`StructureScreen`) nem iniciar S9.2.

## Decisão de modelagem

- Tabelas novas `cutouts` e `room_objects` no schema **v12**, sem FK; `deleteScene` remove os objetos do ambiente em código. Não reaproveitar `scene_parts` porque recorte de biblioteca e instância na sala têm ciclo de vida próprio.
- `draw_order.dart` não foi reutilizado diretamente (depende de `StructureBlock`/`OrbitCamera`/`OuterFace`); `lib/geometry/room_objects.dart` replica profundidade média + desempate estável por `layer`/id.
- Recortes entram só como imagem pronta (PNG/imagem da galeria); **sem remoção automática de fundo** e sem warping.

## Commit 1 — Schema v12 e backup v8

- Modelos `lib/models/cutout.dart` e `lib/models/room_object.dart`.
- `DatabaseHelper`: migração para v12, CRUD de recortes e objetos, `deleteScene` apagando `room_objects`, `replaceAllData` incluindo as listas e exportação JSON v8 com `cutouts`/`roomObjects`.
- `BackupService`: imagens de recortes e objetos entram no `.zip`, são restauradas/reescritas.
- `ImportService`: preview com contagens, validação, importação v1–v8 (listas ausentes viram vazias) e rejeição de v9+ com `Versão de backup incompatível`.
- Testes: `test/database_s9_test.dart`, `test/database_v11_migration_test.dart` e regressões de backup/importação.

## Commit 2 — Geometria pura

- `lib/geometry/room_objects.dart`: `roomSnapStep = 0,25 m`, `snapToGrid`, `clampRoomPosition`, `snapRoomPosition`, `roomObjectQuad`/`From`, `orderRoomObjects` (mais distante primeiro; empate por `layer` e id), `hitTestRoomObjects` (polígono projetado, recorte no plano próximo, `RoomViewCamera`).
- `test/room_objects_test.dart`: 6 testes cobrindo snap on/off, limites com rotação, quad, ordem, hit-test e aspecto.

## Commit 3 — Biblioteca, planta e edição

- `lib/screens/room_cutout_drawer.dart`: gaveta `room_cutout_drawer`, alça `room_cutout_drawer_handle`, abas `room_cutout_tab_surface|architecture|prop|import`, botão `cutout_import_button`, itens `cutout_item_<id>` e vazio `[Importe um recorte para começar]`.
- Diálogo `cutout_import_dialog` (nome e categoria) copia a imagem para armazenamento do app e adiciona o recorte à biblioteca.
- `lib/screens/room_object_edit_sheet.dart`: nome, altura, rotação, X/Z, camada, salvar, duplicar e excluir.
- `room_screen.dart`: carrega biblioteca e instâncias; planta desenha/arrasta/seleciona objetos (objeto tem prioridade sobre coluna); snap ligado por padrão (`room_snap_toggle`), edição (`room_edit_object_button`), exclusão com desfazer (`room_undo_object_button`), colocar recorte a partir da biblioteca. Chaves antigas mantidas.
- `test/room_cutouts_test.dart`: importar/colocar/mover/persistir, editar/duplicar/excluir/desfazer, snap, 360×640 sem overflow e hit-test com gaveta aberta/recolhida.

## Commit 4 — Objetos no modo Andar e documentos

- `_RoomPainter` desenha cada objeto na ordem de `orderRoomObjects`, com sombra elíptica no chão e textura PNG via `drawVertices`/`ImageShader` (UV em pixels, subdivisão 2×2, `FilterQuality.medium`, recorte no plano próximo). Sem imagem cai num preenchimento ciano.
- Toque no modo Andar usa `hitTestRoomObjects` antes do hit-test de peças/colunas e abre `room_object_sheet` com nome, altura, camada e aviso de que memória/âncoras chegam no S9.2. chave `room_object_3d_<id>` marca a presença na cena para teste.
- Teste novo no `room_cutouts_test.dart`: recorte aparece ao andar e o toque no ponto projetado abre/fecha a folha.
- Documentos atualizados: `ARCHITECTURE.md`, `PROJECT_STATUS.md`, `HANDOFF.md`, `ROADMAP.md`, `docs/IDEIAS.md` e este relatório.

## Testes executados e resultados

- `flutter analyze --no-pub`: `No issues found! (ran in 108.8s)` após os commits 1–3 + modo Andar.
- `test/room_cutouts_test.dart`: `00:57 +6: All tests passed!`.
- `test/room_screen_test.dart`: `01:07 +18: All tests passed!`.
- `test/room_objects_test.dart`: 6 testes verdes (commit 2).
- `test/database_s9_test.dart`, `test/database_v11_migration_test.dart`, `test/import_service_test.dart`, `test/backup_service_test.dart`: 48 testes verdes em conjunto (commit 1).
- `git diff --check`: limpo.

## O que não foi verificado

- Aparelho Android real: importação da galeria, toque/arrasto na planta, textura/transparência dos PNGs, sombra, ordem visual com muitos objetos e desempenho com ~20 objetos (não medido).
- Validação visual real da câmera em primeira pessoa: sem pitch, objetos baixos e muito próximos podem ficar fora do enquadramento vertical; foi necessário posicionar o objeto mais ao fundo no teste de toque.
- CI do GitHub Actions após o push deste ciclo.
- Suíte completa numa única execução (executada em partes; trava no Termux).

## Riscos e próximos passos

- Recortes não têm memória/âncoras nem vínculo com `memories`; a folha do objeto no modo Andar é informativa até o S9.2.
- Ordem de desenho dos objetos é integrada só entre objetos; colunas continuam desenhadas depois dos objetos, sem ordenação combinada objeto×coluna.
- Validar S9.1 no aparelho antes de declarar a Fase 9 fechada; próximo marco é S9.2 (modo Explorar com cartão de memória e âncoras Loci).
