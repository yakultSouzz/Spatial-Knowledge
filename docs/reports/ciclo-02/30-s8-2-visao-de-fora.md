# 30 — S8.2: ver a Estrutura por fora (câmera orbital)

- **Data/Hora (UTC):** 2026-12-14
- **Branch/HEAD de partida:** main @ `3d04d10d4a432ba40c1e8933585dcd9c677417c7` (working tree limpo)
- **Escopo:** acrescentar uma vista externa à `StructureScreen`: caixas vestidas com as imagens dos ambientes, câmera orbital com pan/zoom, hit-test, folha de ações do bloco e documentação. Sem schema, backup, dependências, workflows ou build novos; `RoomScreen` não foi refatorado.

## Entregue

### Commit 1 — geometria pura
- `lib/geometry/orbit_camera.dart` novo: `Vec3`, `OrbitBounds`, `OrbitCamera` com `yaw`/`pitch`/`distance`/`target`, `project`, `fitTo`, `isFaceFrontFacing`, `viewPoint` e `viewDirection`.
  - `yaw = 0°` olha de `-Z`; `yaw = 90°` olha de `+X`; `pitch` limitado a `-10..80`; distância limitada pela caixa envoltória; y da tela aponta para baixo.
- `lib/geometry/outer_faces.dart` novo: `OuterFace`, `rotateY`, `boxOuterFaces`, `boundsForBlocks`, `sortFacesByDepth` e `faceContainsScreenPoint`.
  - Quatro paredes e teto prontos para pintura; piso gerado para cortes futuros, mas não desenhado na vista externa.
  - `OuterFace.corners` sempre `[TL, TR, BR, BL]` vistos de fora; UV externo espelha na horizontal em relação ao molde interno.
  - Direita/esquerda usam origens e `du` opostos; teto usa `dv = -z`.
- `test/orbit_camera_test.dart` (5 testes) e `test/outer_faces_test.dart` (4 testes): **9** testes puros novos.

### Commit 2 — vista externa
- `lib/database/database_helper.dart`: `getAllSceneParts()` carrega todas as peças de uma vez; `StructureScreen` usa `Future.wait` com estrutura, blocos, cenas e peças.
- `lib/widgets/structure_3d_view.dart` novo:
  - `StructureViewMode { list, outside }`, cache de `ui.Image` por caminho e `CustomPainter`.
  - Fundo, grid, sombra de contato, faces ordenadas por profundidade e face de costas descartada; textura via `ImageShader` com `drawVertices`, subdivisão `6×6`, `FilterQuality.medium`, recorte do plano próximo e `cover` reaproveitados de `face_texture.dart`.
  - Aresta dourada no bloco selecionado, marca dourada de portal, órfão cinza tracejado e rótulos sem escala.
  - Pan/zoom e hit-test; leitura de arquivo ausente cai na cor do molde sem exceção.
- `lib/screens/structure_screen.dart`: botão `structure_view_toggle`, reset `structure_reset_camera`, câmera inicial `yaw 30°`/`pitch 20°` com `fitTo`, câmera preservada entre navegações.
- A vista Fora é o padrão só quando há bloco com ambiente existente na abertura; estruturas vazias/órfãs continuam abrindo na Lista, mantendo S8.1 intacto.

### Commit 3 — folha, testes e documentação
- Folha `structure_block_sheet` na vista Fora: bloco com ambiente oferece `structure_enter_button` e remoção; órfão mostra `[Ambiente não encontrado]` e só permite remover.
- `Entrar` abre `RoomScreen(sceneId:)`; após `pop`, a estrutura recarrega e a câmera continua no mesmo `yaw`/`pitch`/`distance`.
- `structure_empty_hint` mostra `[ Sem andares para mostrar ]` na vista Fora sem blocos.
- Pan e pinch foram unificados em `onScaleUpdate` para evitar o conflito de reconhecedores que impedia a construção da vista.
- `test/widget_test.dart` ganhou 5 testes: alternância Lista/Fora, giro+reenquadramento, folha+`Entrar`, órfão e dica de vazio.
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md` e este relatório atualizados.

## Decisões importantes

- Sem mudança de dados: `structures`, `structure_blocks` e `scene_parts` permanecem como em S8.1/S7.2.1.
- A inversão horizontal é uma decisão da vista externa. O `RoomScreen` e os testes de orientação internos não foram alterados.
- O teto mantém uma única correção vertical (`flipV` no painter) para preservar o topo voltado à frente.
- O piso existe no modelo geométrico, mas não é pintado: a prioridade era enxergar as paredes e o teto vestidos.
- A câmera pertence ao `StructureScreen`, não ao painter, para sobreviver à ida ao ambiente.
- Textura falhada não gera erro; a face usa a cor do molde correspondente.

## Testes

Executados em partes com `~/flutter/bin/flutter test --no-pub`:

- `test/widget_test.dart`: **27** testes (22 antigos + 5 novos).
- `test/database_test.dart`, `database_migration_test`, `database_v7_test`, `database_v8_migration_test`, `database_v9_migration_test`, `database_structures_test`, `backup_service_test`, `import_service_test`: **57** testes.
- `test/face_orientation_test.dart`, `face_texture_test`, `ground_plane_test`, `perspective_guides_test`, `portal_environment_test`, `room_screen_test`, `viewer_ground_test`, `walk_mode_test`, `orbit_camera_test`, `outer_faces_test`: **75** testes (66 antigos + 9 novos).
- Total: **159** testes passando.

`flutter analyze --no-pub`: **No issues found!**

## Incidentes de teste

- Primeira falha exata do S8.2, no Commit 1: `piece_wall_right u espelhado` — `Expected: a value less than <271.42857142857144> Actual: <528.5714285714286>`. Causa: UV da pare direita espelhada; corrigido invertendo as origens/`du` de direita e esquerda em `boxOuterFaces`.
- Erro de compilação no teste de widget: `No named parameter with the name 'at'`; `tester.tap(..., at: Offset)` trocado por `tester.tapAt(const Offset(400, 300));`.
- Falha exata ao rodar os novos testes de widget: `Expected: exactly one matching candidate Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'structure_3d_view'>]: []>` no teste `estrutura com blocos abre em Fora e alterna as visões`. Causa: `GestureDetector` com `onPanUpdate` e `onScaleUpdate` ao mesmo tempo disparou assertion de reconhecedores redundantes; substituído por um único `onScaleUpdate` que trata pan e zoom.
- Falha seguinte: `pumpAndSettle timed out` após `tester.pageBack()` no teste `tocar num bloco abre a folha e Entrar abre o ambiente`. Ajustado para `pump()`, `pump(400ms)` e `_settleDb`, o mesmo padrão dos testes S8.1.
- `flutter_tester` órfãos existiam no ambiente, mas não foi necessário `pkill`; nenhuma execução travou.

## Desempenho

- Não foi feito teste de tempo de pintura com limite numérico. Nos testes de widget, a cena com 3 andares e 5 faces por caixa desenhou e respondeu a gestos sem engasgo observável; limite de blocos ainda não medido.

## Commits

- `74b6c99` — `feat(geometry): câmera orbital e faces externas de caixas`
- `aa9c948` — `feat(structure): vista externa com câmera orbital`
- Commit 3 (este commit) — `feat(structure): folha da vista externa, testes e documentação S8.2`

## Arquivos alterados

- `lib/geometry/orbit_camera.dart` (novo, alterado no Commit 2)
- `lib/geometry/outer_faces.dart` (novo)
- `lib/widgets/structure_3d_view.dart` (novo, alterado no Commit 3)
- `lib/screens/structure_screen.dart`
- `lib/database/database_helper.dart`
- `test/orbit_camera_test.dart` (novo)
- `test/outer_faces_test.dart` (novo)
- `test/widget_test.dart`
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem cilindro, cone, esfera, plano, colunas como slots, memórias em peças e mundos/pastas.
- **S7.3** continua pendente: colunas e peças volumétricas como slots, com sombra e escala por profundidade.
- Próximo: **S8.3 — cilindro, cone, esfera e plano com vestir**; depois S8.4 e S8.5. O Passo B (mundos/pastas) segue como schema **v11**, e o Passo C como notas/links/busca/grafo/percurso.
