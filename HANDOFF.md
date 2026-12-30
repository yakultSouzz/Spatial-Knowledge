# HANDOFF - Spatial Knowledge

**Data:** 2026-12-30
**Ciclo:** 02/C3 (S8.1 a S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6, C3.6a e C3.6b entregues) — CI dos pushes da S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6, C3.6a e C3.6b a confirmar

## Visão Geral do Projeto

- **Objetivo:** app Flutter para criar, visualizar e navegar ambientes 3D interativos no dispositivo, com foco em uma ferramenta de construção de "salas" para assistir vídeos, representar ambientes reais e criar espaços lúdicos.
- **Plataforma:** Android (com suporte multiplataforma via Flutter).

## Status Atual

- **Fase:** 10 em andamento (Ciclo 02/C3); S10.1, S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6, C3.6a e C3.6b concluídos; próximo marco: peças criáveis pelo usuário e espaço sem limites.
- **Schema:** SQLite v20 (`surface_layers` para camadas de colagem, `custom_prefabs`, `notes`, `routes`, `route_stops`, além de `worlds`/`folders`, `world_id`/`folder_id`/`favorite`/`last_opened_at` em `scenes`/`structures`, `structure_blocks.door_face`, `link_kind`, `linked_structure_id`, `object_memories`, `room_objects.billboard` e ajuste de imagem/UV em `scene_parts`/`structure_blocks`).
- **Backup:** `.zip` v16 com imagens de objetos/memórias/camadas, `worlds`/`folders`, campos de organização em `scenes`/`structures`, `structureBlocks.door_face`, `link_kind`, `linked_structure_id`, `notes`, `routes`, `routeStops`, `customPrefabs`, `surfaceLayers` e ajustes de imagem/UV em peças/blocos/prefabs; importação compatível com v1–v16 (v17+ rejeitada), com legados v1–v11 caindo em “Meu mundo”, listas antigas de notas/rotas/prefabs/camadas vazias e sanitização v13/v14/v15/v16 com avisos.
- **CI:** `.github/workflows/build_apk.yml` estabilizado com CMake 3.22.1 (run `#88` verde em `7cb2fcb`); S10.1 (`9718720`) informada como CI verde e validada em aparelho físico; CI dos pushes da S10.2, do Passo B, do Passo C, do C3.1, do C3.2, do C3.2a, do C3.3, do C3.4, do C3.5, do C3.6, do C3.6a e do C3.6b a confirmar (`gh` sem login — não conferido).
- **Análise:** `flutter analyze --no-pub` limpo (0 issues); `git diff --check` limpo; testes do C3.6b em partes verdes (5 arquivos, 82 testes): `start_graph_screen_test.dart` 10 (360×640, incluindo zoom in/out/reset, rotação/profundidade e rótulos), `world_hub_test.dart` 2, `build_mode_test.dart` 19, `walk_mode_test.dart` 10 e `widget_test.dart` 41; a suíte completa em processo único não foi executada no Termux. Testes do C3.6a em partes verdes (5 arquivos, 79 testes): `start_graph_screen_test.dart` 7 (360×640, incluindo rótulos e zoom baixo), `world_hub_test.dart` 2, `build_mode_test.dart` + `walk_mode_test.dart` 29 e `widget_test.dart` 41; a suíte completa em processo único não foi executada no Termux. Testes do C3.6 em partes verdes (10 arquivos, 93 testes): `start_graph_screen_test.dart` 6 (360×640), lote `world_hub_test`/`world_folder_test`/`widget_test` 48, lote `notes_routes_ui_test`/`surface_layers_ui_test`/`custom_prefabs_test` 8 e lote `image_uv_ui_test`/`build_mode_test`/`walk_mode_test` 31; a suíte completa em processo único não foi executada no Termux. Testes do C3.5 em partes verdes (32 arquivos, 209 testes): `database_v19_migration_test.dart` 1, lote banco/migrações/backup/importação/mundos/notas/prefabs 101, `surface_layers_test.dart` 5, `surface_layers_ui_test.dart` 3, lote prefabs/UV/sala 30, construção/andar 29 e `widget_test.dart` 41; a suíte completa em processo único não foi executada no Termux. Testes do C3.4 em partes verdes (52 arquivos, 362 testes): `database_v18_migration_test.dart` 1, `custom_prefabs_backup_test.dart` 4, `custom_prefabs_test.dart` 1 (360×640), lote de backup/importação/UV 68, migrações e banco 31, geometria/colocação/prefabs 101, UI de construção/UV/notas 25, portas/andar 41 e restantes 91; a suíte completa em processo único não foi executada no Termux. Testes do C3.3 em partes verdes: `database_v17_migration_test.dart` 1, migrações v7–v16 13, `database_*`/estruturas/S9 restantes 21, `image_uv_adjustment_test.dart` 6, `image_uv_persistence_test.dart` 3, `image_uv_ui_test.dart` 2, `backup_service_test.dart` 11, `import_service_test.dart` 40, `notes_routes_test.dart` 6, `world_backup_test.dart` 3, `room_screen_test.dart` 18, `build_mode_test.dart` 19, `walk_mode_test.dart` 10, `walk_world_test.dart` 12, `block_placement_test.dart` 4, `block_snap_test.dart` 10, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `notes_routes_ui_test.dart` 4, `door_flow_test.dart` 14 e `widget_test.dart` 41. Uma primeira execução das migrações antigas falhou em fixtures sem `scene_parts`; a migração passou a verificar a existência da tabela e foi reexecutada verde. Testes do C3.2a em partes verdes: `walk_mode_test.dart` 10 (quatro setas + sensibilidade em 44 dp, ausência do cluster extra, fundo translúcido, movimento/strafe/recuo sem alterar yaw, sensibilidade em memória, repetição sem timer pendente, 360×640 sem overflow), `build_mode_test.dart` 19 (ações por ícone em 44 dp, Girar/Tamanho, ±0,1 m/±15° salvos, grade/face snap/arrasto direto/360×640), `walk_world_test.dart` 12, `block_placement_test.dart` 4, `block_snap_test.dart` 10, `nested_structure_test.dart` 2, `prefabs_test.dart` 6, `notes_routes_ui_test.dart` 4, `door_flow_test.dart` 14 e `widget_test.dart` 41.
- **Pendência crítica:** validação visual real no aparelho da S8.5/S8.5.1/S9.1/S9.1.1/S9.2/S9.3.1/S9.3.2/S9.3.2.1/S9.3.3/S9.4/S10.1 (itens já listados), da S10.2 (seção Vínculo, dropdown de alvo, botão Abrir vínculo/Entrar e navegação para estrutura aninhada com retorno preservando câmera/seleção/pose), do Passo B (mundos/pastas/filtros/mover/favoritar), do Passo C (Grimório, links/backlinks, busca global, percurso numerado e Mapa-múndi em grafo), do C3.1 (grade ajustável, régua/medidas e arrasto direto com snap, cancelamento multitoque, desfazer/refazer e Enquadrar em tela real) e do C3.2 (gamepad/D-pad, sensibilidade em memória, repetição ao segurar sem timer pendente, ações Girar/Tamanho e formulário compacto em tela real) e do C3.2a (D-pad translúcido só com as quatro setas e micro-toggle de sensibilidade, sem cluster `△/○/✕`/giro/reset, em tela real) do C3.3 (ajuste de imagem/UV na face e em formas, folha compacta, passos/limites e renderização em tela real), do C3.4 (folha de prefabs customizados, salvar seleção/estrutura, renomear/excluir com confirmação, inserção/undo/redo e alvos de 44 dp em tela real), do C3.5 (editor de camadas, sobreposição visual em faces/blocos, fusão PNG com fallback e undo/redo em tela real), do C3.6 (Start Graph, pan/zoom, mini-cartão, foco de conexões, CTA e atalhos em tela real), do C3.6a (canvas sem moldura, malha neural, rótulos, resumo e fluidez em tela real) e do C3.6b (cérebro pseudo-3D, rotação por arrasto, profundidade/atenuação, controles de zoom/dispersão radial e micro-marcadores em tela real). CI dos pushes da S10.2, do Passo B, do Passo C, do C3.1, do C3.2, do C3.2a, do C3.3, do C3.4, do C3.5, do C3.6, do C3.6a e do C3.6b a confirmar (`gh` sem login — não verificado).
- **Aviso não-bloqueante:** KGP/`share_plus` (`WARNING`); não impede build nem testes.

## Mudança de Direção (histórico)

- Decisão anterior de abandonar o login e focar no aplicativo Android sem autenticação; mantida.
- Ambiente de desenvolvimento validado em Termux/PRoot aarch64; não mover o repositório para dentro do proot-distro.

## Arquitetura Atual

- **Gerenciamento de estado:** Riverpod.
- **Renderização 3D:** Flutter/Skia Canvas customizado, com hover/hit-test, seleção, arraste, rotação e ordem de desenho por face/triângulo (`draw_order.dart`) sobre a interface `ViewCamera`; `OrbitCamera` (órbita) e `WalkCamera` (primeira pessoa, S9.3.1) compartilham projeção, hit-test e ordenação.
- **Persistência:** SQLite (`sqflite`) com migrações — schema v20.
- **Backup:** `.zip` v16 com imagens, importação v1–v16 (v17+ rejeitada).
- **Tela inicial (C3.6/C3.6a/C3.6b):** `StartGraphScreen` em `lib/main.dart` carrega ambientes/estruturas/notas/portais/blocos em `Future.wait`, desenha grafo orbital de borda a borda sobre fundo com glow/vinheta, cérebro lateral rico em camadas Z, conexões curvas 3D, nós com halo/cores ouro-ciano-violeta e profundidade, yaw/pitch por arrasto, pinça/pan, controles `start_graph_zoom_in/out/reset` (44 dp) com dispersão radial, rótulos completos só em seleção/foco/zoom maior e micro-marcadores nos demais, resumo compacto acima do CTA `ENTRAR / START` e atalhos Hub/Mapa Livre; sem schema/backup/dependências novos.
- **Mundos e pastas (Passo B):** schema v16 aditivo com `worlds` e `folders` aninhadas; `scenes`/`structures` ganham `world_id`/`folder_id`/`favorite`/`last_opened_at`; migração v15→v16 cria “Meu mundo” e preserva dados; excluir pasta move subpastas/itens ao pai e excluir mundo exige vazio (nunca o último); backup v12 e importação v1–v12 sanitizam pastas órfãs/ciclos/referências com aviso; UI do hub ganha seletor de mundo (`world_selector`), gerenciador (`world_manager_sheet`), navegador de pastas (`folder_browser_sheet`), filtros `Todos`/`Favoritos`/`Recentes`, mover/favoritar itens e diálogos de mundo/pasta.
- **Notas, busca, grafo e percurso (Passo C):** schema v17 aditivo com `notes`, `routes` e `route_stops`; notas por mundo/pasta com links `[[Título]]` derivados, backlinks/pendentes e favorito; Grimório e editor de notas no hub; busca global por notas/lugares/estruturas/objetos/recortes/memórias; Mapa-múndi em grafo com nós de notas e links/pendentes; percursos numerados por mundo com paradas de cena/estrutura/memória de objeto, reordenação, próximo/anterior e abertura; backup v13/importação v1–v13 sanitiza notas/rotas e limpa paradas órfãs com aviso; exclusões removem paradas em transação e pasta reparenta notas.
- **Estruturas:** peças empilháveis, vista externa orbital, formas box/cylinder/cone/sphere/plane e mapa de estruturas read-only; **S9.3.1** acrescenta modo Andar por fora com chão plano/infinito em grade alinhada, `WalkWorld` (colisão círculo-OBB com deslizamento; só base < 2,0 m bloqueia; blocos acima passam por baixo), culling a 300 m e alternador Órbita | Andar; **S9.3.2** marca porta em uma face do bloco, desenha contorno dourado na vista externa, mostra `Entrar` perto da porta, faz fade até `RoomScreen` na entrada correspondente e retorna por `Sair` à pose externa; **S9.3.2.1** refina título/barras/carregamento, pré-carrega a sala com teto de 1,5 s e scrim `structure_door_scrim`, e desenha a porta por dentro com `Sair` flutuante a ≤1,5 m (sem schema/backup novos); **S9.3.3** restaura/grava a pose de Andar em `WalkPoseSession` (memória/sessão, sem banco) e otimiza culling, grade e ordem de desenho sem mudar o comportamento; **S9.4** compacta a gaveta de construção (176 dp aberta/80 dp recolhida) e transforma os ambientes do hub em carrossel horizontal; **S10.1** adiciona catálogo puro de 5 prefabs (Casa simples, Torre, Portal / Arco, Ponte / Passarela, Planeta com anel) e botão `drawer_prefab_button` na gaveta com folha `prefab_sheet` inserindo blocos comuns em ponto livre, sem schema/backup novos; **S10.2** adiciona vínculo a estrutura/planeta/portal em `structure_blocks` (`link_kind`/`linked_structure_id`, schema v15/backup v11), limpeza de vínculos ao excluir a estrutura-alvo e navegação para a estrutura aninhada via `structure_open_link_button`.
- **Sala:** recortes PNG da galeria e objetos soltos (S9.1/S9.1.1, schema v12/backup v8); **S9.2** acrescenta memória por recorte (`object_memories`, `image_path` própria, tags, revisão), número Loci estável por ambiente, billboard e modo Explorar com pinos/cartão/editor (schema v13/backup v9).
- **Aninhamento S10.2:** `StructureBlock` tem `linkKind`/`linkedStructureId`; exclusão de estrutura limpa vínculos que apontavam para ela; importação v1–v11 aceita e sanitiza vínculos inválidos com aviso; formulário de forma decorativa tem `block_link_kind_selector`/`block_link_target_selector`; folha do bloco abre o alvo com `structure_open_link_button` (44 dp, “Entrar” para portal) e a volta preserva estado da origem.
- **Interface:** Modo Construir/Gaveta recolhível por arrasto, chip de dica único, cards de formas, acento ciano `#00BCD4`, pad de movimento e ações de duplicar/mover/desfazer. A câmera reenquadra sozinha ao mudar a área visível só enquanto o usuário não a moveu manualmente. Em S9.3.1, Andar usa barra Passo ◀/▶ (repetição ao segurar), Reposicionar, arraste yaw/pitch e a mesma folha de bloco com “Entrar”. Em S9.3.2, o seletor de porta fica no formulário de andar, `Entrar` aparece ao se aproximar e `Sair` existe só na sala aberta por porta. Em S9.3.2.1, o título da sala usa `FittedBox(scaleDown)`, `Sair` é ícone com tooltip, a barra de comandos fica compacta/rolável, o carregamento usa barra fina, a sala pré-carrega antes do push e a porta é visível por dentro com botão flutuante de saída por proximidade. Em S9.3.3, a pose de Andar é restaurada ao reabrir a estrutura e salva a cada passo/arraste/Reposicionar/porta, sem persistir entre execuções do app. Em S9.4, a gaveta de construção fica compacta (176/80 dp), a gaveta de recortes recolhe por arrasto (220/46 dp) mantendo os controles secundários visíveis e o hub mostra ambientes em carrossel horizontal (`scene_carousel`). Em S10.1, o botão `drawer_prefab_button` (44 dp) fica ao lado de Adicionar sem aumentar a gaveta e abre a folha de prefabs, que insere o conjunto como blocos decorativos comuns com desfazer/refazer em lote. Em S10.2, o formulário de forma decorativa tem `block_link_kind_selector` (Nenhum/Estrutura/Planeta/Portal) e `block_link_target_selector`, e a folha do bloco abre o alvo com `structure_open_link_button` (44 dp, “Entrar” para portal), preservando câmera, seleção e pose de Andar ao voltar. Em C3.1, o modo Construir ganha grade em memória (0,25/0,5/1,0 m, padrão 0,5 m) no mover por passo e no snap do arrasto direto (encaixe por face continua em 0,5 m), régua compacta `structure_measure_ruler` com `L × P × A`/posição/deslocamento e `build_direct_drag_toggle` para arrastar o bloco selecionado na vista com snap, bloqueio de sobreposição, cancelamento multitoque para órbita, desfazer/refazer (máx. 30) e Enquadrar; estado só em memória, sem schema/backup/dependências novos. Em C3.2, Andar ganha D-pad compacto à esquerda (frente/trás/strafe), ações à direita (girar/avançar/reposicionar), arraste para olhar e `structure_walk_sensitivity` em memória; Construir ganha ações por ícone (`Mover`, `Girar`, `Tamanho`, `Grade`, `Arrastar`, `Prefab`), cartão compacto e atalhos ±0,1 m/±0,5 m/±15° no formulário. Em C3.2a, a barra de Andar fica com 140 dp e só o D-pad translúcido de quatro setas (44 dp) mais o micro-toggle `structure_walk_sensitivity` (44 dp), removendo o cluster `△/○/✕`/giro/reset e mantendo o arraste para olhar e a sensibilidade em memória. Em C3.3, peças e formas ganham ajuste de imagem/UV (`cover`/`contain`/`stretch`/`tile`, offset, escala e rotação) persistido em schema v18/backup v14, com folha `dress_uv_sheet` na face, formulário de forma com os mesmos controles, renderização via `face_texture.dart` e sanitização de importação com aviso. Em C3.5, camadas de colagem (`surface_layers`) podem ser empilhadas, reordenadas, ocultadas, duplicadas, ajustadas (posição/escala/rotação/opacidade/recorte) e fundidas em PNG na textura da peça ou do bloco, com overlays em sala/vista externa e undo/redo no bloco. Em C3.6, o app abre no Start Graph orbital com nós de estruturas/ambientes/notas, arestas de portais/vínculos/links, pan/zoom, mini-cartão com foco de conexões, CTA `ENTRAR / START` e atalhos para Hub/Mapa Livre. Em C3.6a, o grafo perde a moldura de card, ganha malha neural lateral/halo/órbitas decorativas, conexões curvas, nós com glow e rótulos em pílula (ocultos em zoom baixo exceto selecionado/focado), resumo compacto acima do CTA e cabeçalho discreto. Em C3.6b, a projeção passa a reaproveitar `OrbitCamera`/`Vec3` do projeto, com yaw/pitch por arrasto, profundidade Z em nós/filamentos/camadas do cérebro, ordenação por profundidade com atenuação atmosférica, controles discretos de expandir/diminuir/reset com dispersão radial e rótulos completos apenas em seleção/foco/zoom maior (micro-marcadores nos demais). Em C3.4, prefabs customizados (`custom_prefabs`, schema v19/backup v15) podem ser salvos a partir de um bloco selecionado ou da estrutura, renomeados, excluídos com confirmação e inseridos como blocos comuns com snap/sobreposição/undo-redo e UV preservado.
- **Portais:** `targetSceneId` em portais e peças de cena.

## Base de Conhecimento (carregada anteriormente)

- Documentação técnica e exemplos de código sobre: Flutter, Dart, Riverpod, SQLite/sqflite, Canvas/Skia, animações, gestos, renderização 3D e padrões de arquitetura.
- Fluxos de dados e estado, gerenciamento de memória e otimização de performance.
- Estratégias de teste com `flutter_test` e widgets de teste.
- PRs anteriores revisados para compreensão de padrões de código e evolução do projeto.

## Conjunto de Ferramentas (disponível anteriormente)

- Flutter SDK: `"$HOME/flutter/bin/flutter"`.
- Git e GitHub Actions para CI/CD.
- Termux/PRoot aarch64 como ambiente de shell; `flutter analyze --no-pub`, testes e build Android já executados.

## Diretrizes de Desenvolvimento

- Seguir padrões de código e estilo do projeto; não introduzir novas bibliotecas sem necessidade.
- Fazer alterações pequenas e incrementais, com testes e validação frequente.
- Validar cada mudança com `git diff --check` e `"$HOME/flutter/bin/flutter" analyze --no-pub` quando aplicável.
- Evitar `pkill`, não mover o repositório para dentro do proot-distro e não expor segredos/keystore.
- Não commitar alterações sem autorização explícita do usuário.

## Estado Anterior (histórico — Ciclo 01)

### Debug e Funcionalidades Básicas

- Debug switch implementado via `ref.watch(debugProvider)`.
- Contador de FPS exibido junto ao switch de debug.
- Garrafas e cadeira adicionadas ao ambiente, com hit-test para fechar menus.
- Sistema de colisão implementado (paredes, limites e mobiliário).
- Melhorias de parallax e perspectiva aplicadas.
- Estrutura do projeto reorganizada.

### Portais e Ambientes

- Portais implementados para transição entre ambientes, com navegação por node.
- Nós de portais e lógica de posicionamento/rotação ajustados.
- Sistema de grid para layouts e ajustes de escala.

### Interface e Editor

- Janelas adicionadas às paredes.
- Sistema de seleção de paredes e objetos implementado.
- Movimentação de paredes implementada com snapped 1.0 e teclas WASD.
- Sistema de Salvar e Carregar implementado via JSON (histórico; estado atual é backup `.zip` v7).
- Exportação/importação de backup migrada para `.zip` com imagens.

## Próximos Passos

1. Validar S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6, C3.6a e C3.6b em aparelho físico (incluindo o Start Graph pseudo-3D: rotação, profundidade, controles de zoom/dispersão radial, rótulos e fluidez, além dos itens anteriores) e conferir CI dos pushes.
2. Seguir para o próximo marco aprovado: peças criáveis pelo usuário e espaço sem limites, sem misturar escopos.
3. Manter a validação em aparelho e CI como pendências até evidência real.
4. Continuar atualizando `PROJECT_STATUS.md`, `ARCHITECTURE.md`, `ROADMAP.md`, `HANDOFF.md` e relatórios após cada marco.

## Instruções para Próximo CTO/PM

- Antes de retomar código, ler `PROJECT_STATUS.md`, `HANDOFF.md`, `ARCHITECTURE.md`, `ROADMAP.md` e reports 32–58b.
- Confirmar o estado com `git log --oneline -5`, `git status -sb` limpo e relatório mais recente; S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6, C3.6a e C3.6b já estão entregues e o próximo marco são peças criáveis pelo usuário e espaço sem limites.
- Validar S10.2, Passo B, Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6, C3.6a e C3.6b (e as entregas anteriores ainda não verificadas) no aparelho antes de declarar a fase totalmente fechada; CIs e testes widget não substituem essa verificação.
- Schema atual é v20/backup v16 (importação v1–v16, v17+ rejeitada); Passo C, C3.1, C3.2, C3.2a, C3.3, C3.4, C3.5, C3.6, C3.6a e C3.6b entregues; não alterar schema/backup além de v20/v16 sem aprovação Nível 2.
- Não reverter as correções de S8.5/CI; usar `git revert` se alguma mudança precisar ser desfeita.
- Não expor segredos/keystore e não executar `pkill` ou mover o projeto para dentro do proot-distro.

## Histórico Detalhado do Ciclo 01/02

- Consulte `docs/reports/ciclo-01/`, `docs/reports/ciclo-02/` e `docs/reports/ciclo-03/` para decisões e evidências anteriores.
- Reports atuais: `32-s8-3-formas.md` a `51-passo-c.md`, em `docs/reports/ciclo-02/`, e `52-c3-1-ergonomia-construir.md`, `53-c3-2-controles-ui-construir.md`, `54-c3-2a-refino-controle-andar.md`, `55-c3-3-ajuste-uv-formas.md`, `56-c3-4-prefabs-criaveis.md`, `57-c3-5-camadas-fusao.md`, `58-c3-6-start-graph.md`, `58a-c3-6a-refino-start-graph.md` e `58b-c3-6b-start-graph-3d.md`, em `docs/reports/ciclo-03/`.
