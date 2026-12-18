# 33 — S8.4 Modo Construir (encaixe por face)

## Contexto / pré-condição
- Estado inicial (literal): `## main...origin/main [ahead 2]` com WIP.
- HEAD inicial: `e8e8c5d feat(build): modo construir com snap por face` (à frente de `6b3b059`).
- Patch de segurança salvo: `/tmp/s8-4-wip.patch` (858 linhas). `git status --short` inicial registrado.
- Opção 2 confirmada pelo usuário: continuar do estado existente, sem reset/stash drop/force push. Pré-condição original (HEAD=6b3b059, tree limpo) substituída conforme instrução.

## O que já existia (commits locais) vs completado

### Já existia (4d50d37 / e8e8c5d)
- `lib/geometry/block_snap.dart`: `BlockFace`, normais local/mundo, `BlockBounds` (caixa envolvente; `plane` espessura mínima 0,05 m), `snapNewBlock` (grade 0,5 m, lateral/topo/base, base<0 => null), `overlapsAny` (SAT 2D XZ + intervalo Y, tolerância 1 mm), `faceHitTest`/`pickFaceAt` (proxy de caixa para formas curvas).
- `test/block_snap_test.dart`: 6 faces sem rotação, rotação 90°/45°, grade 0,5, topo/base, overlaps (inclui encostar/rotação 45°/ignoreId), hit-test frontal (norte/leste/topo) e recusa de face traseira.
- `lib/screens/structure_screen.dart` (e8e8c5d): `structure_build_toggle`, dica `[Toque numa face para construir]`, seleção + face highlight, `build_face_sheet` (andar/forma/mesmo tamanho), criação encaixada com mensagens `[Espaço ocupado]`/`[Abaixo do chão não pode]`.
- `lib/widgets/structure_3d_view.dart`: `buildMode`/`highlightedFacePartType`/`onFaceTap`/`StructureFaceHit`.
- `test/build_mode_test.dart`: toggle dica, modo desligado abre folha antiga, regra de overlap por lógica.

### Completado nesta sessão (WIP → commits)
- `lib/geometry/block_placement.dart` (novo, nome mantido): `planBlockPlacement` + `BuildActions.addSnappedBlock` (status `placed`/`overlap`/`belowGround`, sem UI). Nome difere do sugerido no prompt (`block_placement.dart`); mantido e documentado.
- `test/block_placement_test.dart` (novo): 4 testes de planejamento/encaixe (livre, overlap, abaixo do chão, topo).
- `lib/screens/structure_screen.dart`: `_UndoEntry` + pilha em memória (máx. 30, limpa em `dispose`) para criar/remover/duplicar/mover/editar; `structure_undo_button`/`structure_redo_button` no menu ⋮; duplicar (`structure_duplicate_button`) tenta leste/norte/oeste/sul/topo e avisa `[Sem espaço livre]`; mover por passos 0,5 m (`move_step_west/north/south/east/down/up`) recusa colisão/chão; desfazer de remover recria por insert com mesmo id (`_insertBlockPreservingId`), preservando `scene_id`/imagem/cor; undo também para `_addFloor`/`_addShape`/`_removeBlock` da lista; `_addShape` reimplementado com id capturado (para undo) mantendo semântica de posição.
- `test/build_mode_test.dart`: ampliado (7 testes): toque face→folha→adiciona caixa encaixada persistida; mover por passos + desfazer/refazer pela UI; duplicar encaixe/sem espaço (lógica); desfazer/refazer criar/mover/remover (estado do banco, mesmo id).
- Correções de analyze no WIP: construtor `BuildPlacement` não usado removido; guards `mounted` antes de `showIsekaiMessage` após awaits.
- Docs: `ARCHITECTURE.md`, `ROADMAP.md`, `docs/IDEIAS.md` atualizados (S8.4 concluído; próximos S9.1–S9.4; remoção automática de fundo descartada; Passo B schema v12).

## Decisões / aderência
- Grade 0,5 m; tolerância encosto 1 mm (`_kTouchEps=0.001`); base abaixo do chão => null/bloqueio.
- Formas curvas encaixam pela caixa envolvente (`faceHitTest` usa proxy box).
- Duplicar tenta faces na ordem: leste, norte, oeste, sul, topo; `[Sem espaço livre]` se todas falharem.
- Undo/redo: memória only, máx. 30, `dispose` limpa; cobre criar/remover/duplicar/mover/editar; remover→desfazer reinsere com mesmo id via `db.insert(toMap())` (id preservado quando possível).
- Câmera não pula no encaixe (sem `fitTo` automático no add snapped/duplicate/move).
- Fora do modo construir, toque abre folha antiga (comportamento S8.3 preservado).
- Chaves S8.3 mantidas (`structure_add_button`, `add_floor_button`, `add_shape_button`, `structure_view_toggle`, `structure_edit_block_button`, `structure_remove_block_button`, `structure_3d_view`, etc.).
- Sem schema novo, sem backup novo, sem dependências novas.

## Arquivos alterados (nesta sessão / WIP consolidado)
- `lib/geometry/block_placement.dart` (novo)
- `lib/screens/structure_screen.dart`
- `test/block_placement_test.dart` (novo)
- `test/build_mode_test.dart`
- `ARCHITECTURE.md`, `ROADMAP.md`, `docs/IDEIAS.md`, `docs/reports/ciclo-02/33-s8-4-modo-construir.md`

## Validação (literal)
- `flutter analyze --no-pub`: `No issues found!` (após correções do WIP; também após commits/docs).
- Testes (por partes):
  - `test/block_snap_test.dart test/block_placement_test.dart test/shape_meshes_test.dart test/outer_faces_test.dart test/face_orientation_test.dart test/face_texture_test.dart test/orbit_camera_test.dart`: **48 passed**.
  - `test/database_migration_test.dart test/database_test.dart test/database_structures_test.dart test/database_v7_test.dart test/database_v8_migration_test.dart test/database_v9_migration_test.dart test/database_v10_migration_test.dart test/backup_service_test.dart test/import_service_test.dart`: **65 passed**.
  - `test/build_mode_test.dart`: **7 passed**.
  - `test/face_orientation_test.dart test/face_texture_test.dart test/ground_plane_test.dart test/perspective_guides_test.dart`: **38 passed**.
  - `test/portal_environment_test.dart test/room_screen_test.dart`: **22 passed**.
  - `test/viewer_ground_test.dart test/walk_mode_test.dart`: **6 passed**.
  - `test/widget_test.dart`: **36 passed** (rodada isolada completa).

## Falhas / classificação
- Nenhuma falha de teste ou analyze.
- Incidente de ambiente (não-regressão de código): `flutter test test/widget_test.dart` travou/ficou sem saída até timeout do harness em 2 tentativas iniciais; processos `flutter_tester`/`dart` ficaram presos e `pkill -9` também travou no shell; uma nova invocação em shell limpo completou (36 passed). Classificação: (infra/ambiente Termux/sandbox), não (b) regressão de produto.

## Não verificado
- Toque real em aparelho físico (hit-test de face/gestos) — apenas projeção por coordenadas de câmera em widget test.
- Desempenho em dispositivos baixos.
- Casos de formas muito grandes/fora da grade além dos cobertos.
- `widget_test.dart` não foi reexecutado uma segunda vez após a edição final de docs (docs-only); foi verde na execução completa anterior a esta edição.
