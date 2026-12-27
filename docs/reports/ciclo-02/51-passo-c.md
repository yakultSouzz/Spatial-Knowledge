# Relatório 51 — Passo C: notas com links, busca global, Mapa-múndi em grafo e percurso numerado

**Data:** 2026-12-27
**Ciclo:** 02
**Marco:** Passo C (Fase 2C)
**Estado:** concluído (Opção A aprovada: schema SQLite v17 / backup v13 aditivos)

## Fase 0 — Diagnóstico da retomada

- `origin/main` estava em `54ee1f7` (`Passo B: docs, relatorio 50 e formatacao`), sem commits do Passo C.
- A árvore local já continha a implementação não commitada do Passo C (schema/backup/modelos/UI/testes) e o relatório 51 ainda era o rascunho antigo de bloqueio aguardando aprovação Nível 2.
- Classificação antes de fechar o marco:
  1. **Schema v17 e backup v13 — implementado, mas ainda não validado/commitado:** tabelas `notes`, `routes` e `route_stops`, migração v16→v17, exportação v13 e importação v1–v13.
  2. **Notas, busca, grafo e percurso — implementado, mas com bugs de UI encontrados na validação:** telas do Grimório/editor, busca global, percurso, botões do hub e Mapa-múndi em grafo.
  3. **Testes e documentação — parcial:** testes novos existiam, mas precisavam ser executados em partes e o relatório/documentos ainda descreviam bloqueio.
- Correções feitas nesta retomada:
  - `route_planner_screen.dart` e `global_search_screen.dart`: `_reload` passou a atribuir o novo `Future` dentro de `setState(() { ... })`, evitando retorno de `Future` no callback.
  - `route_planner_screen.dart`: a lista da folha de adicionar parada foi envolvida em `Material(color: Colors.transparent)` para evitar a assertion de `ListTile` sem tinta.
  - `notes_routes_ui_test.dart`: helpers de settle/pop ajustados para operações assíncronas do sqflite em widget tests.
  - Um `dart format lib test` amplo foi executado e reformatou arquivos não relacionados; essas alterações foram revertidas com `git checkout --` e apenas os arquivos do Passo C permaneceram alterados.

## Implementação consolidada

- **Schema v17 (aditivo):**
  - `notes (id, world_id, folder_id, title, body, tags, favorite, created_at, updated_at)` com índice `(world_id, folder_id)`.
  - `routes (id, world_id, name, created_at, updated_at)` com índice por mundo.
  - `route_stops (id, route_id FK → routes ON DELETE CASCADE, position, target_type, target_id, label, created_at, updated_at)` com `UNIQUE(route_id, position)` e índice `(route_id, position)`.
  - Migração v16→v17 cria apenas as tabelas novas e preserva os dados; bancos novos nascem com elas vazias.
- **Notas e links:**
  - `Note` normaliza `world_id` nulo para o mundo padrão e valida pasta pertencente ao mundo; `updateNote` preserva `created_at` e atualiza `updated_at`; favorito é 0/1; `deleteFolder` reparenta notas para o pai/raiz; `deleteWorld` bloqueia mundos com notas, rotas, pastas, cenas ou estruturas.
  - `NoteLinkGraph` deriva links `[[Título]]` do corpo atual (aceita alias `|`, ignora caixa/espaços extras), escopados por mundo; links resolvidos, pendentes e backlinks são calculados sem tabela persistida.
- **Percursos:**
  - `RoutePlan`/`RouteStop` com allowlist `scene`/`structure`/`object_memory`.
  - `addRouteStop` valida rota e existência do destino, grava label e posição no fim; `reorderRouteStops` valida a permuta completa em transação; `deleteRouteStop` recompacta posições; `deleteScene`, `deleteStructure`, `deleteRoomObject` e `deleteObjectMemory` removem paradas órfãs em transação.
- **Backup v13 / ImportService:**
  - Exportação JSON/`.zip` v13 inclui `notes`, `routes` e `routeStops`, além de todos os dados do Passo B.
  - Importação aceita v1–v13 e rejeita v14+ com `Versão de backup incompatível`; v1–v12 importam notas/rotas vazias.
  - Em v13: valida tipos/datas/favorito/PK e allowlist de `target_type`; mundo inválido de nota/rota vai para o mundo padrão e pasta inválida vira nula com aviso; paradas de rota/destino inexistente são descartadas com aviso e `position` é recompactada; `position` duplicada/negativa e `target_type` inválido rejeitam o arquivo.
  - `BackupPreview` expõe `noteCount`/`routeCount`/`routeStopCount`; `ImportResult` expõe `importedNotes`/`importedRoutes`/`importedRouteStops`; `replaceAllData` limpa e recarrega as três tabelas.
- **UI:**
  - Hub (`SceneListScreen`): novos botões `hub_notes_button` (Grimório), `hub_search_button` (busca global) e `hub_routes_button` (percurso), preservando as chaves do Passo B.
  - `GrimorioScreen`: notas por mundo/pasta, filtros Todas/Favoritas, criação, edição, exclusão e favorito.
  - `NoteEditorScreen`: título, corpo, etiquetas, favorito, links resolvidos/pendentes e backlinks navegáveis.
  - `GlobalSearchScreen`: busca com filtros de notas, lugares, estruturas, objetos, recortes e memórias (incluindo memória de objeto), abrindo o item de origem.
  - `RoutePlannerScreen`: cria/renomeia/exclui percursos por mundo, adiciona/remove/reordena paradas, mostra `Parada X de N` com Anterior/Próximo/Abrir parada e abre cena, estrutura ou sala da memória de objeto.
  - `UniverseMapScreen`: preserva `map_fit_button`, `map_scene_node_*` e `map_structure_node_*`; adiciona `map_note_node_*`, links resolvidos, nós pendentes `map_pending_node_*`, arestas de links e abertura do editor ao tocar em nota.

## Verificação

- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 81.8s)`.
- `git diff --check`: limpo.
- Testes executados em partes com `~/flutter/bin/flutter test --no-pub` (a suíte completa em processo único não foi executada devido à orientação para Termux):
  - `database_v16_migration_test.dart`: 1 verde (migração v16→v17 cria tabelas/colunas/FK e preserva cena).
  - `notes_routes_test.dart`: 6 verdes (links/backlinks/pendentes; CRUD/favorito/pasta/mundo/reparent; percursos/órfãos/limpeza; round-trip v13; importação v13 sanitizada; rejeição de `position` duplicada e `target_type` inválido).
  - `notes_routes_ui_test.dart`: 4 verdes em 360×640 (Grimório pelo hub; busca global; Mapa-múndi em grafo; percurso numerado).
  - `world_backup_test.dart`: 3 verdes; `import_service_test.dart`: 40 verdes (inclui rejeição v14); `backup_service_test.dart`: 11 verdes; `database_s9_test.dart`: 5 verdes.
  - Migrações `database_v7_test.dart` (4), v8–v16 (9) e `database_migration_test.dart` (1): 14 verdes no total do grupo de migrações (sendo 13 de v7–v16).
  - Regressões obrigatórias verdes em execuções separadas: `nested_structure_test.dart` 2, `door_flow_test.dart` 14, `walk_mode_test.dart` 7, `build_mode_test.dart` 13 e `widget_test.dart` (execução verde; contagem truncada no log).
- Commit das alterações e push normal para `origin/main` (sem force push) realizados nesta retomada.

## O que não foi verificado

- **Aparelho físico:** validação visual do Passo C (Grimório, editor com links/backlinks, busca global, percurso numerado, nós/arestas/pendentes do Mapa-múndi em grafo) e das pendências visuais de S8.5–S10.2 e Passo B.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do Passo C não foi acompanhado.
