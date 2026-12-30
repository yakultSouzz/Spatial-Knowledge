# Relatório 57 — C3.5: Colagem em camadas e fusão em objeto único

**Data:** 2026-12-30
**Ciclo:** 03
**Marco:** C3.5
**Estado:** concluído (schema SQLite v20 e backup `.zip` v16; importação v1–v16)

## Fase 0 — Diagnóstico da retomada

- Base publicada: `origin/main` em `6b0e6d8 C3.4: testes, docs e relatorio 56` (schema v19, backup v15), sem commits locais `ahead` e sem stashes.
- A retomada encontrou WIP não commitado com schema/backup/importação, modelo, compositor, editor de camadas e integrações de sala/estrutura já iniciados, mas sem documentação, relatório 57, commits ou verificação final completa.
- Classificação inicial: schema/backup/importação **parcial** (faltava validar/ajustar fluxos); editor de camadas **parcial**; fusão/bake **parcial** (teste de integração da sala falhando); chaves públicas **feito** no WIP; testes/docs/relatório/commits **não feito**.
- Correções da retomada: `SurfaceLayerComposer` passou a usar diretório temporário como fallback quando `path_provider` não está disponível em teste; `RoomScreen` só consulta/carrega imagens de camadas quando existem peças (`piecePartIds.isNotEmpty`), evitando regressão de tempo de carregamento em salas sem peças; o helper de espera do teste de UI alterna janelas reais de `runAsync` e `pump` para concluir a cadeia assíncrona de decodificação/composição; foi adicionado teste de integração de fusão em `StructureScreen` com undo/redo.
- Diagnóstico final: todos os itens do C3.5 foram concluídos sem descartar o WIP válido.

## Implementação realizada

- **Modelo e persistência:** `lib/models/surface_layer.dart` define `SurfaceLayer` com alvo `scene_part`/`structure_block`, `image_path`, `z_order`, `offset_x`, `offset_y`, `scale`, `rotation_deg`, `opacity`, `visible`, `crop_rect_json` e `created_at`, com defaults seguros, `copyWith`, `adjustment` e conversão de banco.
- **Schema SQLite v20 (aditivo):** a tabela `surface_layers` é criada em `_onCreate` e na migração v19→v20 com verificação em `sqlite_master`; `DatabaseHelper` oferece CRUD por alvo/geral, remove camadas ao excluir peça/bloco, aceita camadas em `replaceAllData` e exporta JSON `version: 16` com `surfaceLayers`.
- **Backup `.zip` v16:** exportação inclui `surfaceLayers` e as imagens das camadas entram no `.zip` via `saveImagesAndRewrite`/`restoreImagesAndRewrite`; o `.json`/`.zip` importa v1–v16, importa listas ausentes em versões antigas como vazias, rejeita v17+ e sanitiza camadas inválidas com avisos no preview (`BackupPreview.surfaceLayerCount`).
- **Sanitização de importação:** alvo/tipo inválido, imagem ausente, ordem/visibilidade/opacidade/crop/datas inválidos são descartados ou normalizados com aviso; dados válidos preservam vínculo por `target_type`/`target_id` e ordem.
- **Composição/fusão:** `lib/services/surface_layer_composer.dart` compõe imagem base + camadas visíveis em PNG local respeitando `z_order`, offset/escala/rotação/opacidade, ajuste UV e `crop_rect_json`; retorna `null` com segurança quando não há imagem decodificável; grava em documentos do app com fallback temporário em ambientes de teste.
- **Editor de camadas:** `lib/widgets/surface_layers_sheet.dart` oferece folha compacta em 360×640 com alvos ≥ 44 dp para adicionar, reordenar, alternar visibilidade, duplicar, remover, ajustar posição/escala/rotação/opacidade e fundir; chaves públicas `surface_layers_sheet`, `surface_layers_empty`, `surface_add_layer_button`, `surface_bake_button`, `surface_layers_close` e `surface_layer_*`.
- **Renderização e fusão na sala:** `RoomScreen` ganha `dress_layers_button` na `dress_sheet`, carrega/desenha overlays de camadas nas faces (`_RoomPainter`/`_drawPieceLayers`) e `_bakePiece` funde a pilha na textura da peça, zera o ajuste UV, remove as camadas e recarrega a sala.
- **Renderização e fusão na estrutura:** `Structure3DView` recebe `surfaceLayers`, inclui imagens no cache e desenha overlays das faces/formas; `StructureScreen` adiciona “Camadas” no menu do bloco (`structure_block_layers_<id>`), `_bakeBlock` aplica o PNG e registra undo/redo restaurando imagem anterior e pilha de camadas.
- **Chaves públicas preservadas:** `build_grid_button`, `build_direct_drag_toggle`, `structure_measure_ruler`, `structure_reset_camera`, `dress_adjust_button`, `dress_uv_sheet`, `shape_uv_fit_selector`, `prefab_sheet`, `prefab_save_selected_button`, `prefab_save_structure_button`, `map_fit_button`, `map_scene_node_*`, `map_structure_node_*`, `hub_notes_button`, `hub_search_button` e `hub_routes_button` seguem nos fluxos existentes.
- **Testes:** criados `database_v19_migration_test.dart`, `surface_layers_test.dart` e `surface_layers_ui_test.dart`; expectativas de schema/backup foram atualizadas para SQLite v20/backup v16 (T31 rejeita v17).

## Verificação

- `git diff --check`: limpo.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 81.8s)`.
- Testes em partes com `~/flutter/bin/flutter test --no-pub --concurrency=1` (a suíte completa não foi executada em processo único no Termux; 32 arquivos, 209 testes verdes):
  - `test/database_v19_migration_test.dart` e lote banco/migrações/backup/importação/mundos/notas/prefabs: 101 verdes (migração v19→v20 criando `surface_layers` sem perder dados, `backup_service_test` 11, `import_service_test` 40, `custom_prefabs_backup_test` 4, `world_backup_test` 3, `notes_routes_test` 6, `database_s9_test` 5, entre outros).
  - `test/surface_layers_test.dart`: 5 verdes (CRUD/ordem/opacidade, backup v16 `.zip` com imagens, sanitização e rejeição v17, fallback seguro sem imagem, composição PNG local).
  - `test/surface_layers_ui_test.dart`: 3 verdes (editor em 360×640, fusão no `RoomScreen` limpando a pilha, fusão em `StructureScreen` com undo/redo).
  - Lote prefabs/UV/sala: 30 verdes (`custom_prefabs_test` 1, `image_uv_adjustment_test` 6, `image_uv_persistence_test` 3, `image_uv_ui_test` 2, `room_screen_test` 18).
  - Lote construção/andar: 29 verdes (`build_mode_test` 19, `walk_mode_test` 10).
  - `test/widget_test.dart` isolado: 41 verdes.

## O que não foi verificado

- **Aparelho físico:** não foi feita validação visual/tátil real do editor de camadas, da sobreposição em faces/blocos, da fusão PNG em sala/estrutura, do undo/redo de fusão e dos alvos de 44 dp em tela real. As validações visuais pendentes de S8.5–S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3 e C3.4 continuam pendentes.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.5 não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta retomada; validação continua dependente do CI.
