# 34 — S8.5 Interface de construção

## Contexto / pré-condição
- Estado inicial do ciclo: `## main...origin/main [ahead 2]`, HEAD `0987291 feat(structure): organizar formulários em seções`, tree limpo.
- Origem local anterior: `1c3d588 docs(s8.4): arquitetura, roadmap e relatorio`.
- Commits já entregues neste ciclo: `bccbc13 feat(structure): reorganizar interface com modo e gaveta` e `0987291 feat(structure): organizar formulários em seções`.

## O que foi completado
- `StructureScreen`: AppBar reduzida ao título; pílula `structure_mode_switch` com `structure_build_toggle`/`structure_explore_toggle`; barra `structure_command_bar` com `structure_add_button`, `structure_reset_camera` e `structure_view_toggle` (menu ⋮ com ver lista/fora, desfazer e refazer).
- Gaveta inferior `build_mode_drawer` com altura fixa 252 dp, dica `build_mode_hint`, botão ciano `drawer_add_button`, cartão deslizante `drawer_edit_selected_button`/`drawer_remove_selected_button` e `move_pad` com `move_step_*` e `structure_duplicate_selected_button`.
- Formulário `structure_block_edit_sheet` em seções (`Identidade`, `Posição (m)`, `Tamanho (m) e giro`, `Aparência`), com `shape_save_button` ciano de altura ≥ 44 dp e todas as chaves antigas preservadas.
- Tokens `IsekaiColors.cyan`/`IsekaiColors.cyanDim` aplicados ao modo Construir, ações, grade, contorno de seleção e highlight de face. Dourado permanece em título, Explorar, rótulos e avisos `[ ... ]`.
- `Structure3DView`: somente pintura alterada — `planGrid` → `cyanDim`, contorno de seleção e highlight → ciano; `shouldRepaint` agora observa `highlightedBlockId`/`highlightedFacePartType`. Geometria, hit-test, câmera e gestos intactos.
- `UniverseMapScreen`: estruturas listadas como nós somente leitura (`map_structure_node_<id>`) em anel externo, envolvidas por `IgnorePointer`; `map_fit_button` passa a considerar esses nós quando existem. Nenhuma ação de abrir/excluir/navegar foi adicionada.
- Testes novos: alternador com chaves antigas, contraste ≥ 4,5, gaveta em 360×640 sem overflow e mapa com nó de estrutura somente leitura.

## Decisões / aderência
- Zero mudança de comportamento de domínio: banco, backup, geometria, câmera, encaixe, desfazer e dependências intactos.
- Chaves antigas migraram junto com seus widgets; nenhuma chave pública foi renomeada ou removida.
- A gaveta ficou com altura fixa porque a altura dinâmica reduzia o viewport ao selecionar um bloco e deslocava o hit-test da face.
- Mapa implementado estritamente como listagem read-only. Se exigir navegação ou lógica nova, o item ficaria de fora e seria reportado.
- Alvos de toque ≥ 44 dp; contraste verificado para texto escuro sobre ciano e dourado.
- Sem schema novo, sem backup novo e sem dependências novas.

## Arquivos alterados
- `lib/screens/structure_screen.dart`
- `lib/theme/isekai_theme.dart`
- `lib/widgets/structure_3d_view.dart`
- `lib/screens/universe_map_screen.dart`
- `test/widget_test.dart`
- `test/build_mode_test.dart`
- `ARCHITECTURE.md`, `ROADMAP.md`, `docs/IDEIAS.md`, `docs/reports/ciclo-02/34-s8-5-interface-construcao.md`

## Validação (literal)
- `flutter analyze --no-pub`: `No issues found! (ran in 66.8s)`.
- Testes por partes:
  - `test/block_snap_test.dart test/block_placement_test.dart test/shape_meshes_test.dart test/outer_faces_test.dart test/face_orientation_test.dart test/face_texture_test.dart test/orbit_camera_test.dart`: **48 passed**.
  - `test/database_migration_test.dart test/database_test.dart test/database_structures_test.dart test/database_v7_test.dart test/database_v8_migration_test.dart test/database_v9_migration_test.dart test/database_v10_migration_test.dart test/backup_service_test.dart test/import_service_test.dart`: **65 passed**.
  - `test/build_mode_test.dart`: **7 passed**.
  - `test/face_orientation_test.dart test/face_texture_test.dart test/ground_plane_test.dart test/perspective_guides_test.dart`: **38 passed**.
  - `test/portal_environment_test.dart test/room_screen_test.dart`: **22 passed**.
  - `test/viewer_ground_test.dart test/walk_mode_test.dart`: **6 passed**.
  - `test/widget_test.dart`: **40 passed** (rodada isolada completa).
- `git diff --check`: sem erros.

## Falhas / classificação
- Primeira falha do ciclo: `Expected: exactly one matching candidate Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'build_face_sheet'>]: []>`; acompanhada de `A RenderFlex overflowed by 2.0 pixels on the bottom.`. Causa: gaveta com altura dinâmica mudava o viewport ao selecionar bloco. Classificação: **(a) desatualizado** (fluxo de toque mudou por decisão de layout); corrigido com gaveta fixa de 252 dp.
- Outros ajustes de testes antigos, todos **(a) desatualizado**: dois `tester.tapAt(const Offset(400, 300))` substituídos por `_tapStructurePoint(tester, const Vec3(0, 1.5, 0))`; toque direto em `shape_save_button` substituído por `_tapVisible` porque o botão passou a ficar abaixo do viewport no formulário em seções.
- Na execução combinada `widget_test.dart + build_mode_test.dart`, apareceu `Expected: exactly one matching candidate Actual: _KeyWidgetFinder:<Found 0 widgets with key [<'hotspot_5'>]: []>` e, no shutdown, `Bad state: Cannot close sink while adding stream.`. Classificação: **infra/isolamento do sandbox**, não regressão; ambos os arquivos passaram isoladamente (40 e 7).
- Nenhuma falha de analyze.

## Não verificado
- Toque real em aparelho físico (hit-test de face, gaveta e gestos) — apenas testes de widget.
- Aparência real das cores e do anel de estruturas no mapa em dispositivo.
- Desempenho em dispositivos baixos.
- Visualização com mais estruturas do que as cobertas nos testes.

## Commits / push
- Commits locais do ciclo: `bccbc13`, `0987291` e o commit S8.5 (ver `git log --oneline -3` no fechamento).
- Push: executar somente após analyze/testes verdes, sem force push; HEAD final e `git status -sb` conferidos no fechamento.
