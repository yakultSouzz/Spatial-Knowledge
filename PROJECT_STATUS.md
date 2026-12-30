# Project Status - Spatial Knowledge

**Última atualização:** 2026-12-30

## Status Geral

- **Fase Atual:** 10 (Ciclo 02 — S8.1 a S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6 e C3.6a entregues; schema v20/backup v16; próximo: peças criáveis pelo usuário e espaço sem limites)
- **Ciclo:** 02/C3 (em andamento)
- **Ambiente:** Validado (Termux/PRoot aarch64 para análise e testes; build release validado no CI)
- **CI/CD:** GitHub Actions — `build_apk.yml` estável (run `#88` verde em `7cb2fcb`, CMake 3.22.1); S10.1 (`9718720`) informada como CI verde e validada em aparelho físico; CI dos pushes da S10.2, do Passo B, do Passo C, do C3.1, do C3.2, do C3.2a, do C3.3, do C3.4, do C3.5, do C3.6 e do C3.6a a confirmar (`gh` sem login — não conferido)

## Funcionalidades Entregues

- Renderização 3D de ambientes com paredes, pisos, tetos e janelas.
- Objetos 3D para mobiliário e decoração com posicionamento e rotação.
- Sistema de navegação com controles de câmera e colisão básica.
- Efeitos visuais: iluminação, sombras e texturas.
- Interface de usuário para criação e edição de ambientes.
- Estruturas empilháveis, vista externa orbital e formas decorativas (S8.1–S8.3).
- Modo Construir com encaixe, duplicar, mover e desfazer (S8.4).
- Interface de construção finalizada com alternância Modo/Gaveta, cards de formas, mapa de estruturas read-only, pad de movimento e acento ciano (S8.5); S8.5.1 traz ordem de desenho por face/triângulo, gaveta recolhível por arrasto, câmera reenquadrando pela área visível acima da gaveta, chip de dica único e campo "Prof.".
- Biblioteca de recortes e objetos soltos na sala (S9.1) com refinos de interface (S9.1.1); **S9.2** adiciona memória por recorte (`object_memories`: título, corpo, tags, imagem própria, Loci estável, revisão), billboard e modo Explorar com pinos/cartão/editor.
- **S9.3.1** adiciona terreno plano/infinito em grade alinhada e modo Andar por fora em primeira pessoa: `WalkCamera`/`WalkWorld` (colisão círculo-OBB com deslizamento; só blocos com base < 2,0 m bloqueiam; blocos acima passam por baixo), culling a 300 m, barra Passo/Reposicionar e mesmo toque em bloco com “Entrar”; órbita preservada e sem schema/backup novos.
- **S9.3.2** adiciona porta marcada por face (`structure_blocks.door_face`), geometria pura de entrada/saída, marcador dourado na vista externa, botão `Entrar` em Andar, fade curto até `RoomScreen` na entrada correspondente e retorno por `Sair` à pose externa; seletor de porta fica só em blocos de andar, decoração continua sem porta.
- **S9.3.2.1** refina a interface (título da sala sem truncar, `Sair` em ícone com tooltip, barra de comandos compacta/rolável, carregamento em barra fina), pré-carrega a sala com teto de 1,5 s e scrim de tema para evitar tela preta, e mostra a porta por dentro com contorno dourado e `Sair` flutuante a ≤1,5 m; sem schema/backup novos.
- **S9.3.3** salva a pose externa em memória/sessão (`WalkPoseSession`, sem schema/backup novos) e reduz alocações/custo de `cullBlocksByDistance`, `buildGroundGrid` e `orderStructurePrimitives` sem alterar o comportamento S9.3.1–S9.3.2.1.
- **S9.4** compacta a gaveta de construção (176 dp aberta/80 dp recolhida, Adicionar e cartão do bloco na mesma linha), torna a gaveta de recortes recolhível por arrasto (220 dp aberta/46 dp fechada) mantendo os controles secundários visíveis e transforma os ambientes do hub em carrossel horizontal (`scene_carousel`); sem schema/backup/dependências novos.
- **S10.1 (prefabs)** adiciona catálogo puro com Casa simples (7 blocos), Torre (6), Portal / Arco (7), Ponte / Passarela (6) e Planeta com anel (14), botão `drawer_prefab_button` na gaveta (44 dp, sem aumentar 176/80 dp), folha `prefab_sheet` e inserção em ponto livre com transação e desfazer/refazer; blocos são comuns em `structure_blocks`, sem schema/backup novos.
- **S10.2 (aninhamento, Opção A)** adiciona `link_kind`/`linked_structure_id` em `structure_blocks` (schema v15/backup v11), importação v1–v11 que aceita/sanitiza vínculos inválidos e limpeza transacional de vínculos ao excluir a estrutura-alvo; UI vincula formas decorativas a estrutura/planeta/portal e abre o alvo com `structure_open_link_button` (44 dp, “Entrar” para portal), preservando câmera, seleção e pose de Andar ao voltar.
- **Passo B (mundos e pastas aninhadas)** adiciona `worlds`/`folders` e `world_id`/`folder_id`/`favorite`/`last_opened_at` em `scenes`/`structures` (schema v16/backup v12); migração cria “Meu mundo” e preserva ambientes/estruturas; hub ganha seletor/gerenciamento de mundos, navegador/criação/renomeação/movimentação/exclusão de pastas aninhadas, filtros Todos/Favoritos/Recentes, mover itens e favoritar; excluir pasta preserva subpastas/itens e excluir mundo exige vazio (nunca o último); importação aceita v1–v12 (v13+ rejeitada), legados vão para “Meu mundo” e referências inválidas de v12 são sanitizadas com aviso.
- **Passo C (notas, busca, grafo e percurso)** adiciona `notes`, `routes` e `route_stops` (schema v17/backup v13); migração v16→v17 preserva dados e o backup aceita v1–v13 (v14+ rejeitada); notas por mundo/pasta com título, corpo, etiquetas, favorito, links `[[Título]]` derivados com backlinks/pendentes e reparentamento ao excluir pasta; Grimório no hub, editor de notas, busca global por notas/lugares/estruturas/objetos/recortes/memórias e percurso numerado por mundo com paradas de cena, estrutura e memória de objeto, reordenação, próximo/anterior, abertura e limpeza de órfãos; Mapa-múndi em grafo ganha nós de notas, links resolvidos e pendentes, preservando lugares e estruturas read-only.
- **C3.1 (ergonomia do Modo Construir)** adiciona grade ajustável em memória (0,25/0,5/1,0 m, padrão 0,5 m) aplicada ao mover por passo e ao snap do arrasto direto sem alterar o encaixe por face; régua compacta com `L × P × A`, posição e deslocamento (`ΔX`/`ΔZ`) em 360×640; arrasto direto na vista com snap, bloqueio de sobreposição, cancelamento ao usar dois dedos (volta à órbita), desfazer/refazer (máx. 30) e Enquadrar; sem schema/backup/dependências novos.
- **C3.2 (controles PS no Explorar e UI de Construção mobile)** transforma a barra de Andar em layout de emulador (D-pad inferior esquerdo para frente/trás/strafe, cluster direito para girar/avançar/reposicionar, arraste na vista para olhar e toggle `structure_walk_sensitivity` em memória), com alvos de 44 dp e 360×640 sem overflow; no Construir adiciona ações rápidas por ícone (`Mover`, `Girar`, `Tamanho`, `Grade`, `Arrastar`, `Prefab`), cartão compacto com ellipsis e atalhos de ±0,1 m/±0,5 m/±15° no formulário, mantendo encaixe por face em 0,5 m e grade em memória restrita a passo/arrasto direto; sem schema/backup/dependências novos.
- **C3.2a (refino visual do controle Andar/Explorar)** reduz `structure_walk_bar` para 140 dp e mantém só o D-pad translúcido com as quatro setas de movimento (frente/trás/strafe, 44 dp) e o micro-toggle `structure_walk_sensitivity` (44 dp); remove o cluster `△/○/✕`/giro/reset, mantém o arraste para olhar, a sensibilidade normal/alta em memória e a repetição sem timer pendente; sem schema/backup/dependências novos.
- **C3.3 (ajuste de imagem/UV e edição de formas)** adiciona `offset_x`/`offset_y`/`scale`/`rotation_deg`/`fit_mode` em `scene_parts` e `structure_blocks` (schema v18/backup v14), com `cover`/`contain`/`stretch`/`tile`; folha compacta de ajuste na face (`dress_uv_sheet`) e no formulário de forma, passos ±0,05/±0,1/±15°, reset/aplicar/cancelar, renderização com `fitImageUvRect`/`adjustedVertexUvPixels` e persistência compatível com backups v1–v14 (v15+ rejeitada; ajustes inválidos sanitizados com aviso).
- **C3.5 (colagem em camadas e fusão em objeto único)** adiciona `surface_layers` (schema v20/backup v16) com alvo `scene_part`/`structure_block`, imagem, `z_order`, offset/escala/rotação/opacidade, visibilidade e recorte JSON; editor compacto em 360×640 (`surface_layers_sheet`) para empilhar, reordenar, duplicar, remover, ajustar e fundir; composição PNG local com fallback seguro; renderização de overlays em `RoomScreen` e `Structure3DView`; fusão na textura da peça (`dress_layers_button`) e do bloco (`structure_block_layers_<id>`) com undo/redo; importação v1–v16 sanitiza camadas/imagens/ajustes com avisos e rejeita v17+.
- **C3.6a (refino visual da StartGraphScreen)** remove o card retangular e coloca o grafo de borda a borda sobre fundo azul-noite com glow/vinheta; enriquece o `CustomPainter` com cérebro lateral (lobos, tronco, cerebelo, sulcos, halo central, anéis orbitais, nós decorativos e conexões curvas), nós reais com halo/cores ouro-ciano-violeta e rótulos em pílula com truncamento/anticolisão/ocultação em zoom baixo; reposiciona o resumo compacto acima do CTA e mantém alvos de 44 dp e chaves públicas. Sem schema/backup/dependências novos.
- **C3.6 (tela inicial Start Graph)** substitui a abertura direta do hub por `StartGraphScreen` (`lib/main.dart`), com grafo orbital imersivo de nós reais (estruturas, ambientes e notas) e arestas de portais, vínculos de blocos e links de notas resolvidos; resumo de contagens, pan/zoom, alvos de 44 dp, mini-cartão com abrir/focar conexões, CTA `ENTRAR / START` (última cena aberta ou Hub), atalhos `Abrir Hub`/`Mapa Livre` e atualização. Sem alterar schema v20, backup v16 ou chaves públicas existentes.
- **C3.4 (prefabs criáveis e armazenáveis)** adiciona `custom_prefabs` (schema v19/backup v15) com nome, categoria `small`/`medium`/`large`, `blocks_json` relativo preservando UV e CRUD; folha de prefabs lista “Meus prefabs” e nativos, salva seleção/estrutura, insere com snap/sobreposição/undo-redo (máx. 30), renomeia e exclui com confirmação em 360×640 com alvos ≥44 dp; importação v1–v15 sanitiza prefab/blocos/imagem/UV inválidos com avisos e rejeita v16+.
- Exportação e importação de backup `.zip` v16 com imagens (`worlds`, `folders`, `door_face`, `link_kind`, `linked_structure_id`, `favorite`, `last_opened_at`, `notes`, `routes`, `routeStops`, `customPrefabs`, `surfaceLayers` e ajustes de imagem/UV em peças, blocos e prefabs); importação compatível com v1–v16 (v17+ rejeitada), com listas antigas de notas/rotas/prefabs/camadas vazias, defaults de UV em backups antigos e sanitização v13/v14/v15/v16 com avisos.
- Portais entre ambientes com `targetSceneId` e encaixe por cena.

## Base Técnica

- Flutter/Dart com Riverpod para gerenciamento de estado.
- SQLite via `sqflite` com migrações (schema **v20**).
- Backups `.zip` versionados (**v16**) com imagens.
- Modelo de dados com cenas, objetos/portais, peças de estrutura, formas e uns.
- Padrão de cores ciano/ázul ciano `#00BCD4` para ações de construção/estruturas.
- CI/CD com GitHub Actions (`build_apk.yml`) — build Android release validado no run `#88`.
- Aviso não-bloqueante do KGP/`share_plus` monitorado; não impede build nem testes.

## Ciclo 02 — Estruturas Empilháveis e Formas

- [x] S8.1: Blocos/estruturas empilháveis + schema v10/backup v6.
- [x] S8.2: Vista externa orbital.
- [x] S8.2.1: Refinamentos de órbita/controles.
- [x] S8.3: Formas decorativas (box, cylinder, cone, sphere, plane) — schema v11/backup v7.
- [x] S8.4: Modo Construir com encaixe/duplicar/mover/desfazer.
- [x] S8.5: Interface de construção finalizada (cyan, gaveta, mapa de estruturas).
- [x] S8.5.1: Ordem de desenho por face/triângulo (figura sobre bloco não some) e refinos da gaveta/câmera/dica/campo "Prof.".
- [x] Correção de CI: CMake 3.22.1 instalado/validado no workflow Android; run `#88` verde.
- [ ] Validação visual real da S8.5/S8.5.1 no aparelho (cores, gaveta recolhível, chip, campo "Prof.", ordem de desenho, pad, cards, mapa, hit-test de face com a gaveta aberta e recolhida).
- [x] S9.1: biblioteca de recortes e objetos soltos na sala (grade 2.5D aditiva, aba "Objetos", schema v12/backup v8).
- [x] S9.1.1: refinos de interface dos recortes na sala (sem schema/backup/geometria novos).
- [x] S9.2: memória por recorte e modo Explorar (`object_memories`, billboard, Loci, cartão, revisão e editor) — schema v13/backup v9.
- [x] S9.3.1: terreno e andar por fora (chão plano/infinito, câmera de andar, colisão, grade alinhada, culling; sem schema/backup novos).
- [x] S9.3.2: entrada contínua por porta marcada (schema v14/backup v10, geometria de portal, marcador visual, fade e retorno).
- [x] S9.3.2.1: porta por dentro, entrada sem tela preta e refinos de interface (sem schema/backup novos).
- [x] S9.3.3: posição do observador salva em memória/sessão e culling/desempenho (sem schema/backup novos).
- [x] S9.3: mundo contínuo interior/exterior.
- [x] S9.4: gavetas inferiores compactas e recolhíveis e carrossel horizontal de salas (sem schema/backup novos).
- [x] S10.1 (prefabs): catálogo puro de 5 prefabs e inserção na gaveta de construção sem schema/backup novos.
- [x] S10.2 (aninhamento, Opção A): estrutura dentro de estrutura/planeta/portal com schema v15/backup v11, UI de vínculo/navegação e testes.
- [x] Passo B (mundos e pastas aninhadas): schema v16/backup v12, política de exclusão, importação sanitizada, UI do hub e testes.
- [x] Passo C (notas, busca, grafo e percurso numerado): schema v17/backup v13, Grimório, editor com links/backlinks, busca global, Mapa-múndi em grafo e percursos numerados.
- [x] C3.1 (ergonomia do Modo Construir): grade em memória, régua/medidas e arrasto direto com snap, desfazer/refazer e Enquadrar; sem schema/backup/dependências novos.
- [x] C3.2 (controles PS no Explorar e UI de Construção mobile): gamepad/D-pad, sensibilidade em memória, ações por ícone e atalhos de forma; sem schema/backup/dependências novos.
- [x] C3.2a (refino visual do controle Andar/Explorar): D-pad translúcido só com setas e micro-toggle de sensibilidade, sem cluster extra; sem schema/backup/dependências novos.
- [x] C3.3 (ajuste de imagem/UV e edição fácil de formas): schema v18/backup v14, `fitMode` cover/contain/stretch/tile, offsets/escala/rotação persistentes, UI de ajuste na face e em formas, compatibilidade v1–v14 e sanitização com aviso.
- [x] C3.5 (colagem em camadas e fusão em objeto único): schema v20/backup v16, `surface_layers`, editor compacto 360×640, overlays em sala/estrutura, fusão PNG local com fallback, undo/redo no bloco e importação v1–v16 sanitizada (v17+ rejeitada).
- [x] C3.6 (tela inicial Start Graph): `StartGraphScreen` como abertura do app, grafo orbital de estruturas/ambientes/notas com arestas reais, resumo, pan/zoom, mini-cartão, CTA `ENTRAR / START` e atalhos Hub/Mapa Livre; sem schema/backup/dependências novos.
- [x] C3.6a (refino visual da StartGraphScreen): canvas sem moldura, malha neural lateral mais rica, nós com halo/cores distintas e rótulos discretos com anticolisão, resumo compacto acima do CTA e cabeçalho discreto; 360×640 sem overflow e chaves públicas preservadas.
- [x] C3.4 (prefabs criáveis e armazenáveis): schema v19/backup v15, `custom_prefabs`, salvar seleção/estrutura, inserir com snap/sobreposição/undo-redo, renomear/excluir com confirmação, UV preservado, importação v1–v15 com sanitização e rejeição v16+.
- [ ] Depois: peças criáveis pelo usuário e espaço sem limites.

## Testes

- Validação S8.5.1: `flutter analyze --no-pub` limpo (`No issues found!`).
- Testes por partes (S8.5.1): 28 geometria (inclui `draw_order_test`), 11 build (gaveta aberta/recolhida, enquadramento, chip, câmera manual), 40 widget, 23 banco, 42 backup/importação — todos passaram.
- `git diff --check`: limpo.
- Build release Android: validado no GitHub Actions run `#88` (`completed successfully` em 8m21s) antes da S8.5.1; CI do push da S8.5.1 a confirmar no relatório 38.
- S9.1.1: `flutter analyze --no-pub` limpo; testes verdes em `room_cutouts_test.dart` (11), `room_objects_test.dart` (6) e `room_screen_test.dart` (18).
- S9.2: `flutter analyze --no-pub` limpo; testes de projeção Loci, objetos/billboard, sala/cartão/revisão/editor, banco/migração v12→v13, importação v8/v9 e backup v9 (detalhes no relatório 41). `widget_test.dart` isolado: 40 testes verdes.
- S9.3.1: `flutter analyze --no-pub` limpo; geometria 72 testes verdes (inclui `walk_world_test.dart` com 8), modo construir/andar 16 verdes (`walk_mode_test.dart` com 5), sala/objetos/recortes 39 verdes, `widget_test.dart` 40 verdes; suíte completa sequencial `12:40 +259: All tests passed!`; estabilizações de timing em `widget_test.dart` registradas no relatório 43.
- S9.3.2: `flutter analyze --no-pub` limpo (`No issues found!`; 59.6s após o código da UI e 22.8s na análise final após a correção da migração); 35 arquivos executados em partes no Termux: schema/backup/importação 53, geometria de porta 8, UI/andar/sala/recortes/objetos 76, `widget_test.dart` 40, migrações v7–v14 11, demais geometria/banco 61 e restantes 35 — todos verdes. Uma execução agregada de 22 arquivos estourou o timeout de 10 min do terminal e foi reexecutada em lotes menores; a suíte completa em processo único não foi rodada (orientação de testar em partes).
- S9.3.2.1: `flutter analyze --no-pub` limpo (`No issues found!`, 58.0s); `git diff --check` limpo; testes direcionados verdes (`door_portal_test.dart` + `door_flow_test.dart`: `+27`, título da sala: `+1`, fluxo de pré-carregamento: `+1`); **suíte completa sequencial** `12:48 +290: All tests passed!` (inclui `door_flow_test.dart` 14, `door_portal_test.dart` 13 e `walk_mode_test.dart` 6).
- S9.3.3: `flutter analyze --no-pub` limpo (`No issues found!`); testes em partes verdes: geometria/andar puro `+30` (`walk_world_test.dart` 11, `draw_order_test.dart` 2, `outer_faces_test.dart` 4, `shape_meshes_test.dart` 8, `orbit_camera_test.dart` 5), `walk_mode_test.dart` `+7`, `door_flow_test.dart` 14 + `door_portal_test.dart` 13 (`+27`); `git diff --check` limpo.
- S9.4: `flutter analyze --no-pub` limpo (`No issues found!`, 68.6s); `git diff --check` limpo; testes em partes verdes: `build_mode_test.dart` 12, `room_cutouts_test.dart` 15, `widget_test.dart` 41, `room_screen_test.dart` 18, `room_objects_test.dart` 7, `walk_mode_test.dart` 7 e `door_flow_test.dart` 14.
- S10.1: `flutter analyze --no-pub` limpo (`No issues found!`, 81.1s); `git diff --check` limpo; testes em partes verdes: `prefabs_test.dart` 6, `build_mode_test.dart` 13, `walk_mode_test.dart` 7, `door_flow_test.dart` 14, `widget_test.dart` 41 e teste filtrado de revisão inline em `room_cutouts_test.dart` 1; schema/backup/migração não foram alterados nem executados nesta rodada.
- S10.2: `flutter analyze --no-pub` limpo (`No issues found!`, 88.6s); `git diff --check` limpo; testes em partes verdes: `database_v14_migration_test.dart` 1, `nested_structure_test.dart` 2 (1 puro + 1 widget 360×640), `backup_service_test.dart` 11, `import_service_test.dart` 40, `build_mode_test.dart` 13, `walk_mode_test.dart` 7, `door_flow_test.dart` 14, `prefabs_test.dart` 6 e `widget_test.dart` 41.
- Passo C: `flutter analyze --no-pub` limpo (`No issues found!`, 81.8s); `git diff --check` limpo; testes em partes verdes: `database_v16_migration_test.dart` 1, `notes_routes_test.dart` 6, `notes_routes_ui_test.dart` 4 (360×640), `import_service_test.dart` 40, `backup_service_test.dart` 11, `world_backup_test.dart` 3, `database_s9_test.dart` 5, migrações v7–v16 13, e regressões `nested_structure_test.dart` 2, `door_flow_test.dart` 14, `walk_mode_test.dart` 7, `build_mode_test.dart` 13 e `widget_test.dart` (execução verde; contagem truncada no log).
- C3.1: `flutter analyze --no-pub` limpo (`No issues found!`, 74.0s); `git diff --check` limpo; testes em partes verdes: `build_mode_test.dart` 17 (grade/passo, face snap inalterado com grade 1 m, régua/deslocamento, arrasto direto com snap/desfazer/refazer/Enquadrar, sobreposição e 360×640), `block_placement_test.dart` 4, `block_snap_test.dart` 10, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `walk_mode_test.dart` 7, `notes_routes_ui_test.dart` 4, `door_flow_test.dart` 14 e `widget_test.dart` 41. Schema/backup/migração não foram alterados nem executados nesta rodada.
- C3.2: `flutter analyze --no-pub` limpo (0 issues); `git diff --check` limpo; testes em partes verdes: `walk_mode_test.dart` 10 (gamepad PS, sensibilidade em memória, repetição sem timer pendente, 360×640), `build_mode_test.dart` 19 (ações por ícone em 44 dp, Girar/Tamanho, ±0,1 m/±15° salvos, grade/face snap/arrasto direto/360×640), `walk_world_test.dart` 12, `block_placement_test.dart` 4, `block_snap_test.dart` 10, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `notes_routes_ui_test.dart` 4, `door_flow_test.dart` 14 e `widget_test.dart` 41. Schema/backup/migração não foram alterados nem executados nesta rodada.
- C3.2a: `flutter analyze --no-pub` limpo (0 issues); `git diff --check` limpo; testes em partes verdes: `walk_mode_test.dart` 10 (quatro setas + sensibilidade em 44 dp, ausência do cluster extra, fundo translúcido, movimento/strafe/recuo sem alterar yaw, sensibilidade em memória, repetição sem timer pendente, 360×640 sem overflow), `build_mode_test.dart` 19, `walk_world_test.dart` 12, `block_placement_test.dart` 4, `block_snap_test.dart` 10, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `notes_routes_ui_test.dart` 4, `door_flow_test.dart` 14 e `widget_test.dart` 41. Schema/backup/migração não foram alterados nem executados nesta rodada.
- C3.3: `flutter analyze --no-pub` limpo (`No issues found!`, 74.1s); `git diff --check` limpo; testes em partes verdes: `database_v17_migration_test.dart` 1, migrações v7–v16 13, `database_*`/estruturas/S9 restantes 21, `image_uv_adjustment_test.dart` 6, `image_uv_persistence_test.dart` 3, `image_uv_ui_test.dart` 2, `backup_service_test.dart` 11, `import_service_test.dart` 40, `notes_routes_test.dart` 6, `world_backup_test.dart` 3, `room_screen_test.dart` 18, `build_mode_test.dart` 19, `walk_mode_test.dart` 10, `walk_world_test.dart` 12, `block_placement_test.dart` 4, `block_snap_test.dart` 10, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `notes_routes_ui_test.dart` 4, `door_flow_test.dart` 14 e `widget_test.dart` 41. A primeira execução das migrações antigas falhou porque fixtures mínimas não têm `scene_parts`; `_addImageAdjustmentColumns` passou a verificar a existência da tabela antes do `ALTER TABLE`, e as migrações foram reexecutadas verdes. Aparelho físico e CI não conferidos.
- C3.6a: `flutter analyze --no-pub` limpo (`No issues found!`, 68.4s); `git diff --check` limpo; testes em partes verdes (5 arquivos, 79 testes): `start_graph_screen_test.dart` 7 (360×640, incluindo rótulos e zoom baixo), `world_hub_test.dart` 2, `build_mode_test.dart` + `walk_mode_test.dart` 29 e `widget_test.dart` 41; a suíte completa em processo único não foi executada no Termux. Aparelho físico e CI não conferidos.
- C3.6: `flutter analyze --no-pub` limpo (`No issues found!`, 80.5s); `git diff --check` limpo; testes em partes verdes (10 arquivos, 93 testes): `start_graph_screen_test.dart` 6 (360×640), lote `world_hub_test`/`world_folder_test`/`widget_test` 48, lote `notes_routes_ui_test`/`surface_layers_ui_test`/`custom_prefabs_test` 8 e lote `image_uv_ui_test`/`build_mode_test`/`walk_mode_test` 31; a suíte completa em processo único não foi executada no Termux. Aparelho físico e CI não conferidos.
- C3.5: `flutter analyze --no-pub` limpo (`No issues found!`, 81.8s); `git diff --check` limpo; testes em partes verdes (32 arquivos, 209 testes): `database_v19_migration_test.dart` 1, lote banco/migrações/backup/importação/mundos/notas/prefabs 101, `surface_layers_test.dart` 5, `surface_layers_ui_test.dart` 3 (editor 360×640, bake em `RoomScreen`, bake/undo/redo em `StructureScreen`), lote prefabs/UV/sala 30, construção/andar 29 e `widget_test.dart` 41; a suíte completa em processo único não foi executada no Termux. Aparelho físico e CI não conferidos.
- C3.4: `flutter analyze --no-pub` limpo (`No issues found!`); `git diff --check` limpo; testes em partes verdes (52 arquivos, 362 testes): `database_v18_migration_test.dart` 1, `custom_prefabs_backup_test.dart` 4, `custom_prefabs_test.dart` 1 (360×640), lote de backup/importação/UV 68, migrações e banco 31, geometria/colocação/prefabs 101, UI de construção/UV/notas 25, portas/andar 41 e restantes 91; a suíte completa em processo único não foi executada no Termux. Aparelho físico e CI não conferidos.
- Passo B: `flutter analyze --no-pub` limpo (`No issues found!`, 102.7s); `git diff --check` limpo; `dart format` aplicado aos arquivos alterados; testes em partes verdes: `database_v15_migration_test.dart` 1, `world_folder_test.dart` 5, `world_backup_test.dart` 3, `world_hub_test.dart` 2 (360×640), `import_service_test.dart` 40, `backup_service_test.dart` 11, `database_s9_test.dart` 5, migrações v7–v15 12, `database_test.dart` 8, `database_structures_test.dart` 7, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `door_flow_test.dart` 14, `build_mode_test.dart` 13, `walk_mode_test.dart` 7, `portal_environment_test.dart` 4, `room_screen_test.dart` 18 e `widget_test.dart` 41.
- S9.1: `flutter analyze --no-pub` limpo; testes verdes em `room_cutouts_test.dart` (6), `room_objects_test.dart` (6), `room_screen_test.dart` (18), `database_s9_test.dart`, `database_v11_migration_test.dart`, `import_service_test.dart` e `backup_service_test.dart`.
- Não validado no aparelho físico após S8.5/S8.5.1/S9.1/S9.1.1/S9.2/S9.3.1/S9.3.2/S9.3.2.1/S9.3.3/S9.4: acento ciano, gaveta recolhível, chip, campo "Prof.", ordem de desenho em ângulos baixos, cards de formas, mapa de estruturas, hit-test de face, marcador Loci, pinos/cartão/revisão, billboard, no modo Andar céu/chão/grade, colisão, deslizamento e repetição do passo, no S9.3.2 o marcador de porta, o fade e o alinhamento da entrada/saída, no S9.3.2.1 o scrim de entrada, o tempo real do pré-carregamento e a legibilidade do contorno interno da porta, no S9.3.3 a restauração da pose de Andar ao reabrir a estrutura e o ganho real de desempenho com muitos blocos, no S9.4 a altura/arrasto das gavetas e a rolagem do carrossel, no S10.1 o botão Prefab, a folha de prefabs e os blocos inseridos no renderer (não medidos), no S10.2 a seção Vínculo, o dropdown de alvo, o botão Abrir vínculo/Entrar e a navegação para estrutura aninhada com retorno preservando câmera/seleção/pose, e no Passo B o seletor/gerenciamento de mundos, o navegador de pastas, os filtros Favoritos/Recentes, as folhas de mover/favoritar e os diálogos de criação/exclusão; e no Passo C o Grimório, o editor com links/backlinks, a busca global, o percurso numerado e o Mapa-múndi em grafo com notas/pendentes; no C3.1 a grade ajustável, a régua/medidas e o arrasto direto com snap, cancelamento multitoque, desfazer/refazer e Enquadrar em tela real, e no C3.2 o gamepad/D-pad, a sensação de sensibilidade, a repetição ao segurar, as ações Girar/Tamanho e o formulário compacto em tela real, e no C3.2a o D-pad translúcido e o micro-toggle de sensibilidade sem cluster extra em tela real, e no C3.3 o ajuste de imagem/UV na face e em formas em tela real, e no C3.4 a folha de prefabs customizados, salvar seleção/estrutura, renomear/excluir com confirmação, inserção/undo/redo e alvos de 44 dp em tela real, e no C3.5 o editor de camadas, a sobreposição visual em faces/blocos, a fusão PNG e o undo/redo em tela real, e no C3.6 o Start Graph, o pan/zoom, o mini-cartão, o foco de conexões, o CTA e os atalhos em tela real, e no C3.6a o canvas sem moldura, a malha neural, os rótulos, o resumo e a fluidez em tela real. Validação visual do S10.2, do Passo B, do Passo C, do C3.1, do C3.2, do C3.2a, do C3.3, do C3.4, do C3.5, do C3.6 e do C3.6a ainda pendente; CI dos pushes não conferido.

## Notas Anteriores (histórico do Ciclo 01)

- Registro histórico: colisão básica, portais e exportação/importação em JSON; estados atuais estão nas seções acima.
- Itens antigos do teste do quarto não devem ser lidos como pendências atuais.

## Relatórios Relacionados

- `docs/reports/ciclo-02/32-s8-3-formas.md`
- `docs/reports/ciclo-02/33-s8-4-modo-construir.md`
- `docs/reports/ciclo-02/34-s8-5-interface-construcao.md`
- `docs/reports/ciclo-02/35-ci-cmake-3-22-1.md`
- `docs/reports/ciclo-02/36-doc-estado-s8-5-ci.md`
- `docs/reports/ciclo-02/37-refino-ui-s8-5.md`
- `docs/reports/ciclo-02/38-s8-5-1-ordem-de-desenho-e-gaveta.md`
- `docs/reports/ciclo-02/39-s9-1-recortes-na-sala.md`
- `docs/reports/ciclo-02/40-s9-1-1-refinos-recortes.md`
- `docs/reports/ciclo-02/41-s9-2-explorar-memoria.md`
- `docs/reports/ciclo-02/42-s9-2-1-revisar-e-ideia.md`
- `docs/reports/ciclo-02/43-s9-3-1-terreno-e-andar-por-fora.md`
- `docs/reports/ciclo-02/44-s9-3-2-entrada-porta.md`
- `docs/reports/ciclo-02/45-s9-3-2-1-porta-por-dentro-e-refinos.md`
- `docs/reports/ciclo-02/46-s9-3-3-pose-e-desempenho.md`
- `docs/reports/ciclo-02/47-s9-4-gavetas-e-carrossel.md`
- `docs/reports/ciclo-02/48-prefabs-e-aninhamento.md`
- `docs/reports/ciclo-02/49-s10-2-aninhamento.md`
- `docs/reports/ciclo-02/50-passo-b.md`
- `docs/reports/ciclo-02/51-passo-c.md`
- `docs/reports/ciclo-03/52-c3-1-ergonomia-construir.md`
- `docs/reports/ciclo-03/53-c3-2-controles-ui-construir.md`
- `docs/reports/ciclo-03/54-c3-2a-refino-controle-andar.md`
- `docs/reports/ciclo-03/55-c3-3-ajuste-uv-formas.md`
- `docs/reports/ciclo-03/56-c3-4-prefabs-criaveis.md`

---

**Próximo passo:** validar S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6 e C3.6a em aparelho físico e conferir CI dos pushes; depois seguir para peças criáveis pelo usuário e espaço sem limites.
