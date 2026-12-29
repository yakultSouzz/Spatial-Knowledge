# Relatório 56 — C3.4: Prefabs criáveis e armazenáveis

**Data:** 2026-12-29
**Ciclo:** 03
**Marco:** C3.4
**Estado:** concluído (schema SQLite v19 e backup `.zip` v15; importação v1–v15)

## Fase 0 — Diagnóstico da retomada

- Base: `origin/main` em `2b047cb C3.3: testes, docs e relatorio 55`.
- A retomada encontrou alterações C3.4 ainda não commitadas (schema/backup/importação, modelo, geometria e UI iniciados), sem atualização de testes, documentação, relatório ou commits.
- Classificação inicial: código principal em andamento; faltavam testes novos, atualização das expectativas v18/v14 para v19/v15, regressões, docs, relatório 56, commits atômicos e push.

## Implementação realizada

- **Modelo e persistência:** criado `lib/models/custom_prefab.dart` com `CustomPrefab` (`id`, `name`, `category`, `blocks`, `createdAt`, `updatedAt`), categorias `small`/`medium`/`large`, normalização para `medium`, serialização de `blocks_json` e decodificação segura de blocos preservando forma, rótulo, posição, rotação, tamanho, imagem, cor e ajuste de imagem/UV.
- **Schema v19 (aditivo):** tabela `custom_prefabs(id, name, category DEFAULT 'medium', blocks_json, created_at, updated_at)` criada em `_onCreate` e na migração `oldVersion < 19` com verificação de existência em `sqlite_master`. CRUD adicionado em `DatabaseHelper` (`getCustomPrefabs`, `getCustomPrefabById`, `insertCustomPrefab`, `updateCustomPrefab`, `deleteCustomPrefab`) e `replaceAllData` limpa/insere os prefabs importados.
- **Backup v15:** exportação grava `version: 15` e inclui `customPrefabs`; `blocks_json` é percorrido para incluir imagens locais no `.zip` e restaurar caminhos na importação. Importação aceita v1–v15, rejeita v16+ e importa `customPrefabs` ausente em versões antigas como vazio.
- **Sanitização de prefabs na importação:** `BackupPreview.customPrefabCount` e `ParsedBackup.customPrefabs` foram adicionados. Prefabs sem blocos válidos são ignorados com aviso; categoria inválida vira `medium`; números de bloco recebem defaults/clamps; forma inválida vira `box`; imagem ausente/inválida é limpa; UV inválido é normalizado com defaults seguros; PKs duplicadas são rejeitadas e cada sanitização gera aviso no preview.
- **Geometria:** `lib/geometry/prefabs.dart` ganha `customPrefabTemplate` (key `custom_<id>`, nome e descrição com categoria/quantidade de blocos), `normalizePrefabBlocks` (centraliza X/Z, apoia Y no chão, zera vínculos de cena/porta e preserva imagem/cor/UV) e `prefabBoundsForBlocks` reutilizado por `prefabBoundsOf`.
- **UI de prefabs:** `StructureScreen` mantém a folha `prefab_sheet` com seção “Meus prefabs” + “Nativos” e adiciona `prefab_save_selected_button` (44 dp, desabilitado sem seleção) e `prefab_save_structure_button` (44 dp), diálogo stateful `prefab_name_dialog` com nome/escala (`prefab_scale_small/medium/large`), renomear/excluir com confirmação (`prefab_rename_<id>`, `prefab_delete_<id>`, `prefab_delete_dialog`/`_confirm`) e atualização da lista na própria folha.
- **Inserção:** prefabs customizados são carregados do banco, convertidos em `PrefabTemplate` e inseridos pelo mesmo fluxo dos nativos (`placePrefabAtFreePoint`, checagem de sobreposição/snap, `insertStructureBlocks`), com undo/redo em lote limitado a 30 entradas e mensagem de confirmação. As chaves públicas dos prefabs nativos e da folha foram preservadas.
- **Testes:** criados `database_v18_migration_test.dart`, `custom_prefabs_backup_test.dart` e `custom_prefabs_test.dart`; expectativas de versão dos testes existentes foram atualizadas para SQLite v19/backup v15 e T31 passou a validar rejeição de v16.

## Verificação

- `git diff --check`: limpo.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 85.9s)`.
- Testes em partes com `~/flutter/bin/flutter test --no-pub --concurrency=1` (a suíte completa não foi executada em processo único no Termux; 52 arquivos, 362 testes verdes):
  - `test/database_v18_migration_test.dart`: 1 verde (v18→v19, colunas de `custom_prefabs`, preservação de cena).
  - `test/custom_prefabs_backup_test.dart`: 4 verdes (JSON v15 com UV, `.zip` v15 com imagem em `blocks_json`, compatibilidade v14, sanitização com avisos).
  - `test/custom_prefabs_test.dart`: 1 verde (widget em 360×640: salvar estrutura/seleção, UV preservado, inserção sem sobreposição, undo/redo, renomear/excluir, alvos ≥44 dp e sem overflow).
  - Lote backup/importação/UV: 68 verdes (`backup_service_test` 11, `import_service_test` 40, `database_s9_test` 5, `world_backup_test` 3, `notes_routes_test` 6, `image_uv_persistence_test` 3).
  - Lote migrações e banco: 31 verdes (`database_v18_migration_test` 1, migrações v7–v18 e `database_migration_test`, `database_structures_test` 7, `database_test` 8).
  - Lote geometria/colocação/prefabs: 101 verdes (15 arquivos, incluindo `prefabs_test` 6, `walk_world_test` 12, `block_snap_test` 10, `image_uv_adjustment_test` 6, `nested_structure_test` 2).
  - Lote UI construção/UV/notas: 25 verdes (`build_mode_test` 19, `image_uv_ui_test` 2, `notes_routes_ui_test` 4).
  - Lote portas/andar: 41 verdes (`door_flow_test` 14, `door_portal_test` 13, `portal_environment_test` 4, `walk_mode_test` 10).
  - Lote final: 91 verdes (`locus_pins_test` 3, `room_cutouts_test` 15, `room_objects_test` 7, `room_screen_test` 18, `widget_test` 41, `world_folder_test` 5, `world_hub_test` 2).
- Durante o desenvolvimento do teste widget, o diálogo de nome descartava o `TextEditingController` antes do fim da animação de saída; foi corrigido com um diálogo `StatefulWidget` que descarta o controller no próprio `dispose`, e o teste foi reexecutado verde.

## O que não foi verificado

- **Aparelho físico:** não foi feita validação visual/tátil real da folha de prefabs customizados, do fluxo salvar seleção/estrutura, dos diálogos de nome/escala e de exclusão, da inserção com undo/redo e dos alvos de 44 dp em tela real. As validações visuais pendentes de S8.5–S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a e C3.3 continuam pendentes.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.4 não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta retomada; validação continua dependente do CI.
