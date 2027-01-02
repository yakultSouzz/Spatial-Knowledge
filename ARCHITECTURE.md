# ARCHITECTURE

## Modelo de dados (SQLite)

Schema atual: versão 20 (`database_helper.dart`, migrações em `onUpgrade`).

1. `scenes`
- `id` INTEGER PK AUTOINCREMENT
- `name` TEXT NOT NULL
- `image_path` TEXT NOT NULL
- `created_at` TEXT NOT NULL
- `is360` INTEGER DEFAULT 0 (legado preservado; não usado no fluxo atual)
- `type` TEXT DEFAULT 'image' (`image` = foto; `environment` = molde construído)
- `width`, `depth`, `height` REAL (medidas do molde; nulas em fotos)
- `vp_mode` INTEGER DEFAULT 0; `vp1_x`, `vp1_y`, `vp2_x`, `vp2_y`, `vp3_x`, `vp3_y`, `horizon_y`, `floor_y` REAL (guias de perspectiva normalizadas 0..1; nulas = defaults). `floor_y` não nulo = chão ligado; guarda o horizonte confirmado ao ligar o Chão no construtor.
- `world_id` INTEGER nulo (referência lógica a `worlds.id`; S16; nulo é normalizado para o mundo padrão em `insertScene`), `folder_id` INTEGER nulo (pasta dentro do mundo; nulo = raiz; sem FK), `favorite` INTEGER NOT NULL DEFAULT 0, `last_opened_at` TEXT nulo (ISO 8601 da última abertura).

2. `hotspots`
- `id` INTEGER PK AUTOINCREMENT
- `scene_id` INTEGER NOT NULL FK → `scenes(id)` ON DELETE CASCADE
- `x_coord` REAL NOT NULL
- `y_coord` REAL NOT NULL
- `type` TEXT NOT NULL
- `label` TEXT NOT NULL
- `targetSceneId` INTEGER (portal para outra cena)
- `customIconPath` TEXT
- `scale` REAL DEFAULT 1.0
- `rotation` REAL DEFAULT 0.0
- `zIndex` INTEGER DEFAULT 0
- `on_ground` INTEGER NOT NULL DEFAULT 0 (`1` = pousado no chão; novos hotspots nascem `0`; migração v7→v8 marca `1` nas cenas com `floor_y`)

3. `memories`
- `id` INTEGER PK AUTOINCREMENT
- `title` TEXT NOT NULL
- `content_markdown` TEXT NOT NULL (conteúdo do editor; no fluxo atual armazena JSON do Quill Delta)
- `created_at` TEXT NOT NULL
- `updated_at` TEXT NOT NULL

4. `associations`
- `hotspot_id` INTEGER NOT NULL FK → `hotspots(id)` ON DELETE CASCADE
- `memory_id` INTEGER NOT NULL FK → `memories(id)` ON DELETE CASCADE
- `relation_type` TEXT NOT NULL
- PK composta (`hotspot_id`, `memory_id`)

5. `scene_parts`
- `id` INTEGER PK AUTOINCREMENT
- `scene_id` INTEGER NOT NULL FK → `scenes(id)` ON DELETE CASCADE
- `part_type` TEXT NOT NULL (`piece_*` e `column`)
- `x`, `y`, `z`, `width`, `height`, `depth`, `rotation` REAL
- `color` INTEGER (ARGB)
- `image_path` TEXT (imagem da face `piece_*` no S7.1; nulo quando a peça está vazia)
- `memory_id` INTEGER FK → `memories(id)` ON DELETE SET NULL
- `target_scene_id` INTEGER (destino do portal da face; nulo = sem portal; **sem FK**)
- `offset_x`, `offset_y`, `scale`, `rotation_deg` REAL e `fit_mode` TEXT DEFAULT `'cover'` (ajuste de imagem/UV da face; C3.3)
- `z_order` INTEGER DEFAULT 0

6. `structures`
- `id` INTEGER PK AUTOINCREMENT
- `name` TEXT NOT NULL
- `kind` TEXT DEFAULT `'building'` (`building`, `city`, `planet`, `other`)
- `created_at`, `updated_at` TEXT NOT NULL
- `world_id` INTEGER nulo (referência lógica a `worlds.id`; S16; nulo é normalizado para o mundo padrão em `insertStructure`), `folder_id` INTEGER nulo (pasta dentro do mundo; nulo = raiz; sem FK), `favorite` INTEGER NOT NULL DEFAULT 0, `last_opened_at` TEXT nulo (ISO 8601).

7. `structure_blocks`
- `id` INTEGER PK AUTOINCREMENT
- `structure_id` INTEGER NOT NULL (**sem FK**; a exclusão é feita em transação)
- `scene_id` INTEGER nulo (**sem FK**; ambiente empilhado; pode ficar órfão)
- `shape` TEXT DEFAULT `'box'` (`box`, `cylinder`, `cone`, `sphere`, `plane`; formas decorativas em S8.3)
- `label` TEXT nulo (rótulo opcional do andar/forma)
- `pos_x`, `pos_y`, `pos_z` REAL DEFAULT 0 em metros
- `rot_y` REAL DEFAULT 0 em graus
- `size_w`, `size_d`, `size_h` REAL em metros
- `image_path` TEXT nulo (imagem da forma; ausente cai na cor do molde)
- `color` INTEGER nulo (ARGB da forma; ausente usa a cor do molde)
- `door_face` TEXT nulo (`north`, `east`, `south`, `west`; S9.3.2)
- `sort_order` INTEGER (ordem de baixo para cima)
- `link_kind` TEXT nulo (`structure`, `planet`, `portal`; S10.2)
- `linked_structure_id` INTEGER nulo (referência lógica a `structures.id`, sem FK; S10.2)
- `offset_x`, `offset_y`, `scale`, `rotation_deg` REAL e `fit_mode` TEXT DEFAULT `'cover'` (ajuste de imagem/UV da forma; C3.3)

Backup: versão 16. `scene_parts.image_path`, `structure_blocks.image_path`, `cutouts.image_path`, `room_objects.image_path`, `object_memories.image_path` e `surface_layers.image_path` entram no `.zip` (`saveImagesAndRewrite`/`restoreImagesAndRewrite`). O JSON exporta `scenes` (guias, `floor_y`, `world_id`, `folder_id`, `favorite`, `last_opened_at`), `hotspots` (com `on_ground`), `scene_parts` (com `target_scene_id`), `structures` (com `world_id`, `folder_id`, `favorite`, `last_opened_at`), `structureBlocks` (com `shape`, `image_path`, `color`, `door_face`, `link_kind` e `linked_structure_id`), `cutouts`, `roomObjects` (com `billboard`), `objectMemories`, `worlds`, `folders`, `notes`, `routes`, `routeStops`, `customPrefabs` e `surfaceLayers`, além das demais tabelas. Os blocos de `customPrefabs` ficam em `blocks_json` e imagens locais aninhadas também entram no `.zip`. A importação aceita v1–v16; v17+ é rejeitada com `Versão de backup incompatível`. Em v1–v4, `scene_parts.target_scene_id` ausente vira nulo; em v1–v5, `structures`/`structureBlocks` ausentes importam vazios; em v6, `image_path`/`color` ausentes viram nulos; em v1–v7, `cutouts`/`roomObjects` ausentes importam vazios; em v1–v8, `roomObjects.billboard` ausente vira `false` e `objectMemories` ausente importa vazio; em v1–v9, `structureBlocks.door_face` ausente vira nulo; em v1–v10, `structureBlocks.link_kind`/`linked_structure_id` ausentes viram nulos; em v1–v11, não há `worlds`/`folders`, então a importação cria "Meu mundo" e atribui a ele os lugares existentes, com `favorite = 0` e `last_opened_at` nulo; em v1–v12, `notes`/`routes`/`routeStops` ausentes importam vazios; em v1–v12, os cinco campos de ajuste de imagem ausentes recebem defaults seguros (`0`, `0`, `1`, `0`, `'cover'`). Em v12, listas ausentes de `worlds`/`folders` também geram o mundo padrão; pastas com mundo inexistente são ignoradas com aviso, `parent_id` órfão/outro mundo vira raiz com aviso e ciclos são quebrados com aviso; `world_id` inválido em ambiente/estrutura vai para o mundo padrão com aviso; `folder_id` inválido/outro mundo vira nulo com aviso; `favorite` deve ser 0/1 e `last_opened_at` deve ser ISO válido (inválidos rejeitam o arquivo). Em v13, mundo inválido de nota/rota vai para o mundo padrão e pasta inválida vira nula com aviso; paradas com rota ou destino inexistente são descartadas com aviso e `position` é recompactada por rota; `target_type` fora da allowlist, `position` negativa/repetida e tipos/datas inválidos rejeitam o arquivo. Em v13, `notes`/`routes`/`routeStops` são preservados; em v14, o backup inclui `offset_x`/`offset_y`/`scale`/`rotation_deg`/`fit_mode` de `scene_parts` e `structureBlocks`. Ajustes inválidos em v14 são sanitizados com aviso: offsets limitados a `-2..2`, escala limitada a `0.1..4` (`<= 0` vira `1.0`), rotação limitada a `-180..180` e `fit_mode` inválido vira `cover`; `door_face` inválido em qualquer versão vira nulo com aviso; `link_kind` inválido, ausente na dupla ou `linked_structure_id` apontando para estrutura inexistente limpa os dois campos com aviso, sem falhar. Se um destino ou ambiente não existir nas cenas do próprio arquivo, a importação grava nulo e adiciona aviso, sem falhar; `shape` desconhecido vira `'box'` com aviso; imagem de forma faltando no `.zip` limpa o campo com aviso; `kind` fora da allowlist é rejeitado. A exportação principal gera `.zip` com `backup.json` + `images/` e a importação aceita `.json` ou `.zip`. A migração v17→v18 é aditiva e verifica a existência da tabela antes de alterar `scene_parts`/`structure_blocks`; a migração v18→v19 cria `custom_prefabs` somente se a tabela ainda não existir; a migração v19→v20 cria `surface_layers` somente se a tabela ainda não existir. Em v15, `customPrefabs` é importado com sanitização: prefab sem blocos válidos é ignorado com aviso, categoria inválida vira `medium`, bloco com forma/tamanho/rotação inválidos é ajustado, imagem ausente/inválida é limpa e UV inválido usa defaults seguros, tudo com avisos no preview; em v1–v14 `customPrefabs` ausente importa vazio. Em v1–v15, `surfaceLayers` ausente importa vazio; em v16, camadas com alvo inexistente/tipo inválido, imagem inexistente, ordem/visibilidade/opacidade/crop/datas inválidos são sanitizadas ou descartadas com avisos no preview.

8. `custom_prefabs` (C3.4)
- `id` INTEGER PK AUTOINCREMENT
- `name` TEXT NOT NULL
- `category` TEXT NOT NULL DEFAULT `'medium'` (`small`, `medium`, `large`)
- `blocks_json` TEXT NOT NULL (lista JSON de blocos relativos, preservando `shape`, `label`, posição, rotação, tamanho, imagem, cor e ajuste de imagem/UV)
- `created_at`, `updated_at` TEXT NOT NULL

9. `cutouts` (S9.1)
- `id` INTEGER PK AUTOINCREMENT
- `name` TEXT NOT NULL
- `category` TEXT NOT NULL (`surface`, `architecture`, `prop`)
- `image_path` TEXT NOT NULL (imagem PNG pronta da galeria, copiada para documentos do app)
- `aspect` REAL NOT NULL (largura/altura da imagem)
- `created_at` TEXT NOT NULL

10. `room_objects` (S9.1)
- `id` INTEGER PK AUTOINCREMENT
- `environment_id` INTEGER NOT NULL (**sem FK**; apagado por `deleteScene`)
- `cutout_id` INTEGER NOT NULL (**sem FK**)
- `image_path` TEXT NOT NULL (cópia própria da imagem do recorte para a instância)
- `x`, `z` REAL (posição no chão em metros, relativa ao centro da sala)
- `y` REAL DEFAULT 0 (altura da base)
- `height_m` REAL (altura do quad; largura = `height_m * aspect`)
- `rotation_y_deg` REAL DEFAULT 0
- `layer` INTEGER DEFAULT 0 (desempate de ordem de desenho)
- `label` TEXT nulo
- `billboard` INTEGER NOT NULL DEFAULT 0 (`1` = encara a câmera no eixo vertical ao andar)
- `created_at` TEXT NOT NULL

11. `object_memories` (S9.2)
- `id` INTEGER PK AUTOINCREMENT
- `room_object_id` INTEGER NOT NULL UNIQUE (**sem FK**; apagado em transação com o recorte)
- `title` TEXT NOT NULL
- `body` TEXT DEFAULT ''
- `tags` TEXT DEFAULT '' (vírgulas; `tagList` limpa e ignora vazios)
- `image_path` TEXT nulo (imagem própria da memória em documentos do app)
- `locus_number` INTEGER NOT NULL (1..N por ambiente; máximo+1, nunca reaproveitado ou renumerado)
- `recall_ok` INTEGER DEFAULT 0; `recall_miss` INTEGER DEFAULT 0
- `last_reviewed_at` TEXT nulo
- `created_at`, `updated_at` TEXT NOT NULL

12. `worlds` (S16 — Passo B)
- `id` INTEGER PK AUTOINCREMENT
- `name` TEXT NOT NULL
- `created_at`, `updated_at` TEXT NOT NULL
- Excluir mundo só é permitido se ele não tiver pastas, ambientes nem estruturas; o último mundo nunca é excluído.

13. `folders` (S16 — Passo B)
- `id` INTEGER PK AUTOINCREMENT
- `world_id` INTEGER NOT NULL FK → `worlds(id)` ON DELETE CASCADE
- `parent_id` INTEGER nulo FK → `folders(id)` ON DELETE CASCADE (autorrelação; nulo = raiz do mundo)
- `name` TEXT NOT NULL
- `sort_order` INTEGER NOT NULL DEFAULT 0
- `created_at`, `updated_at` TEXT NOT NULL
- Índice `idx_folders_world_parent (world_id, parent_id)`; anticiclo é validado na aplicação (`wouldCreateFolderCycle`/`reparentFolder`).
- Excluir pasta move subpastas e itens para o pai/raiz antes de apagar a linha; nunca apaga ambientes, estruturas ou subpastas.

14. `surface_layers` (C3.5)
- `id` INTEGER PK AUTOINCREMENT
- `target_type` TEXT NOT NULL (`scene_part` ou `structure_block`)
- `target_id` INTEGER NOT NULL (referência lógica ao alvo, sem FK)
- `image_path` TEXT nulo (imagem PNG da camada)
- `z_order` INTEGER NOT NULL DEFAULT 0; `offset_x`, `offset_y` REAL DEFAULT 0; `scale` REAL DEFAULT 1; `rotation_deg` REAL DEFAULT 0; `opacity` REAL DEFAULT 1; `visible` INTEGER DEFAULT 1; `crop_rect_json` TEXT nulo (`[esq,topo,dir,base]` normalizado)
- `created_at` TEXT NOT NULL
- A migração v19→v20 cria a tabela somente se ainda não existir (`sqlite_master`); excluir peça/bloco remove as camadas do alvo.

## S8.4 — Modo Construir (encaixe)

- Geometria pura em `lib/geometry/block_snap.dart`: `BlockFace` (norte = −Z local, leste = +X local), normal em mundo por `rotY`, `BlockBounds` (caixa envolvente `sizeW×sizeH×sizeD`; `plane` usa espessura mínima 0,05 m), `snapNewBlock` (grade 0,5 m; lateral/topo/base; base abaixo de 0 devolve `null`), `overlapsAny` (SAT 2D em XZ para retângulos girados + intervalo em Y; encostar não conta, tolerância 1 mm) e `faceHitTest` (face frontal por `OrbitCamera`; formas curvas usam a caixa envolvente como proxy).
- `lib/geometry/block_placement.dart`: `planBlockPlacement`/`BuildActions.addSnappedBlock` retornam status (`placed`/`overlap`/`belowGround`) sem UI.
- `StructureScreen` (S8.4): modo Construir (`structure_build_toggle`) destaca face e abre `build_face_sheet` (andar/forma/mesmo tamanho) com snap; duplicar (`structure_duplicate_button`, tenta leste/norte/oeste/sul/topo), mover por passos de 0,5 m (`move_step_*`) e desfazer/refazer em memória (`structure_undo_button`/`structure_redo_button`, pilha máx. 30, limpa no dispose). Desfazer recria bloco com o mesmo `id` quando possível (insert com id); nunca apaga ambientes nem imagens.
- Limites: formas curvas encaixam pela caixa envolvente; blocos não "ligam" estruturalmente; desenho por ordem de bloco pode sobrepor errado em geometrias côncavas/entrelaçadas; toque real em aparelho não verificado aqui.
- Remoção automática de fundo de imagem: **descartada** pelo usuário (fora de escopo).

## S8.5 — Interface de construção

- `StructureScreen`: AppBar só com o título; pílula `structure_mode_switch` (`Construir` ciano / `Explorar` dourado), barra `structure_command_bar` (`+`, enquadrar, ⋮) e gaveta inferior `build_mode_drawer` com `Adicionar` ciano, cartão deslizante do bloco e `move_pad`. Chaves antigas migraram com os widgets: `structure_build_toggle`, `structure_add_button`, `structure_reset_camera`, `structure_view_toggle`, `move_step_*`, `structure_duplicate_selected_button`, `build_mode_hint`. Em S8.5.1 a gaveta pode recolher por arrasto e a dica passa a ser um chip no topo da cena.
- Formulário `structure_block_edit_sheet` em seções (`Identidade`, `Posição (m)`, `Tamanho (m) e giro`, `Aparência`); `shape_save_button` vira `FilledButton.icon` ciano com altura mínima 44 dp, preservando todos os campos/chaves.
- Paleta: `IsekaiColors.cyan`/`cyanDim` para modo Construir, ações, grade, contorno de seleção e highlight de face; dourado segue em título, Explorar, rótulos e avisos `[ ... ]`. Texto `IsekaiColors.background` sobre ciano/dourado tem contraste ≥ 4.5:1 (teste dedicado).
- `Structure3DView`: apenas pintura mudou — grade `cyanDim`, seleção/highlight ciano e `shouldRepaint` passa a observar `highlightedBlockId`/`highlightedFacePartType`. Geometria, hit-test, câmera e gestos intactos.
- `UniverseMapScreen`: lista estruturas como nós somente leitura (`map_structure_node_<id>`) em anel externo, com `IgnorePointer` (sem abrir/excluir/navegar); `Enquadrar lugares` passa a incluir esses nós quando existem. Ambientes/lugares e portais mantêm posições e comportamento anteriores.
- Limites: alvos de toque ≥ 44 dp; em S8.5 a gaveta tinha altura fixa; em S8.5.1 ela recolhe por arrasto, o viewport se ajusta e a câmera reenquadra automaticamente só enquanto o usuário não a moveu manualmente; sem schema, backup, dependência ou lógica de domínio nova.

## S8.5.1 — Ordem de desenho por face e refinos da gaveta

- **Causa do bug da figura sobreposta:** blocos `box` já eram ordenados por face, mas as formas decorativas (cilindro/cone/esfera/plano) eram um único item ordenado pela profundidade do centro do bloco. Em pitch baixo, o centro do cilindro apoiado fica mais longe da câmera que o centro da tampa da caixa, então o cilindro era pintado antes e a tampa o cobria.
- `lib/geometry/draw_order.dart` substitui a ordenação no painter: cada face de caixa e cada triângulo de forma é um primitivo com profundidade média dos vértices no espaço da câmera (`average view z`). Empates próximos usam desempate estável: bloco apoiado (posição e sobreposição horizontal compatíveis) desenha depois do bloco de baixo; o resto preserva a ordem de geração.
- `Structure3DView` agrupa triângulos consecutivos da mesma forma numa única chamada `_shape` (preserva `drawVertices`, UV, texturas, sombreamento, culling e recorte no plano próximo). Hit-test, seleção, grade ciano e folha do bloco não mudaram.
- **Gaveta:** `build_mode_drawer` ganha `drawer_handle`; arrastar para baixo recolhe para 80 dp (só alça + `drawer_add_button`), arrastar para cima volta aos 236 dp. Estado `_drawerCollapsed` fica só em memória; todas as chaves existentes foram preservadas (`move_pad`, `move_step_*`, `drawer_edit_selected_button`, `drawer_remove_selected_button`, `structure_duplicate_selected_button`, etc.).
- **Câmera:** `_cameraMovedManually` marca gestos do usuário. Mudanças de viewport (abrir/fechar/recolher a gaveta) chamam `fitTo` com a área visível acima da gaveta apenas se a câmera não foi movida; o botão `Enquadrar` (`structure_reset_camera`) reenquadra usando os limites atuais dos blocos e limpa a marca. `_prepare` também usa o viewport atual e reenquadra no reload enquanto não houver movimento manual.
- **Dica única:** as duas linhas soltas saíram da gaveta; `build_mode_hint` virou um chip sobre o topo da cena: `Toque numa face para construir` sem seleção e `Bloco selecionado • use o cruzeiro para mover` com bloco selecionado.
- **Formulário:** o label do campo `shape_size_d` passou de `Profundidade` para `Prof.` (plano usa `Prof. (ign.)`), sem truncar `Largura`, `Altura` e `Prof.` e preservando as keys.
- Limites: ordenação é painter's algorithm por primitivo (sem árvore espacial/BSP); custo cresce com triângulos de formas em cena; validação visual em aparelho físico permanece pendente; sem schema (v11), backup (v7), dependências ou lógica de domínio novas.

## S9.1 — Biblioteca de recortes e objetos soltos na sala

- Schema **v12** acrescenta `cutouts` e `room_objects` (sem FK; `deleteScene` remove os objetos do ambiente por código). Backup sobe para **v8**, com as imagens dos recortes e das instâncias no `.zip`; importação v1–v8 preenche listas ausentes com vazio.
- `lib/models/cutout.dart` e `lib/models/room_object.dart`: recorte pronto (nome, categoria `surface`/`architecture`/`prop`, `image_path`, `aspect`) e instância na sala (`x/z` no chão, `y`, `height_m`, rotação Y, `layer`, `label`, `image_path`).
- `lib/geometry/room_objects.dart` (puro): `roomSnapStep = 0,25 m`, `snapToGrid`, `clampRoomPosition`, `snapRoomPosition` (limites considerando largura girada), `roomObjectQuad`/`roomObjectQuadFrom`, `orderRoomObjects` (profundidade média + `layer` + id), `hitTestRoomObjects` (polígono projetado com recorte no plano próximo) e `RoomViewCamera` (mesma view/projeção do `RoomScreen`).
- `lib/screens/room_cutout_drawer.dart`: gaveta inferior `room_cutout_drawer` com alça `room_cutout_drawer_handle`, abas `room_cutout_tab_surface|architecture|prop|import`, importação `cutout_import_button`, itens `cutout_item_<id>` e estado vazio `[Importe um recorte para começar]`. A importação abre `cutout_import_dialog` com nome e categoria, copia a imagem com `FileService.saveImagePermanently` e não remove fundo automaticamente.
- `lib/screens/room_object_edit_sheet.dart`: folha `room_object_edit_sheet` com nome, altura, rotação, X/Z, camada, salvar, duplicar e excluir.
- `lib/screens/room_screen.dart`: carrega recortes/objetos e imagens, desenha os objetos na Planta (linha do quad, círculo e seleção ciano), arrasta com snap opcional (`room_snap_toggle`, ligado por padrão), edita/duplica/remove com desfazer (`room_undo_object_button`) e mantém as chaves antigas. No modo Andar desenha cada objeto com textura PNG (`drawVertices`/`ImageShader`, subdivisão 2×2, recorte no plano próximo), sombra elíptica no chão e ordem de `orderRoomObjects`; tocar num objeto abre `room_object_sheet` (nome, altura, camada e botão de memória do S9.2). Recortes ficam só no interior; `structure_3d_view.dart`/`StructureScreen` não mudaram.
- S9.1.1 (só interface): nome padrão vem do arquivo sem extensão (`suggestCutoutName`) ou `Recorte N`; gaveta mostra dica de colocação e abas compactas em 360 dp; Planta desenha pegada com miniatura, nome abreviado e área de toque mínima de 44 dp; folha de edição fixa as quatro ações no rodapé com formulário rolável e legenda da camada. Sem schema/backup/geometria novos.
- Limites: memória/âncoras de recorte chegaram no S9.2; sem remoção automática de fundo, sem warping; imagens e desempenho em aparelho físico não verificados; a câmera em primeira pessoa não tem pitch, então objetos muito próximos e baixos podem ficar fora do enquadramento vertical.

## S9.2 — Memória do recorte e modo Explorar

- Schema **v13** acrescenta `object_memories` (tabela separada de `memories`) e `room_objects.billboard`; backup sobe para **v9**. Excluir objeto, ambiente ou recorte remove/limpa a memória associada por transação/lógica própria; desfazer exclusão do objeto restaura objeto e memória; duplicar não copia memória.
- `lib/models/object_memory.dart` + CRUD em `database_helper.dart`: `nextLocusNumber` = máximo+1 no ambiente, sem reaproveitar/renumerar; `getRoomObjectsWithMemoriesForEnvironment` retorna objetos e memórias em uma única consulta SQL (`LEFT JOIN`) para manter o carregamento da sala no mesmo custo de rodadas dos testes.
- Geometria: `roomObjectQuadBillboard` em `lib/geometry/room_objects.dart` (quad horizontal em torno de X voltado à câmera no modelo, só no eixo vertical); `_objectQuadFor` usa billboard na ordem, desenho e hit-test. `lib/geometry/locus_pins.dart` projeta `LocusPin` acima do topo do quad (folga 0,08 m), retorna nulo atrás do plano próximo e acompanha billboard.
- `RoomScreen`: pílula `room_mode_switch` (`room_build_toggle`/`room_explore_toggle`) sobreposta no topo do `Expanded` (não consome altura nem quebra o touch slop dos testes de arraste). Em Explorar esconde ações da AppBar (`dress_mode_button`, Planta/Andar), controles inferiores e a gaveta; pan continua movendo a câmera; toque em pino `locus_pin_<id>` (alvo 44×48) abre `ObjectMemoryCard`; a Planta mostra marcador `room_object_locus_marker_<id>`.
- `lib/screens/object_memory_card.dart` + `lib/screens/object_memory_edit_sheet.dart`: cartão (título, corpo, tags, imagem, Loci, contadores, última revisão) com editar/revisar (`Lembrei`/`Esqueci` atualizam `recall_ok`/`recall_miss`/`last_reviewed_at`/`updated_at`) e editor com imagem própria, tags e exclusão. Controles de edição do objeto continuam só em Construir.
- `RoomScreen` ganhou `pickMemoryImage` para testes; `test/locus_pins_test.dart` e testes de banco/migração/importação/backup/cartão cobrem projeção, numeração, cascata, billboard, v13/v9, importação v8 sem memórias e revisão.
- Limites: posição dos pinos depende da câmera sem pitch (topo pode sair da tela em recortes muito altos próximos); `object_memories` não é `memories` de cena; S9.3.3 ainda não iniciado; validação visual em aparelho real permanece pendente.

## S9.3.1 — Terreno e andar por fora

- Sem schema (permanece **v13**), sem backup novo (permanece **v9**) e sem dependências: o mundo é geometria pura em `lib/geometry/walk_world.dart`.
- **Câmera:** `ViewCamera` abstrai `position`, `near`, `viewPoint`, `viewDirection` e `project`; `OrbitCamera` e `WalkCamera` implementam. `Structure3DView.camera` público continua `OrbitCamera` e a órbita usa o mesmo pipeline/gestos; `_activeCamera` seleciona a câmera ativa. `draw_order.dart` e `block_snap.dart` passam a aceitar `ViewCamera`.
- **Andar:** `ObserverPose` (x, z, yaw, pitch) com olhos a 1,6 m; pitch limitado a −20°…+35°; passo de 1 m com subpassos de 0,05 m; colisão círculo (r 0,3 m) contra a pegada dos blocos, empurrão com folga `1e-6` (nunca tangente/dentro), deslizamento em paredes; blocos com `posY >= 2,0 m` deixam passar por baixo. Pose inicial fica a `max(10 m, 1,5 × raio dos limites)` da borda, olhando para o centro.
- **Chão e horizonte:** `buildGroundGrid` gera grade global alinhada em 1 m com linhas fortes a cada 10 m (raio 60 m, teto 600 linhas, passo adaptado); o painter recorta no plano próximo e aplica culling de blocos a 300 m da pegada mais próxima. Céu em degradê (`IsekaiColors.background` → `0xFF2B2350`), horizonte guiado pelo pitch e chão escuro são desenhados só em Andar; na órbita o chão/grade antigos permanecem.
- **Interface:** alternador segmentado Órbita | Andar na barra de comandos (padrão Órbita). Em Andar, adicionar/enquadrar/gaveta somem, Construir volta à órbita, arraste controla yaw/pitch, toque em bloco abre a mesma folha com “Entrar”; barra `structure_walk_bar` tem Passo ◀/▶ com repetição a cada 180 ms ao segurar e `structure_walk_reset` (Reposicionar), com pose exposta em Semantics.
- Limites: só chão plano (sem relevo, escadas ou elevador); S9.3.2 foi entregue em seguida e S9.3.3 (pose salva/culling/desempenho) não foi iniciado; validação em aparelho real e custo com muitos blocos não foram medidos aqui.

## S9.3.2 — Entrada contínua por porta marcada

- **Schema v14 / backup v10:** `structure_blocks.door_face TEXT` aceita `'north'`, `'east'`, `'south'`, `'west'` ou `null`; migração `oldVersion < 14` verifica `structure_blocks` antes de adicionar a coluna. Exportação/importação v1–v10 preservam o campo; v1–v9 importam `null`; valor inválido vira `null` com aviso e v11+ continua rejeitada.
- **Geometria pura (`lib/geometry/door_portal.dart`):** `doorPortalFor` calcula centro/normal externa, pose externa a 1,4 m (`doorDefaultClearance`) e yaw `atan2(normal.x, normal.z)`; `isNearDoor` usa distância horizontal máxima 2,0 m (`doorDefaultNearDistance`), exige observador do lado externo (`outward >= -0.25`) e suporta bloco rotacionado.
- **Andar (`StructureScreen`):** perto de porta marcada aparece `Entrar` (`structure_door_enter_button`, 48 dp); a folha do bloco mantém `structure_enter_button` e usa o mesmo fluxo. A entrada posiciona `WalkWorld` na `outsidePose` e faz fade de 180 ms para `RoomScreen`, aberto na posição correspondente à face (`entryFace`). `Sair` (`room_door_exit_button`) aparece só quando há `entryFace`, faz fade de volta e restaura o modo Andar na `ObserverPose` externa antes de recarregar a estrutura.
- **Sala (`RoomScreen`):** inicia no ponto interno da face (norte/sul/leste/oeste) quando há `entryFace`, com fallback para posição livre se a entrada estiver bloqueada; sem `entryFace` mantém exatamente o hub e a posição livre anterior. `room_door_entry_pose` expõe a pose em Semantics para teste.
- **Edição e vista 3D:** o formulário de andar mostra `block_door_face_selector` com chips Nenhuma/Norte/Leste/Sul/Oeste; formas decorativas não exibem porta; salvar “Nenhuma” limpa o campo. `Structure3DView` desenha um marcador dourado discreto na face marcada voltada para a câmera, sem alterar hit-test nem `draw_order`.
- **Testes:** `door_portal_test.dart` (8), `door_flow_test.dart` (5), migração v13→v14, backup/importação v10 e regressões de andar/sala/recortes/objetos/widget. Todos os 35 arquivos foram executados em partes; não houve execução única da suíte completa no Termux.
- **Limites:** o marcador é um contorno 2D projetado na face, sem recorte de oclusão próprio; só há porta em faces de blocos de andar com cena; validação visual em aparelho real e desempenho com muitos blocos não foram medidos. S9.3.3 (pose salva/culling/desempenho) não foi iniciado.

## S9.3.2.1 — Porta por dentro e refinos de interface

- **Sem schema/backup novos:** permanecem v14 e v10; nenhuma chave pública foi removida e o fluxo do hub segue inalterado.
- **Refinos de interface (`c990927`):** título da sala com `FittedBox(scaleDown)` para não truncar “Ambiente 1”; `Sair` vira `IconButton` com tooltip `Sair` (key `room_door_exit_button`); chips de câmera e botões de comando da estrutura ficam compactos e a barra continua rolável; o indicador de imagens (`structure_images_loading`) virou `LinearProgressIndicator` fino no lugar do texto entre colchetes.
- **Entrada sem tela preta (`6331232`):** `RoomScreen` extrai `_RoomLoadData`, `_readRoomData` e `_decodeImage`; `RoomScreen.preload(sceneId, timeout: 1500 ms)` lê e decodifica em cache `_preloadedRooms` tolerando falha/timeout; `initState` consome o cache de forma síncrona no primeiro quadro. O fluxo normal do hub mantém `room_loading_indicator`. Em `StructureScreen._enterDoor`, um scrim `structure_door_scrim` (`AnimatedOpacity` de 140 ms, `IsekaiColors.background` com alpha 0,62) cobre a espera de até 1,5 s antes do push.
- **Porta por dentro (`a068117`):** `door_portal.dart` ganha `roomDoorWidth=1.0`, `roomDoorHeight=2.1`, `roomDoorNearDistance=1.5`, `interiorDoorCenter(...)` e `isNearInteriorDoor(...)`, validando os limites internos da sala. `RoomScreen` desenha o contorno dourado da porta na parede da `entryFace` e expõe Semantics `room_door_outline` (`door_outline;<face>`); a ≤1,5 m aparece o botão flutuante `room_door_exit_near_button`, que chama `maybePop()` e restaura a pose externa. Em Explorar o cartão modal cobre o botão; sem `entryFace` nada aparece.
- **Limites:** o contorno é puramente desenhado, sem hit-test nem recorte de oclusão próprio; o botão flutuante pode sobrepor controles inferiores em recortes pequenos (coberto pelo teste 360×640, sem overflow). Ainda não medido em aparelho real: aspecto do scrim, tempo real do pré-carregamento e legibilidade do contorno.

## S9.3.3 — Pose externa salva na sessão e culling/desempenho

- **Sem schema/backup novos:** permanecem **v14** e **v10**. Salvar a pose em SQLite exigiria schema v15/backup v11; como o escopo admite estado em memória/sessão, a pose é guardada só na sessão do app e se perde ao encerrar o processo (sem aprovação Nível 2).
- **Pose (`WalkPoseSession` em `lib/geometry/walk_world.dart`):** mapa estático em memória com chave `structureId` + `createdAt` da estrutura (evita reaproveitar pose de estrutura recriada com o mesmo id). `StructureScreen` restaura a pose ao abrir/preparar a estrutura e grava a cada mudança: Passo ◀/▶, arraste de câmera, Reposicionar, entrada pela porta (`outsidePose`) e retorno da sala (`outsidePose`); a pose inicial também é registrada. Reposicionar atualiza a pose salva; a volta da sala mantém o comportamento S9.3.2 de ficar na `outsidePose` da porta.
- **Culling e grade (`walk_world.dart`):** `cullBlocksByDistance` calcula a pegada XZ rotacionada direto dos quatro cantos sem `boundsForBlocks([block])`, compara distância ao quadrado e trata distância negativa/NaN como vazio, preservando ordem, rotação e limite inclusivo de 300 m. `buildGroundGrid` calcula de antemão quantas linhas verticais/horizontais cabem no teto e no passo adaptado, e usa índices-base para marcar linhas fortes sem divisão por linha; alinhamento, raio 60 m, teto 600 e passo continuam iguais.
- **Ordem de desenho (`draw_order.dart`):** `orderStructurePrimitives` calcula profundidade pelo centro da face/triângulo (projeção linear em `ViewCamera`) sem listas de cantos/vértices, cria centro/normal uma vez por item e só busca/cacheia as caixas XZ por identidade do bloco quando há empate de profundidade para `_restsOn`; culling de faces/triângulos, desempate de blocos apoiados e ordem estável não mudam. O painter de Andar também troca `math.pow` por multiplicação e reutiliza um `Paint` para as linhas da grade.
- **Testes:** `walk_world_test.dart` (11, incluindo culling rotacionado/limite/ordem, grade inválida/teto e sessão), `draw_order_test.dart` (2, incluindo faces longe→perto sem piso), `walk_mode_test.dart` (7, incluindo pose restaurada ao reabrir a estrutura), `door_flow_test.dart` (14) e `door_portal_test.dart` (13).
- **Limites:** a pose salva não sobrevive ao encerramento do app; desempenho com muitos blocos não foi medido em aparelho real; validação visual/CI continuam pendentes.

## S9.4 — Gavetas inferiores compactas e carrossel de salas

- **Sem schema/backup/dependências novos:** permanecem **v14** e **v10**; toda a mudança é de interface e estado em memória.
- **Gaveta de construção (`StructureScreen`):** `build_mode_drawer` expandida cai de 236 dp para **176 dp** e recolhida permanece com **80 dp**. O botão `drawer_add_button` e o cartão do bloco selecionado dividem uma única linha de 44 dp, com `move_pad` abaixo; `drawer_handle` continua recolhendo/abrindo por arrasto e todas as chaves (`move_step_*`, `drawer_edit_selected_button`, `drawer_remove_selected_button`, `structure_duplicate_selected_button`) foram preservadas.
- **Gaveta de recortes (`RoomCutoutDrawer`):** altura aberta passa de 236 dp para **220 dp** e fechada continua em **46 dp**. `room_cutout_drawer_handle` passa a aceitar toque e arrasto vertical (para cima abre, para baixo recolhe), mantendo abas, dica, importação, itens e estados vazios. Os controles secundários da sala ficam num `Wrap` compacto sempre visível (`room_secondary_controls`) acima da gaveta, preservando medidas, Passo, `room_snap_toggle`, `room_edit_object_button`, `room_undo_object_button` e o layout em 360×640.
- **Hub (`SceneListScreen`):** a seção **Ambientes** vira um carrossel horizontal `scene_carousel` (`ListView.separated`, cartões de 264×76 dp), mantendo `scene_tile_<id>`, medidas, toque para abrir `RoomScreen` e toque longo para renomear/excluir. Estruturas continuam em lista vertical e o estado vazio não mudou.
- **Testes:** `build_mode_test.dart` (12), `room_cutouts_test.dart` (15), `widget_test.dart` (41), `room_screen_test.dart` (18), `room_objects_test.dart` (7), `walk_mode_test.dart` (7) e `door_flow_test.dart` (14), todos verdes em execuções separadas com `--concurrency=1`.
- **Limites:** validação visual em aparelho real e CI do push continuam pendentes; a gaveta de recortes aberta oferece menos área de lista que antes (220 dp), sem perder funcionalidade nos testes.

## S10.1 — Prefabs em código e limites do aninhamento

- **Sem schema/backup/dependências novos:** permanecem **v14** e **v10**. Prefabs são apenas listas relativas de `StructureBlock` inseridas como blocos decorativos comuns (`sceneId` nulo) em `structure_blocks`; não foi criada migração v15 nem backup v11.
- **Catálogo puro (`lib/geometry/prefabs.dart`):** `PrefabTemplate`, `PrefabBounds`, `prefabCatalog` com 5 composições — Casa simples (7 blocos), Torre (6), Portal / Arco (7), Ponte / Passarela (6) e Planeta com anel (14) — em `box/cylinder/cone/sphere`, com `label`, `color`, `rotY` e base em `posY >= 0`. `prefabBoundsOf` considera rotação; `instantiatePrefab` desloca para âncora X/Z e define `structureId`/`sortOrder`; `placePrefabAtFreePoint` procura em grade de 2 m (origem primeiro, até 12 anéis) o primeiro ponto sem sobreposição via `overlapsAny`.
- **Inserção (`StructureScreen`):** a gaveta mantém 176/80 dp; `drawer_prefab_button` (44 dp, 100 dp de largura) fica ao lado de `drawer_add_button` (116 dp). `prefab_sheet` lista `prefab_option_<key>` em 80% da altura máxima e `_addPrefab` grava os blocos em transação (`DatabaseHelper.insertStructureBlocks`), seleciona o primeiro, recarrega a estrutura e empilha desfazer/refazer removendo/reinserindo o conjunto com os mesmos ids.
- **Aninhamento (bloqueado):** não há campo no schema v14 que ligue um bloco a outra estrutura; `structures.kind` já cobre `building/city/planet/other`, mas `scene_id` só referencia ambiente e `door_face` só marca porta interna. Implementar navegação persistente estrutura/planeta/portal exige schema v15/backup v11. O relatório 48 registra a Opção A (colunas `link_kind` + `linked_structure_id` em `structure_blocks`) e a Opção B (tabela `structure_block_links`); nenhuma foi aplicada e aguarda aprovação Nível 2.
- **Revisão inline:** a checagem de `object_memory_card.dart`/`room_screen.dart` confirmou que o contador só muda após o `UPDATE` assíncrono e o retorno de `onReview`; teste existente de `room_cutouts_test.dart` valida `Lembrou 1 • Esqueceu 1`. O `0/0` momentâneo no aparelho é atualização tardia de estado, não bug persistente; sem alteração de código.
- **Testes:** `prefabs_test.dart` (6), `build_mode_test.dart` (13, incluindo inserção em 360×640), `walk_mode_test.dart` (7), `door_flow_test.dart` (14), `widget_test.dart` (41) e o teste filtrado de revisão inline em `room_cutouts_test.dart` (1) verdes. `flutter analyze --no-pub` limpo; schema/backup/migração não foram alterados.
- **Limites:** os blocos de um prefab não permanecem agrupados após a inserção (só desfazer/refazer trata o conjunto), o ponto livre é automático e a validação visual em aparelho do S10.1 e o CI do push continuam pendentes.

## S10.2 — Aninhamento estrutura/planeta/portal (Opção A)

- **Schema v15 / backup v11 (aditivo):** `structure_blocks` ganha `link_kind TEXT` (`structure`, `planet`, `portal` ou nulo) e `linked_structure_id INTEGER` (referência lógica a `structures.id` ou nulo), sem FK. A migração `oldVersion < 15` valida a existência de `structure_blocks` em `sqlite_master` antes dos dois `ALTER TABLE`, preservando fixtures parciais antigas. `StructureBlock` expõe `linkKind`, `linkedStructureId` e `copyWith(clearLink: true)`.
- **Backup/importação:** exportação v11 inclui as duas colunas; v1–v10 importam nulos; `link_kind` fora da allowlist, par incompleto ou `linked_structure_id` inexistente limpa ambos os campos e gera aviso, sem rejeitar o arquivo; v12+ é rejeitada. Excluir uma estrutura limpa `link_kind`/`linked_structure_id` dos blocos de outras estruturas que a apontavam na mesma transação.
- **UI (`StructureScreen`):** o formulário de forma decorativa ganha a seção Vínculo (`block_link_kind_selector`: Nenhum/Estrutura/Planeta/Portal e `block_link_target_selector`) listando estruturas existentes exceto a atual, bloqueando auto-vínculo direto. A folha do bloco mostra o vínculo e, quando o alvo existe, oferece `structure_open_link_button` (44 dp: “Abrir vínculo” ou “Entrar” para portal). O push usa `Navigator.push` para `StructureScreen(structureId: alvo)`, mantendo a rota de origem montada; ao voltar, câmera orbital, seleção e pose de `WalkPoseSession` são preservadas e a origem recarrega os dados.
- **Testes:** `database_v14_migration_test.dart` (1: v14→v15, preservação de bloco, vínculo e `clearLink`), `nested_structure_test.dart` (2: limpeza de vínculo ao excluir alvo e fluxo widget vincular → abrir → voltar em 360×640 sem overflow), `backup_service_test.dart` (11, incluindo round-trip v11), `import_service_test.dart` (40, incluindo v10 nulo, v11 válido, v11 inválido com aviso e v12 rejeitado), `build_mode_test.dart` (13), `walk_mode_test.dart` (7), `door_flow_test.dart` (14), `prefabs_test.dart` (6) e `widget_test.dart` (41). `flutter analyze --no-pub` limpo; `git diff --check` limpo.
- **Limites:** auto-vínculo direto é bloqueado na UI, mas ciclos indiretos entre estruturas não são impedidos; vínculos continuam sendo referência lógica sem integridade referencial no SQLite (limpeza feita na exclusão e na importação); validação visual em aparelho do S10.2 e CI do push continuam pendentes. Passo B e Passo C não foram iniciados.

## Passo B — Mundos e pastas aninhadas (Fase 2C)

- **Schema v16 / backup v12 (aditivo):** novas tabelas `worlds` (`id`, `name`, `created_at`, `updated_at`) e `folders` (`world_id` FK CASCADE, `parent_id` autorrelação FK CASCADE, `name`, `sort_order`, datas); colunas `world_id`, `folder_id`, `favorite` (0/1) e `last_opened_at` (ISO) em `scenes` e `structures`. As novas aberturas criam o mundo padrão `Meu mundo`; a migração v15→v16 cria `Meu mundo` e atribui ambientes/estruturas existentes a ele, tolerando tabelas/colunas parciais (`sqlite_master`/`PRAGMA table_info`). `insertScene`/`insertStructure` normalizam `world_id == null` para o mundo padrão; cenas de foto podem ter mundo ou ficar sem ele.
- **Modelos e banco:** `Scene`/`Structure` expõem `worldId`, `folderId`, `favorite`, `lastOpenedAt`; novos `World` e `Folder` (`copyWith`, `clearParent`, `clearFolder`). O `DatabaseHelper` oferece CRUDs de mundo/pasta, `getOrCreateDefaultWorld`, `wouldCreateFolderCycle`, `reparentFolder`, `deleteFolder`, `deleteWorld`, `moveSceneToFolder`, `moveStructureToFolder`, `setSceneFavorite`/`setStructureFavorite`, `markSceneOpened`/`markStructureOpened`; `updateScene` continua alterando apenas `name`/`image_path` e preserva a organização.
- **Política de exclusão:** excluir pasta move subpastas e itens para o pai (ou raiz) antes de apagar a pasta, sem apagar ambientes, estruturas ou subpastas; excluir mundo só é permitido se estiver vazio e nunca remove o último mundo (`deleteWorld` retorna 0 quando bloqueado).
- **Backup/importação:** exportação v12 inclui `worlds`/`folders` e os novos campos; v1–v11 criam `Meu mundo` e colocam ambientes/estruturas nele com `favorite = 0` e `last_opened_at` nulo; v13+ é rejeitada com `Versão de backup incompatível`. Em v12, pastas com mundo inexistente são ignoradas; `parent_id` inválido/outro mundo vira raiz; ciclos são quebrados; ambiente/estrutura com mundo inválido vai para o mundo padrão; `folder_id` inválido/outro mundo vira nulo; `favorite` deve ser 0/1 e `last_opened_at` ISO válido; todos os ajustes acima geram avisos, sem rejeitar o arquivo por referências órfãs.
- **UI (`SceneListScreen`):** seletor de mundo (`world_selector`), gerenciamento (`world_manage_button` → `world_manager_sheet`, criar/renomear/excluir em `*_world_dialog`), navegador de pastas (`folder_browser_button` → `folder_browser_sheet`, opções raiz/pasta, menu por pasta, criar/renomear/mover/excluir em `*_folder_dialog` e `move_folder_dialog`), filtros (`hub_filter_all`/`hub_filter_favorites`/`hub_filter_recents` em `Wrap` compacto), mover ambiente/estrutura (`move_item_sheet` com `move_target_world_*`/`move_target_folder_*`) e favoritar (`favorite_environment_button`/`favorite_structure_button`). Filtros de favoritos/recentes ficam escopados ao mundo/pasta atual; recentes exige `lastOpenedAt != null` e ordena desc; abrir ambiente/estrutura chama `markSceneOpened`/`markStructureOpened`; favorito aparece com prefixo `★ ` no detalhe. As folhas usam `Material` transparente para evitar a assertion de `ListTile` sem tinta; listas em 360×640 foram cobertas por teste.
- **Testes:** `database_v15_migration_test.dart` (1), `world_folder_test.dart` (5), `world_backup_test.dart` (3), `world_hub_test.dart` (2 widget em 360×640), `import_service_test.dart` (40, incluindo v12 e rejeição v13), `backup_service_test.dart` (11), `database_s9_test.dart` (5), migrações v7–v14 (11), além de regressões `database_test.dart` (8), `database_structures_test.dart` (7), `nested_structure_test.dart` (2), `prefabs_test.dart` (6), `door_flow_test.dart` (14), `build_mode_test.dart` (13), `walk_mode_test.dart` (7), `portal_environment_test.dart` (4), `room_screen_test.dart` (18) e `widget_test.dart` (41). `flutter analyze --no-pub` limpo; `git diff --check` limpo.
- **Limites:** validação visual em aparelho físico do Passo B e CI do push não foram conferidos; pastas permitem itens na raiz e pastas aninhadas sem limite de profundidade; o mundo das cenas de foto não aparece no hub; Passo C não foi iniciado.

## Passo C — Notas com links, busca global, Mapa-múndi em grafo e percurso numerado (Fase 2C)

- **Schema v17 / backup v13 (aditivo):** novas tabelas `notes` (`id`, `world_id`, `folder_id`, `title`, `body`, `tags`, `favorite`, datas), `routes` (`id`, `world_id`, `name`, datas) e `route_stops` (`id`, `route_id` FK → `routes` ON DELETE CASCADE, `position`, `target_type`, `target_id`, `label`, datas, `UNIQUE(route_id, position)`); índices `idx_notes_world_folder`, `idx_routes_world` e `idx_route_stops_route`. A migração v16→v17 cria apenas as tabelas novas e preserva o banco existente; bancos novos também nascem com elas vazias.
- **Notas e links:** `Note` normaliza `world_id` nulo para o mundo padrão e valida pasta pertencente ao mundo; `Note.copyWith` suporta `clearFolder`; excluir pasta reparenta notas para o pai/raiz; `deleteWorld` também bloqueia mundos com notas ou rotas. `NoteLinkGraph` deriva links `[[Título]]` (com alias `|`, sem distinção de caixa/espaços) por mundo: links pendentes e backlinks são calculados do corpo atual, sem tabela persistida, então renomear/importar reflete o texto vigente.
- **Percurso:** `RoutePlan`/`RouteStop` com `target_type` na allowlist `scene`/`structure`/`object_memory`; `addRouteStop` valida rota/destino, grava label e posição no fim; `reorderRouteStops` valida a permuta completa em transação; `deleteRouteStop` recompacta posições; excluir cena, estrutura, objeto ou memória remove em transação as paradas que apontavam para o alvo. Na UI, paradas órfãs de backup são descartadas com aviso e posições recompactadas.
- **Backup/importação v13:** exporta `notes`, `routes` e `routeStops`; importação aceita v1–v13 (v14+ rejeitada), importa listas ausentes em v1–v12 como vazias, valida tipos/datas/favorito/PK e allowlist de `target_type`, normaliza mundo/pasta de notas/rotas com aviso e descarta paradas de rota/destino inexistente com aviso, recompactando `position`. `BackupPreview` expõe `noteCount`/`routeCount`/`routeStopCount` e `ImportResult` expõe `importedNotes`/`importedRoutes`/`importedRouteStops`.
- **UI (`SceneListScreen` e novas telas):** o hub ganha `hub_notes_button`, `hub_search_button` e `hub_routes_button` preservando as chaves do Passo B. `GrimorioScreen` lista notas por mundo/pasta com filtro Todas/Favoritas, criação/edição/exclusão e favorito; `NoteEditorScreen` edita título/corpo/etiquetas, favorito, links/backlinks e pendentes. `GlobalSearchScreen` busca notas, lugares, estruturas, objetos, recortes e memórias (incluindo memória de objeto) com filtros e abre o item de origem. `RoutePlannerScreen` cria/renomeia/exclui percursos, adiciona/remove/reordena paradas de cena, estrutura e memória de objeto, mostra `Parada X de N` com Anterior/Próximo e abre a parada. `UniverseMapScreen` desenha notas (`map_note_node_*`), links resolvidos e nós pendentes (`map_pending_node_*`) no grafo, mantendo `map_fit_button`, `map_scene_node_*` e `map_structure_node_*` e abrindo o editor ao tocar em uma nota.
- **Testes:** `database_v16_migration_test.dart` (1: v16→v17 preserva cena e cria tabelas/colunas/FK), `notes_routes_test.dart` (6: links/backlinks/pendentes, CRUD/reparent, percursos/órfãos/limpeza, round-trip v13, sanitização v13 e rejeições de `position` duplicada/`target_type` inválido), `notes_routes_ui_test.dart` (4 widget em 360×640: Grimório, busca global, mapa em grafo, percurso), `import_service_test.dart` (40, incluindo rejeição v14), `backup_service_test.dart` (11), `world_backup_test.dart` (3), `database_s9_test.dart` (5), migrações v7–v16 (13). Regressões verdes: `import_service_test.dart`, grupo de backup/migração, `nested_structure_test.dart` (2), `door_flow_test.dart` (14), `walk_mode_test.dart` (7), `build_mode_test.dart` (13) e `widget_test.dart` (execução verde; contagem truncada no log). `flutter analyze --no-pub` limpo (0 issues); `git diff --check` limpo.
- **Limites:** validação visual em aparelho físico e CI do push não foram conferidos; links continuam derivados do corpo sem índice persistido ou atualização automática de títulos; a busca é local em memória sobre os dados do banco, sem índice textual; o mapa-múndi não desenha arestas de percurso.

## C3.1 — Ergonomia do Modo Construir (sem alterar schema)

- **Sem schema/backup/dependências novos:** permanecem **v17** e **v13**; o estado de ergonomia vive só em memória em `StructureScreen` (`_buildGrid`, `_directDragEnabled`, bloco de origem/preview e flag de sobreposição). Nenhuma chave pública existente foi removida.
- **Grade ajustável em memória:** presets `0,25 m`, `0,5 m` (padrão) e `1,0 m` no menu `build_grid_button` (`build_grid_025`/`build_grid_05`/`build_grid_10`). O valor define o passo do `move_pad` (`move_step_*`, label `[Mover 0,5 m]` etc.) e o snap X/Z do arrasto direto; o encaixe por face (`planBlockPlacement`/`snapNewBlock` ao adicionar andar/forma/mesmo tamanho e ao duplicar) continua na grade padrão de 0,5 m. A pilha de desfazer/refazer continua em memória com máximo de 30 entradas.
- **Régua e medidas:** `structure_measure_ruler` (sobreposto ao topo da cena, `IgnorePointer`) mostra `L × P × A` em metros, posição `X • Y • Z • grade` quando só há seleção e, durante o arrasto, `Desloc.`, `ΔX` e `ΔZ` em relação à origem; em sobreposição exibe `Espaço ocupado` com borda/texto de perigo. Textos quebram linha e foram cobertos em 360×640 sem overflow; controles interativos da grade/arrasto têm 44 dp.
- **Arrasto direto na vista:** `build_direct_drag_toggle` (habilitado só com bloco selecionado) ativa o gesto em `Structure3DView`; o toque inicial precisa ocorrer na face do bloco selecionado, o ponteiro é projetado no plano horizontal do bloco (`_screenToPlane`) e o preview é atualizado em memória com snap à grade e bloqueio por `overlapsAny` sem tocar no banco. Com dois dedos o arrasto é cancelado (`onDragSelectedCancel`) e o gesto volta para a órbita; trocar de modo, visão, câmera, seleção ou usar desfazer/refazer limpa o estado de arrasto. Ao soltar, a posição válida é gravada com `updateStructureBlock` e entra na pilha de desfazer/refazer; `structure_reset_camera` (Enquadrar) continua reenquadrando os blocos atuais.
- **Testes:** `build_mode_test.dart` (17) cobre presets de grade e passo, face snap inalterado com grade 1 m, régua/dimensões/deslocamento, arrasto direto com snap e desfazer/refazer/Enquadrar, bloqueio de sobreposição e layout 360×640 com `tester.takeException()` nulo; regressões em partes verdes em `block_placement_test.dart` (4), `block_snap_test.dart` (10), `nested_structure_test.dart` (2), `prefabs_test.dart` (6), `walk_mode_test.dart` (7), `notes_routes_ui_test.dart` (4), `door_flow_test.dart` (14) e `widget_test.dart` (41). `flutter analyze --no-pub` limpo (0 issues); `git diff --check` limpo.
- **Limites:** o arrasto direto move só no plano X/Z (sem subir/descer, girar ou redimensionar), a grade não é persistida entre execuções e o gesto real/multitoque em aparelho físico e o CI do push não foram verificados.

## C3.2 — Controles PS no Explorar e UI de Construção mobile (sem alterar schema)

- **Sem schema/backup/dependências novos:** permanecem **v17** e **v13**; o único estado novo vive em memória em `StructureScreen` (`_walkHighSensitivity`). Nenhuma chave pública existente foi removida.
- **Controles de Andar/Explorar:** `structure_walk_bar` (142 dp) vira layout estilo emulador com D-pad compacto no canto inferior esquerdo para andar/strafe (`structure_walk_step_forward`/`structure_walk_step_back`/`structure_walk_strafe_left`/`structure_walk_strafe_right`), `structure_walk_sensitivity` (44 dp) no centro alternando sensibilidade normal/alta em memória (fator 1,75) e cluster direito com `structure_walk_turn_left`/`structure_walk_turn_right`, `structure_walk_reset` e `structure_walk_face_forward` (todos 44 dp). O arraste na área principal da vista continua controlando yaw/pitch (`Structure3DView.walkLookSensitivity`, velocidades `walkLookYawSpeed`/`walkLookPitchSpeed`, pitch limitado); segurar um botão repete o passo a cada 180 ms e o `Timer` é cancelado em `dispose`/soltar. `WalkWorld` ganha `stepStrafe`/`turn` com a mesma colisão/deslizamento e a pose continua salva em `WalkPoseSession` (sem banco).
- **UI de Construção mobile:** ações rápidas por ícone com tooltip e alvo de 44 dp — `Mover` no `move_pad` (ícone `open_with` + passo atual), `drawer_rotate_selected_button` (`Girar`, +15° com checagem de sobreposição e desfazer/refazer), `drawer_edit_selected_button` (`Tamanho`, abre o formulário), `build_grid_button` (`Grade`, presets 0,25/0,5/1,0 m em memória restritos ao passo e ao arrasto direto), `build_direct_drag_toggle` (`Arrastar`), `drawer_prefab_button` (`Prefab`) e `drawer_add_button`; o cartão do bloco trunca o título com ellipsis. O formulário mantém seções/chaves e ganha atalhos de ±0,1 m além de ±0,5 m por dimensão e ±15° de giro (44 dp), com seções e textos mais curtos; o encaixe por face continua em 0,5 m.
- **Testes:** `walk_mode_test.dart` (10) cobre gamepad PS (andar/girar/strafe/reposicionar), sensibilidade em memória, repetição ao segurar sem timer pendente e 360×640 sem overflow; `build_mode_test.dart` (19) cobre ações por ícone em 44 dp, `Girar`/`Tamanho`, passos ±0,1 m/±15° com persistência e as regressões de grade/face snap/arrasto direto/360×640; `walk_world_test.dart` (12) cobre `stepStrafe`/`turn` e colisão. Regressões em partes verdes: `block_placement_test.dart` (4), `block_snap_test.dart` (10), `nested_structure_test.dart` (2), `prefabs_test.dart` (6), `notes_routes_ui_test.dart` (4), `door_flow_test.dart` (14) e `widget_test.dart` (41). `flutter analyze --no-pub` limpo (0 issues); `git diff --check` limpo.
- **Limites:** validação visual/toque real em aparelho físico (layout do gamepad, sensação de sensibilidade, repetição ao segurar, ações Girar/Tamanho e formulário compacto em tela real) e CI do push não foram verificados; o teste de widget cobre 360×640, mas não substitui o aparelho.

## C3.2a — Refino visual do controle Andar/Explorar (sem alterar schema)

- **Sem schema/backup/dependências novos:** permanecem **v17** e **v13**; nenhuma chave pública existente foi removida. O único estado segue em memória (`_walkHighSensitivity`).
- **Controles de Andar/Explorar:** `structure_walk_bar` reduz para **140 dp** e mantém apenas o D-pad translúcido no canto inferior esquerdo com as quatro setas de movimento (`structure_walk_step_forward`, `structure_walk_step_back`, `structure_walk_strafe_left`, `structure_walk_strafe_right`, 44 dp) e o micro-toggle `structure_walk_sensitivity` (44 dp) no canto inferior direito. Os controles extras do cluster direito (`structure_walk_turn_left`, `structure_walk_turn_right`, `structure_walk_reset`, `structure_walk_face_forward` e `structure_walk_actions`) e os ícones `△/○/✕` foram removidos da barra; olhar/rodar continua pelo arraste na vista, com a mesma sensibilidade normal/alta em memória (fator 1,75). Os botões usam fundo translúcido (`alpha 0.38`; ativo `0.35`), borda ciano suave e repetição a cada 180 ms cancelada em `dispose`/soltar. `WalkWorld.stepStrafe`/`turn` e `WalkPoseSession` permanecem disponíveis para teclado/testes e para a pose.
- **Testes:** `walk_mode_test.dart` (10, atualizado) cobre as quatro setas + sensibilidade em 44 dp, ausência do cluster extra, fundo translúcido, andar/strafe/recuar sem alterar yaw, sensibilidade em memória, repetição sem timer pendente e 360×640 sem overflow; `walk_world_test.dart` (12) cobre `stepStrafe`/`turn` e colisão. Regressões em partes verdes: `build_mode_test.dart` (19), `block_placement_test.dart` (4), `block_snap_test.dart` (10), `nested_structure_test.dart` (2), `prefabs_test.dart` (6), `notes_routes_ui_test.dart` (4), `door_flow_test.dart` (14) e `widget_test.dart` (41). `flutter analyze --no-pub` limpo (0 issues); `git diff --check` limpo.
- **Limites:** validação visual/toque real do D-pad translúcido e do micro-toggle em aparelho físico e CI do push não foram verificados; o teste de widget cobre 360×640, mas não substitui o aparelho.

## Stack

- Flutter/Dart (`sdk: ^3.14.0`)
- UI: Flutter Material (`material_ui`)
- Banco local: `sqflite` (+ `sqflite_common_ffi` em testes/dev)
- Editor rich text: `flutter_quill`, `flutter_quill_extensions`
- Mídia/arquivos: `image_picker`, `file_picker`, `path_provider`, `path`, `share_plus`, `archive`
- Utilitário: `provider` está no `pubspec.yaml` (uso efetivo no app: a confirmar)

## Telas e serviços principais

- `lib/main.dart`: inicialização e entrada do app.
- `lib/screens/scene_list_screen.dart`: hub de lugares com **Ambientes** em carrossel horizontal (`scene_carousel`) e **Estruturas** em lista vertical (cenas de foto ficam ocultas na lista, mas seguem nos dados/backup/portais/texturas), criação/renomeação/exclusão, mapa, exportar/importar backup JSON ou `.zip`; no Passo B ganha seletor/gerenciamento de mundos, navegador de pastas aninhadas, filtros `Todos`/`Favoritos`/`Recentes`, mover e favoritar ambientes/estruturas; no Passo C ganha `hub_notes_button` (Grimório), `hub_search_button` (busca global) e `hub_routes_button` (percurso). As chaves antigas do hub foram preservadas.
- `lib/screens/scene_viewer.dart`: visualizador point-and-click de cena; hotspots/portais; criação de hotspot/memória; modo construtor (arrastar/escala/rotação); overlay de guias persistidas (sem parallax/sensor); botão Chão (grade no construtor), switch “Pousado no chão” por hotspot (criação e long-press) e escala/sombra apenas nos objetos `onGround`.
- `lib/geometry/ground_plane.dart`: matemática pura do chão pela perspectiva (horizonte, escala `g(y)`, profundidade e inversa), sem dependência de Flutter/banco.
- `lib/geometry/face_texture.dart`: matemática pura da texturização de faces (subdivisão N×N, recorte no plano próximo preservando UV e recorte `cover`).
- `lib/geometry/orbit_camera.dart`: `ViewCamera` (interface comum de projeção/câmera), `OrbitCamera` (yaw/pitch/distância/alvo, projeção, fit e teste de face voltada) e `Vec3.cross`.
- `lib/geometry/door_portal.dart`: porta marcada em bloco (`DoorPortal`, `doorPortalFor`, `isNearDoor`, `interiorDoorCenter`, `isNearInteriorDoor`) com face, centro, normal externa, pose externa recuada, geometria interna (1,0 × 2,1 m) e detecção de proximidade do lado externo/interno.
- `lib/geometry/walk_world.dart`: mundo plano/infinito do S9.3.1 — `ObserverPose`, `WalkCamera` em primeira pessoa (pitch −20°…+35°, altura dos olhos 1,6 m), colisão círculo-OBB com deslizamento (raio 0,3 m; só base < 2,0 m bloqueia), pose inicial, culling por distância (300 m) e grade global alinhada (1 m/10 m, teto de 600 linhas); em C3.2 ganha `stepStrafe`/`turn` (giro de 15°) e constantes de velocidade de olhar/sensibilidade (`walkLookYawSpeed`, `walkLookPitchSpeed`, `walkHighSensitivityFactor`); em S9.3.3 ganha `WalkPoseSession` (pose em memória por estrutura/criação) e culling/grade com menos alocações.
- `lib/geometry/outer_faces.dart`: faces externas das caixas, rotação Y, UV, ordenação por profundidade e hit-test.
- `lib/geometry/prefabs.dart`: catálogo puro de prefabs (5 templates relativos, bounds, instanciação por âncora e busca de ponto livre em grade) sem banco/UI; em S10.1 alimenta a gaveta de construção.
- `lib/geometry/draw_order.dart`: ordem de desenho combinada de faces de caixas e triângulos de formas (profundidade no espaço da câmera via `ViewCamera` + desempate estável para blocos apoiados); em S9.3.3 usa o centro uma vez, previne listas de cantos e cacheia pegadas XZ só quando há empate.
- `lib/geometry/room_objects.dart`: snap/limites/quad/ordem/hit-test dos recortes soltos na sala (S9.1).
- `lib/models/cutout.dart`, `lib/models/room_object.dart` e `lib/models/object_memory.dart`: biblioteca, instâncias e memória do recorte (S9.1/S9.2).
- `lib/models/world.dart` e `lib/models/folder.dart` (Passo B): mundo e pasta aninhada, com `copyWith` e `clearParent`/`clearFolder` para limpar referências lógicas.
- `lib/models/note.dart`, `lib/models/route_plan.dart` e `lib/utils/note_links.dart` (Passo C): nota do vault, percurso/parada tipada e grafo derivado de links `[[Título]]`/backlinks/pendentes.
- `lib/screens/grimorio_screen.dart`, `note_editor_screen.dart`, `global_search_screen.dart` e `route_planner_screen.dart` (Passo C): lista/editor de notas, busca global por tipo e criação/execução de percursos numerados.
- `lib/geometry/locus_pins.dart`, `lib/screens/object_memory_card.dart` e `lib/screens/object_memory_edit_sheet.dart`: projeção do pino Loci, cartão de memória e editor (S9.2).
- `lib/screens/room_cutout_drawer.dart` e `lib/screens/room_object_edit_sheet.dart`: gaveta de recortes (S9.1) e folha de edição do objeto; em S9.4 a gaveta tem altura 220/46 dp e alça com toque/arrasto vertical.
- `lib/widgets/structure_3d_view.dart`: vista externa da Estrutura com painter, cache de imagens, gestos e folha de bloco; em S9.3.1 aceita `walkMode`/`walkPose`, usa `WalkCamera` ativa e desenha céu em degradê, chão e grade ciano só no modo Andar; em S9.3.2 desenha contorno dourado nas faces com `door_face` voltadas para a câmera; em S9.3.2.1 o carregamento de imagens usa barra fina com a mesma chave `structure_images_loading`; em S9.3.3 o fade da grade evita `math.pow` e reutiliza `Paint`; em C3.1 aceita `directDragEnabled`/`dragPreviewBlock` e callbacks de início/atualização/fim/cancelamento do arrasto direto, projetando o ponteiro no plano horizontal do bloco selecionado e devolvendo o gesto à órbita com dois dedos; em C3.2 aceita `walkLookSensitivity` (padrão 1,0) para o arraste de câmera no modo Andar.
- `lib/screens/memory_viewer.dart`: visualização/edição de memória com Quill.
- `lib/screens/start_graph_screen.dart`: tela inicial imersiva **Start Graph** (C3.6); `lib/main.dart` abre essa tela em vez do hub. Carrega ambientes (`type == 'environment'`), estruturas, notas, portais e blocos em `Future.wait`, monta nós reais e arestas de portais/vínculos/links de notas resolvidos, e oferece resumo, pan/zoom, mini-cartão, CTA `ENTRAR / START`, atalhos `Abrir Hub`/`Mapa Livre` e atualização.
- `lib/screens/universe_map_screen.dart`: mapa do universo (graph view). Abre com fit automático nos lugares, estruturas e notas e tem o botão **Enquadrar lugares** (`map_fit_button`); estruturas aparecem como nós somente leitura; no Passo C desenha nós de notas (`map_note_node_*`), links resolvidos e pendentes (`map_pending_node_*`) e abre o editor de nota ao tocar.
- `lib/screens/room_screen.dart`: sala em primeira pessoa, planta, biblioteca de recortes/objetos soltos (S9.1), modo Explorar com pinos/cartão/edição de memória por recorte (S9.2) e entrada/saída por porta marcada (`entryFace`, `Sair`) em S9.3.2; em S9.3.2.1 ganha pré-carregamento estático com teto de 1,5 s (`RoomScreen.preload`), contorno dourado da porta interna (`room_door_outline`) e botão flutuante de saída por proximidade (`room_door_exit_near_button`); em S9.4 os controles secundários ficam em `room_secondary_controls` (Wrap compacto) e a gaveta de recortes recolhe por arrasto.
- `lib/screens/structure_screen.dart`: estrutura empilhável (S8.1) com andares de cima para baixo, altura total, escolha/reordenação/remoção de ambientes e abertura de `RoomScreen`; em S8.2 alterna entre a lista e a vista externa orbital; em S8.5 usa alternador, barra de ferramentas, gaveta inferior, move pad e formulário em seções; em S9.3.1 alterna **Órbita | Andar** (`structure_camera_orbit`/`structure_camera_walk`), com barra Passo/Reposicionar, repetição ao segurar e culling em Andar; em S9.3.2 oferece seletor de porta no andar, botão `Entrar` perto da porta e fade até `RoomScreen` na entrada correspondente; em S9.3.2.1 a barra fica compacta/rolável e a entrada pré-carrega com scrim `structure_door_scrim` (140 ms) antes do push; em S9.3.3 restaura e grava a pose de Andar em `WalkPoseSession` (memória/sessão, sem banco); em S9.4 a gaveta de construção fica compacta (176 dp aberta/80 dp recolhida) com Adicionar e cartão do bloco na mesma linha; em S10.1 a mesma linha ganha o botão `drawer_prefab_button` e a folha `prefab_sheet` insere um dos 5 prefabs em ponto livre, com desfazer/refazer em lote; em S10.2 o formulário de forma decorativa permite vincular a estrutura/planeta/portal e a folha do bloco abre o alvo via `structure_open_link_button`; em C3.1 o modo Construir ganha grade em memória (`build_grid_button`), régua `structure_measure_ruler` e arrasto direto na vista (`build_direct_drag_toggle`) com snap, bloqueio de sobreposição, desfazer/refazer e Enquadrar; em C3.2 recebe ações rápidas por ícone (`Mover`/`Girar`/`Tamanho`/`Grade`/`Arrastar`/`Prefab`), barra de Andar estilo gamepad com sensibilidade em memória e atalhos ±0,1 m/±0,5 m/±15° no formulário; em C3.2a a barra de Andar fica só com o D-pad translúcido e o micro-toggle de sensibilidade (cluster `△/○/✕`/giro/reset removido); em C3.5 recebe camadas por bloco (`structure_block_layers_<id>`) e fusão com undo/redo.
- `lib/database/database_helper.dart`: CRUD de cenas/estruturas/blocos/recortes/objetos/memórias de objeto/camadas de superfície (schema v20), `insertStructureBlocks` em transação (S10.1), limpeza de vínculos ao excluir estrutura (S10.2), seed, schema v17 (`worlds`, `folders`; `world_id`/`folder_id`/`favorite`/`last_opened_at` em cenas e estruturas; `door_face`, `link_kind`, `linked_structure_id`; `notes`, `routes`, `route_stops`), CRUD de mundos/pastas, movimentação, favoritos/recentes, CRUD de notas/rotas/paradas com validação e limpeza transacional, exportação JSON v16, `replaceAllData` com notas/rotas/camadas, `getAllSceneParts()` para texturas da vista externa e `getRoomObjectsWithMemoriesForEnvironment` em consulta única.
- `lib/services/import_service.dart`: parse/validação/preview/execução de importação; aceita v1–v16 (v17+ rejeitada), prepara mundo padrão para legados, sanitiza mundos/pastas/referências, valida/sanitiza notas, rotas e paradas, prepara `customPrefabs` e `surfaceLayers` com sanitização de alvos/imagens/UV/crop e avisos (`BackupPreview.worldCount`/`folderCount`/`noteCount`/`routeCount`/`routeStopCount`/`customPrefabCount`/`surfaceLayerCount`).
- `lib/services/backup_service.dart`: exportação `.zip` com imagens (incluindo camadas) e preparação segura de importação `.zip`/`.json` (zip slip, limites, imagens para a pasta de documentos).
- `lib/models/surface_layer.dart`, `lib/services/surface_layer_composer.dart` e `lib/widgets/surface_layers_sheet.dart`: modelo, composição PNG/fusão segura e editor de camadas (C3.5).
- `lib/services/file_service.dart`: cópia de imagens para armazenamento local do app.

## Quarto (protótipo)

`lib/screens/room_screen.dart`:
- Desenho em `CustomPaint`/Canvas (sem modelo 3D).
- Medidas ajustáveis (`_Dims`: largura, comprimento, altura) com presets; valores, colunas e memórias persistem no banco (`scenes`/`scene_parts`).
- Seis peças planas (`_Piece`) com cor própria e malha de 50 cm / 1 m para escala: frente, direita, trás, esquerda, chão e teto. A partir do S7.1 cada face também pode receber uma imagem (`scene_parts.image_path`).
- Vista "Planta": cria, move (arrasto) e remove colunas (40 x 40 cm) em grade de 25 cm; posição do observador e direção do olhar exibidas. Em S9.1 a planta também desenha, seleciona e arrasta recortes soltos; objetos têm prioridade de toque sobre colunas e o snap de 25 cm é ligado por padrão.
- Colunas aparecem no 3D (faces voltadas para a câmera), têm colisão com margem e memória por toque.
- Navegação por arrasto: vertical anda, horizontal vira; botões dão passo lateral; margem de 40 cm nas paredes.
- Toque usa raio/projeção para identificar peça ou coluna; distância máxima `_reach = 1.8` m.
- Memórias ficam no banco: peças fixas e colunas guardam `memory_id` em `scene_parts`; a mesma linha de peça pode ter `memory_id` e `image_path`.
- **Vestir (S7.1/S7.2/S7.2.1):** botão só com ícone na AppBar (`dress_mode_button`, tooltip `Vestir`), com destaque dourado quando ligado; a dica curta é `Toque em uma face para vesti-la.` O modo ignora colunas e o alcance de 1,8 m; tocar numa face abre a folha `dress_sheet` com escolher/remover imagem e `dress_portal_button` (`Portal para…`). Keys `dress_pick_button` e `dress_remove_button` fecham o fluxo de imagem.
- **Convenção de orientação (vista de dentro):** em qualquer face a imagem aparece sem espelhar e sem girar; o cover só corta o centro. Paredes: topo para cima e esquerda da imagem à esquerda da tela. Chão: de pé na entrada olhando para o fundo, o topo da imagem fica do lado do fundo e a esquerda à esquerda. Teto: olhando para cima, o topo da imagem fica do lado da entrada e a esquerda à esquerda. O mapeamento local já tem u alinhado à tela nas seis faces; `roomFaceUvMapping` (`FaceUvMapping(flipV: true)`) inverte só a coordenada vertical da textura, aplicada em `vertexUvPixels`. O default de `FaceUvMapping` continua identidade para os testes puros de UV.
- **Recortes soltos (S9.1):** gaveta `room_cutout_drawer` importa PNG da galeria, classifica em `surface`/`architecture`/`prop` e coloca instâncias no centro da sala; o modo Andar desenha textura, sombra e ordem por profundidade/camada; toque abre `room_object_sheet`.
- **Portais de face (S7.2):** a folha do Vestir lista fotos e ambientes (exceto o próprio), grava `scene_parts.target_scene_id` e mostra o destino atual (`Portal → nome`); `Sem portal` limpa o campo. Face com destino ganha aresta dourada mais grossa; a key estrutural é `portal_face_<part_type>`. Sem Vestir, tocar na face dentro de 1,8 m abre `portal_face_sheet` com `Atravessar` (`portal_cross_button`) e, se houver, `Abrir memória` (`portal_memory_button`). Foto abre `SceneViewer`; ambiente abre `RoomScreen(sceneId: destino)`. Portal órfão avisa `[Destino não encontrado]`, mantém a peça e não é apagado.

## Texturização de faces (S7.1/S7.2.1)

- Desde C3.3, faces e formas aplicam ajuste de imagem/UV persistido (`fitMode`, offsets, escala e rotação); o default `cover` mantém o enquadramento anterior.
- `lib/geometry/face_texture.dart` concentra a matemática pura: subdivide o quad em N×N (N = 12 no `RoomScreen`), interpola UV ao recortar triângulos contra `_near` e calcula o retângulo `cover` da imagem.
- Face com imagem: preenche a cor base da peça, aplica `drawVertices` com `ImageShader` (UV em pixels) e desenha as arestas por cima; a grade fica desligada na face vestida. Transparência da imagem deixa a cor base aparecer. O `ImageShader` usa `FilterQuality.medium`; antes o default `none` deixava a face ampliada serrilhada/pixelada. O filtro precisa ficar no shader, não no `Paint`; `drawVertices` usa o filtro do shader. A decodificação continua em resolução cheia (`instantiateImageCodec` sem `targetWidth`/`targetHeight`), então imagens grandes podem continuar granulares em paredes muito próximas, sem mipmaps.
- Escurecimento por face em preto com alpha 0,04–0,20 (frente 0,08; direita 0,12; trás 0,16; esquerda 0,20; chão 0,10; teto 0,04) para manter a leitura da geometria.
- `_load` mapeia `part_type` → `image_path` e carrega cada `ui.Image` uma vez; `dispose` ao trocar/remover/sair. Arquivo ausente ou inválido cai na cor sólida sem quebrar.
- Ao remover imagem, `image_path` vira nulo; a linha só é apagada se `memory_id` e `target_scene_id` também forem nulos. Ao limpar a memória de uma peça vestida ou com portal, a linha permanece. Naquele passo não houve schema novo; o destino do portal entra no v9 (`S7.2`).

## Ajuste de imagem/UV (C3.3)

- `lib/models/image_uv_adjustment.dart` concentra `offsetX`, `offsetY`, `scale`, `rotationDeg` e `fitMode` (`cover`, `contain`, `stretch`, `tile`), com defaults `0/0/1/0/cover`, normalização de modo inválido e serialização JSON/colunas.
- `face_texture.dart` calcula `fitImageUvRect`, `imageUvTileMode` e `adjustedVertexUvPixels`; o `cover` padrão preserva a geometria legada de `vertexUvPixels`. Offset/giro agem ao redor do centro da face e a escala amplia/reduz o retângulo de imagem.
- `RoomScreen` mantém os ajustes por face em memória de carga e os grava em `scene_parts`; a folha compacta `dress_uv_sheet` abre por `dress_adjust_button` na `dress_sheet` (rolável e limitada a 88% da altura), com encaixes, passos de ±0,05/±0,1/±15°, reset, aplicar e cancelar.
- `StructureScreen` edita os mesmos campos no formulário de forma (`shape_uv_fit_selector` e steppers de offset/escala/giro), persiste em `structure_blocks` e preserva o ajuste em formas decorativas e andares; a renderização externa usa a mesma matemática de UV, com aspecto próprio para plano/laterais/tile.
- Testes novos: `database_v17_migration_test.dart`, `image_uv_adjustment_test.dart`, `image_uv_persistence_test.dart` e `image_uv_ui_test.dart`; importação/backup antigos continuam compatíveis.

## Prefabs criáveis (C3.4)

- `lib/models/custom_prefab.dart` define `CustomPrefab` (`id`, `name`, `category`, `blocks`, `createdAt`, `updatedAt`), categorias `small`/`medium`/`large`, normalização para `medium`, serialização de `blocks_json` e decodificação segura de blocos com ajustes de UV.
- `custom_prefabs` é persistido em SQLite v19 (migração aditiva v18→v19 com verificação de existência da tabela); o backup v15 exporta/importa a tabela e inclui imagens referenciadas dentro de `blocks_json` no `.zip`.
- `StructureScreen` ganha na folha `prefab_sheet` os botões `prefab_save_selected_button` (44 dp, exige bloco selecionado) e `prefab_save_structure_button` (44 dp), seção “Meus prefabs” e ações de renomear/excluir com confirmação. Salvar normaliza os blocos (`normalizePrefabBlocks`: centro X/Z relativo, Y no chão, sem vínculos de cena/porta) e preserva imagem, cor e UV.
- Inserir um prefab customizado usa `customPrefabTemplate` e o mesmo fluxo de `placePrefabAtFreePoint`/checagem de sobreposição/snap dos nativos, grava os blocos em `structure_blocks`, registra undo/redo em lote (limite 30) e atualiza a UI; o catálogo nativo e suas chaves foram preservados.

## Colagem em camadas e fusão (C3.5)

- `lib/models/surface_layer.dart` define `SurfaceLayer` (`id`, `targetType`, `targetId`, `imagePath`, `zOrder`, `offsetX`, `offsetY`, `scale`, `rotationDeg`, `opacity`, `visible`, `cropRectJson`, `createdAt`), com normalização segura, `copyWith`, `adjustment`, serialização de banco e crop JSON.
- SQLite v20 adiciona `surface_layers` de forma aditiva (verificação em `sqlite_master`); `DatabaseHelper` expõe `getSurfaceLayersForTarget`, `getAllSurfaceLayers`, `insertSurfaceLayer`, `updateSurfaceLayer`, `deleteSurfaceLayer`, `deleteSurfaceLayersForTarget`, limpa camadas ao excluir peça/bloco e inclui a tabela em `replaceAllData`/exportação v16.
- Backup `.zip` v16 inclui `surfaceLayers` e coleta/prepara/restaura as imagens das camadas ao lado das imagens de peças, blocos, recortes, objetos, memórias e prefabs. A importação v1–v16 importa listas ausentes como vazias, sanitiza alvos/imagens/ajustes/crop/datas inválidos com avisos e rejeita v17+.
- `lib/services/surface_layer_composer.dart` compõe a imagem base do alvo + camadas visíveis em PNG local (ordem `z_order`, offset/escala/rotação/opacidade, recorte e ajuste UV), grava em documentos do app e usa fallback seguro (`null`) quando não há imagem decodificável ou ambiente sem decodificação nativa.
- `lib/widgets/surface_layers_sheet.dart` é o editor compacto em folha: adicionar, duplicar, remover, reordenar, ligar/desligar visibilidade, abrir ajuste de posição/escala/rotação/opacidade e fundir; alvos ≥ 44 dp e layout sem overflow em 360×640.
- `RoomScreen` expõe `dress_layers_button` na `dress_sheet`, renderiza overlays em faces (`_RoomPainter`) e funde a pilha na textura da peça (`_bakePiece`) limpando as camadas; `StructureScreen` adiciona “Camadas” no menu do bloco (`structure_block_layers_<id>`), renderiza overlays no `Structure3DView` e funde com undo/redo preservando imagem anterior e pilha.
- Testes novos: `database_v19_migration_test.dart`, `surface_layers_test.dart` e `surface_layers_ui_test.dart` (editor em 360×640, bake em `RoomScreen` e bake/undo/redo em `StructureScreen`).

## Tela inicial Start Graph (C3.6)

- `lib/main.dart` usa `home: const StartGraphScreen()` mantendo `navigatorObservers: [isekaiRouteObserver]`; o hub continua acessível pelo atalho `start_graph_open_hub`.
- `lib/screens/start_graph_screen.dart` carrega em `Future.wait` ambientes (`Scene.type == 'environment'`), estruturas, notas, portais e blocos de estrutura, sem alterar schema SQLite v20 nem backup `.zip` v16.
- Nós reais: estrutura (`structure_<id>`), ambiente (`scene_<id>`) e nota (`note_<id>`), com destaque para favoritos/recentes e alvos de toque de 44 dp (`start_graph_node_<tipo>_<id>`). Arestas: portais entre ambientes, `StructureBlock.sceneId`, `StructureBlock.linkedStructureId` e links `[[Título]]` resolvidos por `NoteLinkGraph`; links pendentes não viram aresta.
- Layout em silhueta de cérebro com malha e conexões em `CustomPainter`, pan/zoom por gesto (escala 0,82–2,4; C3.6h centraliza toda a projeção em `_StartCameraTransform` sobre `OrbitCamera`/`Vec3`) e pulso sutil em favoritos/recentes.
- Resumo com contagens de estruturas, ambientes e nós conectados; mini-cartão (`start_graph_mini_card`) com nome, tipo, conexões, fechar, abrir nó e focar conexões (centraliza o nó e destaca arestas/vizinhos).
- CTA `ENTRAR / START` abre a última cena com `lastOpenedAt` (ambiente em `RoomScreen`, foto em `SceneViewer`) ou o Hub quando não há cena aberta; atalhos `Abrir Hub` e `Mapa Livre`; botão de atualização recarrega o grafo.
- Testes: `test/start_graph_screen_test.dart` (15 widget tests em 360×640: nós/resumo/controles 44 dp, contenção dos nós no canvas em repouso e zoom, margem de 12 px/recuo de 68 px dos rótulos, micro-marcadores e rótulos completos em zoom/seleção, ocultação em zoom baixo, expandir/diminuir/reset, orientação vertical no reset/rotação, piso de zoom sem colapso, rótulo focado longo, rotação yaw/pitch com profundidade, arrasto extremo com clamps de yaw/pitch mantendo nós/rótulos contidos, mini-cartão/foco/abertura, CTA vazio→Hub, CTA última cena→`RoomScreen`, atalho Hub e atalho Mapa Livre).
- **C3.6a (refino visual):** removido o card retangular; fundo com gradiente/glow/vinheta e grafo de borda a borda; silhueta lateral com lobos, tronco, cerebelo, sulcos, halo central, anéis orbitais, nós decorativos e conexões curvas; nós com cores ouro/ciano/violeta, halo/anel e rótulos em pílula (`start_graph_label_*`) com truncamento, anticolisão e ocultação em zoom baixo (exceto selecionado/focado); resumo compacto em linha única acima do CTA e cabeçalho mais discreto.
- **C3.6c (orientação e malha volumétrica):** `_GraphView.project` nega `ny` para manter o topo no topo (lobos em cima; cerebelo/tronco embaixo) no reset e na rotação; `_BrainMesh` gera 80 pontos 3D determinísticos em hemisférios, lobos temporais, cerebelo e tronco, com arestas de vizinhos próximos, removendo o predomínio de anéis 2D. Pontos/arestas e conectores dos nós reais (ponto mais próximo) são projetados por `OrbitCamera`, ordenados por profundidade e atenuados. Escala mínima 0,82 evita colapso no zoom out, reset restaura escala/pan/yaw/pitch e rótulos focados usam até 28 caracteres/largura 200.
- **C3.6d (malha cortical densa e micro-rótulos):** `_BrainMesh` passa a gerar 182 pontos paramétricos determinísticos e cacheados (2×64 no córtex com modulação de giros/sulcos, 2×10 lobos temporais, 2×12 cerebelo estriado em três faixas e 10 tronco), com k-NN curto (k=3, distância máxima 0,30) e 43 feixes radiais curvos a partir de um núcleo luminoso em `(0, -0,06, 0)`. Contorno, tronco, cerebelo, sulcos e fissura ganham glow controlado por camadas de baixa opacidade; o pitch fica restrito a `-4°..34°` e o piso de zoom permanece em 0,82. Na escala padrão, estruturas/ambientes/destaques mostram micro-rótulos de texto (até 14 caracteres, fonte 8,5, anticolisão com tentativa acima) limitados ao viewport do grafo, sem sobrepor o CTA em 360×640; notas continuam como pontos até foco/zoom maior e rótulos não forçados vão até 16 caracteres.
- **C3.6e (anatomia detalhada e hierarquia visual):** removidas as três silhuetas em camadas Z e os sulcos 2D; `_paintBrain` desenha um contorno cortical 3D contínuo orientado à câmera (`camera.right/up`, 72 passos, 2 passes halo+traço e preenchimento radial sutil). `_BrainMesh.curves`/`_BrainCurve` adicionam 30 curvas contínuas e cacheadas (8 giros por hemisfério — 2 frontais, 2 parietais, 2 occipitais, 2 temporais —, sulco central, fissura Sylvian, 4 estrias de cerebelo por hemisfério e 2 contornos afilados do tronco), projetadas por `OrbitCamera`, ordenadas por profundidade e suavizadas. Feixes radiais (alpha 0,085), arestas k-NN (≤0,085), pontos (alpha 0,30), conectores de repouso (alpha 0,12) e halos ficam discretos; arestas reais de seleção/foco/zoom alto destacam em alpha 0,62. Rótulos em repouso usam opacidade 0,46 (fonte 8,0/w500, pílula 0,52/0,12) e, em seleção/foco/zoom ≥1,35, voltam a opacidade 1,0 com mini-cartão; alvos de 44 dp, piso 0,82, pitch `-4°..34°` e chaves públicas preservados.
- **C3.6f (silhueta anatômica explícita):** `_buildCerebrumSilhouette`, `_buildCerebellumPath`, `_buildCerebellumStriations`, `_buildBrainstemPath`, `_buildCortexSulci` e `_BrainSulcus` substituem o contorno de elipsoide e as curvas abertas de cerebelo/tronco; córtex fechado em `cubicTo` com perfil frontal/parietal/occipital/temporal e concavidade cerebellar; cerebelo em meia-lua/concha com `clipPath` e 7 estrias recortadas; tronco fechado (ponte/bulbo) com gradiente vertical e borda dupla; 14 giros/sulcos internos recortados pela silhueta (incluindo Sylvian e sulco central); pseudo-3D com escala/rotação e paralaxe diferencial por yaw/pitch. Arestas reais em repouso em alpha 0,12; destaque em seleção/foco/zoom ≥1,35, mini-cartão, 44 dp, piso 0,82, 360×640 sem overflow e chaves públicas preservados.
- **C3.6g (transformação única e ancoragem exata):** `_BrainTransform` (`origin`, `unit`, `scale`, `panOffset`, `yaw`, `pitch`) substitui `_GraphView`/`OrbitCamera` na tela e calcula `worldToScreen(Offset, zDepth)` uma vez por frame; contorno, sulcos, cerebelo, tronco, malha, feixes, arestas, conectores, alvos de toque e rótulos compartilham exatamente a mesma projeção sem dispersão radial divergente. Nós reais recebem âncoras normalizadas determinísticas (`nx ±0,52`, `ny -0,60..0,44`, `nz ±0,55`) dentro do envelope cerebral; em repouso os rótulos respeitam margem mínima de 12 px e recuo direito de 68 px para os controles de zoom. Nós em repouso passam a “sinapse/joia” (núcleo 3,5–5,0 dp, anel 1,1 px alpha ≤0,55, halo ≤0,16) mantendo alvo de 44 dp; seleção/foco/zoom ≥1,35 amplia anéis, destaca arestas e exibe rótulo completo + mini-cartão. `unit` base `min(largura × 0,36, altura × 0,34)` com piso de 0,90 (abertura ~62–66% em 360×640), zoom mínimo 0,82 e tronco com traço externo alpha 0,28.
- **C3.6h (OrbitCamera/Vec3 e cérebro em 3 camadas):** `_StartCameraTransform` substitui `_BrainTransform` e volta a construir uma `OrbitCamera` real por frame (`yaw ∈ [-0,65; 0,65]` rad, `pitch ∈ [-0,18; 0,35]` rad, distância 4,2, alvo `Vec3(0,-0,02,0)`, `near 0,25`, `bounds` ±1,15), com `projectWorld(x,y,z)` mapeando coordenadas normalizadas para `Vec3(x,-y,-z)` e `focal = baseUnit × 4,2`; contorno, sulcos, cerebelo, tronco, malha, conectores, arestas, nós e rótulos usam a mesma câmera, com `depth` por `viewPoint.z` e atenuação/tamanho reescalados em torno da distância nominal. O cérebro ganha três camadas de profundidade desenhadas da menor para a maior: posterior (`z -0,22`, silhueta recuada e estrias de cerebelo atenuadas), média (`z 0`, silhueta lateral, Sylvian, sulco central, arco parieto-occipital, 12 giros recortados, cerebelo encaixado e tronco curto integrado com traço externo alpha ≤0,28) e anterior (`z +0,22`, realce do contorno frontal). Curvas normalizadas (`_cerebrumCubics`, `_cerebellumCubics`, `_brainstemCubics`, `_gyriCurves`, `_sulcusSpecs`) e planos de geometria (`_BrainLayers`, `_MeshPlan`, `_GraphCurvePlan`) ficam em cache por pintor, sem recriar `Path`/projeções a cada pulso. Gestos usam `0,0061 rad/px` em yaw e `-0,0044 rad/px` em pitch com clamps; halos ancorados em `projectWorld(0,0,0)` e dimensionados por `rawUnit`/`zoom`; nós sinapse/joia, rótulos com margem de 12 px/recuo de 68 px, 44 dp e chaves públicas preservados.
- **C3.6b (pseudo-3D e zoom):** `_GraphView` reaproveita `OrbitCamera`/`Vec3` de `lib/geometry/orbit_camera.dart` para projetar nós (`nz` determinístico), anéis/filamentos orbitais, 26 ornamentos e camadas do cérebro em Z, com yaw/pitch por arrasto de um dedo, pinça/pan de dois dedos, ordenação por profundidade e atenuação atmosférica. Controles `start_graph_zoom_in/out/reset` (44 dp) expandem/contraem o grafo com leve dispersão radial dos orbitais; rótulos completos aparecem só em selecionado/focado ou `scale >= 1.35`, com micro-marcadores nos demais e chaves `start_graph_label_*` preservadas.

## Overlay de perspectiva

`lib/widgets/perspective_guides_overlay.dart`:
- Modos 0/1/2/3 pontos.
- VPs arrastáveis, normalizados 0..1; o pai recebe os pontos ao terminar o arraste ou trocar o modo.
- Guias persistidas em `scenes` (schema v7); sem valores salvos, usam os defaults do modo.
- Desenho por `CustomPainter`; integrado ao Modo Construtor no `SceneViewer`.

## Chão pela perspectiva (S4)

`lib/geometry/ground_plane.dart` + `SceneViewer`:
- Horizonte confirmado em `scenes.horizon_y`; sem valor salvo, deriva dos VPs (`vp1_y` no modo 1, média no modo 2/3) e cai para 0,5.
- **Chão ligado = `scenes.floor_y` não nulo.** Ligar o botão Chão no modo construtor grava `floor_y = horizonte atual`; desligar grava `floor_y = null`. Sem chão salvo, nada muda nos lugares antigos.
- A grade é só memória de edição (modo construtor); a escala/sombra usam `floor_y` persistido e valem também no visualizador.
- Escala do hotspot: `scale * g(y)` aplicado **só ao ícone**, onde `g(y) = clamp((y - floor_y) / (1 - floor_y), 0.5, 1)`; acima do horizonte, `scale` não muda. O rótulo mantém tamanho/legibilidade. O mínimo de 0,5 mantém o alvo de toque grande.
- **S4.2:** a escala/sombra só valem se `hotspots.on_ground = 1`; objeto flutuante mantém o tamanho original e não ganha sombra mesmo na cena com chão. O switch fica no diálogo de criação e no long-press de um hotspot no modo construtor.
- Sombra de contato: elipse suave atrás do hotspot (`IgnorePointer`, key `hotspot_ground_shadow_<id>`), centralizada sob a base do ícone pela largura real do hotspot; só abaixo do horizonte, com chão ligado e `on_ground = 1`; fica fora do `Column`.
- `groundDepth(y)`/`groundYFromDepth(depth)` são a base do S5.

## Andar na direção do ponto de fuga (S5)

`lib/geometry/ground_plane.dart` + `SceneViewer`:
- Só no modo visualização e com `floor_y != null`; o botão `walk_toggle_button` entra na AppBar e sair do modo zera `d`/olhar. O construtor desliga o andar.
- Avanço `d` em unidades de profundidade: `Z = 1 / (y - floor_y)`; objeto no chão escala por `Z / (Z - d)`. Em `d = 0` tudo fica idêntico ao S4. `dMax` é `Z` do objeto pousado mais próximo menos `passThreshold`, limitado a `0.5..6.0` (sem objetos pousados, `1.8`).
- `passThreshold = 0.05`: quando `Z - d` chega nesse limite, o objeto é "passado", some com `AnimatedOpacity` curta e fica `IgnorePointer`; recuar o traz de volta.
- Foto e objetos flutuantes usam meia-paralaxe: `1 + k * (d / dMax)`, com `k = 0.35`, em torno de `(vx, horizonte)`. `vx` é `vp1_x` no modo 1 e `0.5` nos modos 2/3.
- Posição no chão: `x' = vx + (x - vx) * Z/(Z-d)` e `y' = h + (y - h) * Z/(Z-d)`; o ícone reusa `groundScale(y)` multiplicada pelo mesmo fator, o que equivale à escala da profundidade nova. O rótulo continua sem escala.
- Controles: arraste vertical avança/recua (altura da tela = `dMax`), arraste horizontal olha dentro da margem da foto; barra `◀ Passo` / `Passo ▶` (`walk_step = 0.30`), `walk_bar` e `walk_distance_label`.
- Sem persistência da posição de caminhada e sem consulta ao banco por frame. Ao chegar ao limite, a barra mostra a distância e o botão desabilita.

## Portais de foto para ambiente (S5.1)

`SceneViewer` + `RoomScreen`:
- O dropdown de destino do portal lista cenas de foto e ambientes; ambientes aparecem com o sufixo discreto `· ambiente`. A cena de origem continua fora da lista.
- Tocar num portal cujo destino é foto abre outro `SceneViewer`; destino `type == 'environment'` abre `RoomScreen(sceneId: ...)`. A seta da AppBar volta para a tela de origem nos dois casos. O caminho inverso ambiente → foto/ambiente foi implementado no S7.2 pelas faces do molde.
- Portal órfão (destino excluído ou id inexistente) não quebra: mostra `[Destino não encontrado]` via `showIsekaiMessage` e mantém o hotspot.
- **Excluir um ambiente não limpa os portais que apontavam para ele.** A opção mais simples e segura foi deixar o hotspot como órfão: sem schema novo, sem escrita extra e com o aviso acima ao tocar. No S5.1 o mapa-múndi listava só fotos; o Passo C passou a incluir notas e links no grafo, mantendo lugares e estruturas.
- **S5.1 — horizonte do chão:** quando as guias mudam (fim do arraste ou troca de modo) e `floor_y != null`, o `SceneViewer` deriva o novo horizonte dos VPs e grava `floor_y` junto das guias numa única chamada `updateSceneGuides`; o desenho é atualizado no mesmo `setState`. Com `floor_y == null`, continua nulo.
- **S5.1 — mensagens e diálogo:** todos os avisos do `SceneViewer` usam `showIsekaiMessage` (`[ ... ]`); o controle “Pousado no chão” fica em linha com o switch e a explicação ocupa a largura total abaixo, tanto na criação quanto no long-press.

## Proposta histórica do v6 (já superada)

- **Ambiente = Scene com `type='environment'`**. Sem tabela `ambientes`. Justificativa: hub já lista scenes, portais (`targetSceneId`) já funcionam entre scenes, backup já cobre scenes.
- **Peças ficam em tabela nova `scene_parts`** (1:N com scenes).
- Hierarquia de "Mundos": ficou fora do v6; foi entregue no Passo B com schema **v16** (`worlds`/`folders` e `world_id`/`folder_id` em cenas e estruturas) e ampliada no Passo C com schema **v17**/backup **v13** para notas e percursos.
- **Sem warping no v6.** Recorte sobre molde será retangular (`Image` com `fit`). Warping continua Fase 3.
- Tabelas de recortes e vínculos empilhados: **fora do v6**. Recortes entram depois, com tabela própria.

## Ambientes e estruturas no hub (S8.1)

- O hub (`SceneListScreen`) mostra só **Ambientes** (`Scene.type == 'environment'`) e **Estruturas**. Cenas de foto (`type == 'image'`) ficam ocultas na lista, mas continuam no banco, no backup, nos portais e nas texturas; o mapa do universo continua listando fotos.
- A folha **Novo lugar** oferece só **Novo ambiente** e **Nova estrutura**. A criação por foto saiu da UI nesta fase.
- Ambiente usa ícone `Icons.meeting_room` e mostra as medidas (fallback 3 × 3 × 2,7 m quando nulos) no lugar da miniatura; tocar abre `RoomScreen(sceneId: id)`. Toque longo abre `environment_actions_dialog` com renomear/excluir.
- Estrutura mostra `kind` e a contagem de andares em `structure_tile_<id>`; tocar abre `StructureScreen(structureId: id)`. Ações de renomear/excluir ficam no toque longo.
- Exclusão de ambiente passa por `deleteScene`: numa única transação remove associações, memórias ligadas às `scene_parts` do ambiente, as próprias `scene_parts`, hotspots e a cena. **Não** reescreve `structure_blocks`; se o ambiente for usado, o diálogo avisa que ele aparece em N estrutura(s) e os blocos ficarão órfãos.
- Exclusão de estrutura apaga seus `structure_blocks` em transação e **nunca** apaga ambientes; desde S10.2 também limpa `link_kind`/`linked_structure_id` dos blocos de outras estruturas que apontavam para ela.
- `structure_blocks.scene_id` sem FK: excluir o ambiente deixa o bloco órfão, exibido como `[Ambiente não encontrado]`; só é possível remover o bloco.

## Estruturas e blocos (S8.1)

- `StructureBlock` é um ambiente empilhado em metros: `pos_x`/`pos_z` centrais, `pos_y` acumulado pela soma das alturas, `rot_y` em graus, `size_w/size_d/size_h` do ambiente e `sort_order` de baixo para cima.
- `addFloorBlock(structureId, sceneId)` copia `scenes.width/depth/height`; sem medidas usa **4 × 4 × 3 m**. O novo bloco entra no topo (`pos_y` = soma das alturas existentes) e recebe o próximo `sort_order`.
- `reorderStructureBlocks` valida a lista completa e recalcula `sort_order` e `pos_y` de baixo para cima.
- `shape` aceita caixa (`box`) para andares e `cylinder`/`cone`/`sphere`/`plane` para formas decorativas. Forma decorativa tem `scene_id` nulo, é exterior e não oferece `Entrar`; a aparência é `image_path` ou `color`, com fallback para a cor do molde.
- `StructureScreen` desenha uma lista vertical de cima para baixo (inverte a ordem do banco), mostra quantidade de andares e altura total, permite adicionar ambiente ou forma, mover para cima/baixo, editar/renomear e remover. Tocar num bloco com ambiente abre `RoomScreen(sceneId:)`; órfão só permite remover. Em S8.1 a lista era a única vista; S8.2 acrescenta a vista externa sem remover a lista; S8.3 acrescenta o menu ⋮ com o alternador e uma folha `+` com **Andar (ambiente)** e **Forma**.

## Ver a Estrutura por fora (S8.2)

- `StructureViewMode { list, outside }` é escolhido na abertura: Fora quando há pelo menos um bloco com ambiente existente, senão Lista; o botão `structure_view_toggle` alterna e `structure_reset_camera` redefine o enquadramento.
- `OrbitCamera` guarda `yaw`, `pitch`, `distance` e `target`. `yaw = 0°` olha de `-Z`, `yaw = 90°` de `+X`; `pitch` fica entre `-10°` e `80°`; `distance` respeita os limites derivados de `OrbitBounds`. O alvo cai no centro do viewport e o eixo y da tela aponta para baixo.
- `Structure3DView` usa um único `GestureDetector.onScaleUpdate` para pan e pinch; toque registra o ponto e `onTap` faz hit-test, sem abrir a folha durante arraste. A câmera fica no `StructureScreen`, então voltar de `RoomScreen` preserva o enquadramento.
- `boxOuterFaces` gera quatro paredes e o teto de cada caixa; o piso existe para cortes futuros, mas não é pintado. `OuterFace.corners` vai sempre de `[TL, TR, BR, BL]` visto de fora, com inversão horizontal em relação ao molde interno; paredes direita/esquerda usam origens/du opostos e o teto usa `FaceUvMapping(flipV: true)` para manter o topo da imagem voltado à frente.
- O painter ordena faces por profundidade (em S8.5.1 via `draw_order.dart`, por face/triângulo), descarta as de costas, desenha grid e sombra de contato, aplica `ImageShader`/`drawVertices` com subdivisão `6×6`, `FilterQuality.medium` e o mesmo recorte do plano próximo de `face_texture.dart`. Falha de leitura da imagem cai na cor do molde.
- `getAllSceneParts()` evita N consultas: `StructureScreen` carrega estrutura, blocos, cenas e peças com `Future.wait`.
- Tocar numa face abre `structure_block_sheet`: bloco com ambiente oferece `structure_enter_button` (`RoomScreen(sceneId:)`) e remoção; bloco órfão mostra `[Ambiente não encontrado]` e só permite remover. `structure_empty_hint` aparece na vista Fora sem andares.
- A abertura continua em Fora se houver ao menos um bloco com ambiente existente; estrutura vazia, só com formas ou com bloco órfão abre em Lista. O alternador `structure_view_toggle` fica no menu ⋮ e usa `structure_view_toggle_option`; `structure_reset_camera` aparece só na vista Fora.
- `RoomScreen` não foi refatorado; S8.2 não cria schema nem muda backup.

## Formas decorativas (S8.3)

- Schema **v11** acrescenta `shape`, `image_path` e `color` em `structure_blocks`; backup sobe para **v7**, incluindo imagens de formas no `.zip`.
- `lib/geometry/shape_meshes.dart` gera malhas triangulares para cilindro, cone, esfera e plano. `size_w × size_d × size_h` são metros; o plano usa `w × h` e ignora `d`. UV externa tem `u` para a direita e `v` para baixo quando a forma é vista de frente.
- `Structure3DView` desenha malhas com cor/imagem, sombra de contato e culling por face voltada à câmera; hit-test percorre triângulos frontais e abre `structure_block_sheet`. Enquanto as imagens carregam, `[Carregando imagens…]` aparece sobre a vista já desenhada, sem tela preta.
- `OrbitCamera.fitTo` enquadra a caixa com margem 1,35; limites de zoom derivam do raio (`mínimo` ≥ 1,5 e 1,2×raio; `máximo` ≥ 40 e 12×raio) para evitar cortes em estruturas pequenas.
- A folha da forma oferece rótulo, posição (`±0,5 m`), tamanho, giro (`±15°`), cor por `shape_color_<índice>` e `shape_image_button` com `ImagePicker`/`FileService`; o editor reusa a mesma folha. Andares mostram `[A aparência do ambiente vem do cômodo]`; formas mostram `[Formas são só exteriores]` e não têm `Entrar`.
- A lista usa ícone por forma e linha `Forma • Cilindro • L × P × A m`. A folha do bloco e a lista expõem `structure_edit_block_button`, removendo a edição por `rename_block_label_dialog` das formas.

## Tema e widgets reutilizáveis (passo A)

- `lib/theme/isekai_theme.dart` concentra a paleta azul-noite/dourado, o `ThemeData` (`buildIsekaiTheme`) e os widgets `IsekaiPlaceCard`, `IsekaiIconFrame`, `IsekaiOptionTile` e `showIsekaiMessage`. As telas herdam o tema; o hub unificado não espalha cores soltas.

## Notas anteriores

- Proposta anterior (07/12/2026): Mundo > Ambiente > Peças. Peça = tipo de molde, posição, medidas, recorte(s) opcionais empilhados, memória opcional. Tabelas candidatas: ambientes, peças, recortes, vínculos peça-recorte (com ordem de empilhamento) e vínculo peça-memória. Migração só acrescenta tabelas. Imagem sobre molde: mapeamento por malha subdividida.
- Proposta anterior (texto substituído): Ambiente = medidas + peças; cada peça com tipo, posição, cor padrão, imagem opcional e memória opcional. Peças como quadros vazios (chão/parede/teto/coluna etc.), configuráveis por formato e medida. Aplicação de imagem por peça e recorte de imagens arbitrárias. Persistência do quarto/ambiente e de suas memórias no banco. Portas/transições entre ambientes e remoção do parallax por giroscópio.
- Versão anterior deste documento descrevia apenas o modelo planejado inicial (4 tabelas sem colunas novas) e stack resumida; o conteúdo acima reflete o estado real observado no código em 532e758/85cdebc.
