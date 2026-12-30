# Relatório 58 — C3.6: Tela inicial Start Graph

**Data:** 2026-12-30
**Ciclo:** 03
**Marco:** C3.6
**Estado:** concluído (sem alterar schema SQLite v20 nem backup `.zip` v16)

## Fase 0 — Diagnóstico da retomada

- Base publicada: `origin/main` em `dd274a3 C3.5: docs e relatorio 57` (schema v20, backup v16), árvore limpa e sem stashes.
- O C3.6 foi iniciado sem WIP: `git status -sb` mostrava apenas `## main...origin/main` e `git log -1` confirmava `dd274a3`.
- Foram inspecionados `lib/main.dart`, `lib/screens/universe_map_screen.dart`, `lib/utils/note_links.dart`, `lib/database/database_helper.dart`, modelos de cena/estrutura/nota/hotspot/bloco e `test/world_hub_test.dart`.
- Decisão de implementação: manter a tela inicial independente do Mapa Livre existente, reutilizando as APIs de leitura do banco e `NoteLinkGraph`, sem alterar schema, backup ou chaves públicas.

## Implementação realizada

- **Abertura do app:** `lib/main.dart` passa a usar `home: const StartGraphScreen()` e mantém `navigatorObservers: [isekaiRouteObserver]`.
- **Tela e dados:** `lib/screens/start_graph_screen.dart` carrega em `Future.wait` ambientes (`Scene.type == 'environment'`), estruturas, notas, portais e blocos de estrutura. Os nós reais são estruturas (`structure_<id>`), ambientes (`scene_<id>`) e notas (`note_<id>`); as arestas vêm de portais entre ambientes, `StructureBlock.sceneId`, `StructureBlock.linkedStructureId` e links `[[Título]]` resolvidos por `NoteLinkGraph`. Links pendentes não viram aresta.
- **Visual e interação:** layout orbital com silhueta de cérebro, malha e arestas em `CustomPainter`; pan/zoom por gesto com escala `0.65..2.4`; pulso sutil em favoritos/recentes; alvos de toque de 44 dp (`start_graph_node_<tipo>_<id>`); resumo com contagens de estruturas, ambientes e nós conectados.
- **Mini-cartão:** `start_graph_mini_card` mostra nome, tipo e número de conexões; oferece fechar (`start_graph_card_close`), abrir nó (`start_graph_card_open`) e focar conexões (`start_graph_card_focus`), centralizando o nó e destacando arestas/vizinhos com indicador `start_graph_focused_indicator`.
- **Navegação:** `ENTRAR / START` (`start_graph_enter_button`) abre a última cena com `lastOpenedAt` (`RoomScreen` para ambiente, `SceneViewer` para foto) ou o Hub quando não há cena aberta. Atalhos `Abrir Hub` (`start_graph_open_hub`), `Mapa Livre` (`start_graph_open_map`) e atualização (`start_graph_refresh`) foram adicionados.
- **Chaves públicas preservadas:** as chaves existentes do hub, Mapa Livre, construção, ajuste de UV, prefabs, camadas e memórias não foram alteradas; `map_scene_node_*`, `map_structure_node_*`, `map_note_node_*` e `map_fit_button` continuam no `UniverseMapScreen`.
- **Sem mudanças de contrato:** nenhuma tabela/coluna SQLite, versão de backup, importação/exportação ou dependência foi alterada; o estado do grafo e o pan/zoom são apenas memória da tela.

## Testes e verificação

- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 80.5s)`.
- `git diff --check`: limpo.
- Testes em partes com `~/flutter/bin/flutter test --no-pub --concurrency=1` — **10 arquivos, 93 testes verdes**:
  - `test/start_graph_screen_test.dart`: 6 verdes em 360×640 — nós reais e resumo (`2 estruturas`, `2 ambientes`, `6 conectados`), mini-cartão com foco de conexões e abertura de `StructureScreen`, CTA sem cena abrindo o Hub, CTA com última cena abrindo `RoomScreen`, atalho `Abrir Hub` e atalho `Mapa Livre`.
  - Lote `test/world_hub_test.dart`, `test/world_folder_test.dart` e `test/widget_test.dart`: 48 verdes.
  - Lote `test/notes_routes_ui_test.dart`, `test/surface_layers_ui_test.dart` e `test/custom_prefabs_test.dart`: 8 verdes.
  - Lote `test/image_uv_ui_test.dart`, `test/build_mode_test.dart` e `test/walk_mode_test.dart`: 31 verdes.
- A suíte completa em processo único não foi executada no Termux; os testes foram rodados em lotes sequenciais.

## O que não foi verificado

- **Aparelho físico:** não foi feita validação visual/tátil real do Start Graph, do pan/zoom, do mini-cartão, do foco de conexões, do CTA, dos atalhos, do pulso de favoritos/recentes e dos alvos de 44 dp. As validações visuais pendentes de S8.5–S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4 e C3.5 continuam pendentes.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.6 não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta retomada; validação continua dependente do CI.

## Próximo passo

- Validar o C3.6 e os marcos anteriores em aparelho físico e conferir o CI dos pushes; depois seguir para o próximo marco aprovado (peças criáveis pelo usuário e espaço sem limites), sem misturar escopos.
