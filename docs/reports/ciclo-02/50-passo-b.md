# Relatório 50 — Passo B: mundos e pastas aninhadas

**Data:** 2026-12-26
**Ciclo:** 02
**Marco:** Passo B (Fase 2C)
**Estado:** concluído (Opção A: schema SQLite v16 / backup v12 aditivos); Passo C não iniciado

## Fase 0 — Diagnóstico da retomada

- `origin/main` estava em `014db0c` (`S10.2: testes, docs e relatorio 49`); a árvore local tinha 2 commits `ahead` já válidos (`ad69684` schema/backup/modelos e `9cac336` hub/testes), sem stash nem WIP de código.
- Alterações não commitadas encontradas: `ARCHITECTURE.md`, `HANDOFF.md`, `PROJECT_STATUS.md`, `ROADMAP.md`, `docs/IDEIAS.md` e o relatório `50-passo-b.md` ainda no estado antigo de bloqueio.
- Classificação dos itens do Passo B antes da retomada:
  1. **Schema v16 — feito** no commit `ad69684`: `worlds`, `folders` (`parent_id` + anti-ciclo na aplicação), colunas `world_id`/`folder_id`/`favorite`/`last_opened_at` em `scenes` e `structures`, migração v15→v16 criando `Meu mundo` e política de exclusão.
  2. **Backup v12 / ImportService — feito** no commit `ad69684`: exporta `worlds`/`folders` e novos campos; importa v1–v12, legados v1–v11 caem em `Meu mundo`, v12 sanitiza órfãos/ciclos/referências com avisos e v13+ é rejeitada.
  3. **UI do hub — feito** no commit `9cac336`: seletor/gerenciamento de mundos, navegador/criação/renomeação/movimentação/exclusão de pastas aninhadas, mover itens entre pastas/mundos, favoritos e recentes, preservando `StructureScreen`, `RoomScreen`, prefabs e aninhamento S10.2.
  4. **Testes e documentação — parcial**: os testes novos existiam e passavam, mas o relatório 50 ainda era o de bloqueio e os documentos tinham contagens divergentes (`migrações v7–v15 13` em vez de 12; `room_screen_test.dart` 22 em vez de 18). Também foi aplicado `dart format` pendente em `database_v7_test.dart`, `database_v11_migration_test.dart` e `database_v13_migration_test.dart`.

## Implementação consolidada

- **Schema v16 (aditivo):**
  - `worlds (id, name, created_at, updated_at)` e `folders (id, world_id FK CASCADE, parent_id FK CASCADE, name, sort_order, created_at, updated_at)` com índice `idx_folders_world_parent`.
  - `scenes` e `structures` ganham `world_id`, `folder_id`, `favorite INTEGER NOT NULL DEFAULT 0` e `last_opened_at`.
  - Migração v15→v16 tolera tabelas/colunas parciais, cria `Meu mundo` e associa ambientes/estruturas existentes; banco novo também nasce com `Meu mundo`; inserções antigas normalizam `world_id` nulo para o mundo padrão.
  - Anti-ciclo em pastas: `wouldCreateFolderCycle` e `reparentFolder` (rejeita ciclo, pasta pai inexistente ou de outro mundo); `insertFolder` valida mundo e pai; `moveSceneToFolder`/`moveStructureToFolder` validam mundo e pasta.
  - `updateScene` continua alterando apenas `name`/`image_path` e preserva a organização.
- **Política explícita de exclusão:**
  - **Pasta:** `deleteFolder` move subpastas e itens (ambientes/estruturas) para a pasta pai (ou raiz do mundo) e só então apaga a pasta; nunca apaga subpastas, ambientes ou estruturas.
  - **Mundo:** `deleteWorld` só apaga mundo sem pastas, ambientes nem estruturas e nunca remove o último mundo; caso contrário retorna `0` e a UI avisa.
- **Backup v12 / ImportService:**
  - Exportação JSON v12 inclui `worlds`, `folders` e `world_id`/`folder_id`/`favorite`/`last_opened_at` em `scenes` e `structures`.
  - Importação aceita v1–v12; v1–v11 cria `Meu mundo` e coloca os lugares existentes nele com `favorite = 0` e `last_opened_at` nulo; v12 com listas ausentes também gera o mundo padrão.
  - Em v12: pastas com mundo inexistente são descartadas com aviso; `parent_id` órfão/de outro mundo vira raiz com aviso; ciclos são quebrados com aviso; `world_id` inválido de ambiente/estrutura vai para o mundo padrão com aviso; `folder_id` inválido/de outro mundo vira nulo com aviso; `favorite` fora de 0/1 e `last_opened_at` não ISO são rejeitados. v13+ é rejeitada com `Versão de backup incompatível`.
- **UI do hub (`SceneListScreen`):**
  - Seletor de mundo (`world_selector`), gerenciador (`world_manager_sheet`) com criar/renomear/excluir mundo.
  - Navegador de pastas aninhadas (`folder_browser_sheet`, `folder_option_*`), criação (`create_folder_dialog`), renomeação, mover (`move_folder_dialog`) e exclusão (`delete_folder_dialog`).
  - Filtros `Todos`/`Favoritos`/`Recentes` (`hub_filter_*`) escopados ao mundo/pasta atual; recentes exige `lastOpenedAt` não nulo e ordena decrescente.
  - Mover ambiente/estrutura (`move_item_sheet`, `move_target_world_*`, `move_target_folder_*`) e favoritar (`favorite_environment_button`, `favorite_structure_button`).
  - Abrir ambiente/estrutura registra `markSceneOpened`/`markStructureOpened`; chaves antigas do hub, `StructureScreen`, `RoomScreen`, prefabs e aninhamento S10.2 foram preservados.

## Verificação

- `flutter analyze --no-pub`: `No issues found!` (0 issues).
- `git diff --check`: limpo.
- `dart format --output=none --set-exit-if-changed` nos arquivos alterados do Passo B: pendências dos 3 testes de migração corrigidas com `dart format`.
- Testes em partes (execuções separadas com `~/flutter/bin/flutter test --no-pub`):
  - `database_v15_migration_test.dart` 1 (v15→v16 cria `Meu mundo` e colunas)
  - `world_folder_test.dart` 5 (mundo padrão, CRUD/anti-ciclo, mover itens, exclusão de pasta, exclusão de mundo)
  - `world_backup_test.dart` 3 (round-trip v12, v1–v11 em `Meu mundo`, v12 com órfãos/ciclos/referências inválidas)
  - `world_hub_test.dart` 2 (widget 360×640, sem overflow)
  - `import_service_test.dart` 40 (inclui T31 rejeição de v13+)
  - `backup_service_test.dart` 11
  - `database_s9_test.dart` 5
  - migrações `database_v7_test.dart` 4, v8–v15 8 (total 12) e `database_migration_test.dart` 1
  - regressões: `database_test.dart` 8, `database_structures_test.dart` 7, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `door_flow_test.dart` 14, `build_mode_test.dart` 13, `walk_mode_test.dart` 7, `portal_environment_test.dart` 4, `room_screen_test.dart` 18 e `widget_test.dart` 41.
- A suíte completa em processo único não foi executada (orientação de rodar em partes no Termux).
- Push normal para `origin/main` (sem force push) realizado nesta retomada.

## O que não foi verificado

- **Aparelho físico:** validação visual do Passo B (seletor/gerenciamento de mundos, navegador de pastas aninhadas, filtros Favoritos/Recentes, folhas de mover/favoritar e diálogos) e das etapas anteriores pendentes.
- **CI:** não conferido (`gh auth status` sem autenticação; o workflow do push não foi acompanhado).
- **Passo C:** não iniciado.
