# Relatório 58h — C3.6h: OrbitCamera/Vec3, cérebro em 3 camadas volumétricas e projeção única na StartGraphScreen

**Data:** 2027-01-02
**Ciclo:** 03
**Marco:** C3.6h
**Estado:** concluído (schema SQLite v20, backup `.zip` v16, importação/exportação v1–v16, dependências e chaves públicas preservados)

## Fase 0 — Diagnóstico da retomada

- Base publicada de referência: `origin/main` em `a6a3307 C3.6g: docs e relatorio 58g`, com `main` sincronizada e sem commits locais à frente.
- `git stash list` vazio.
- A C3.6g havia substituído `OrbitCamera`/`Vec3` por `_BrainTransform`, um projetor 2D com achatamento, rotação e paralaxe aproximados por `sin(yaw)`/`sin(pitch)`. O resultado mantinha os nós ancorados, mas o cérebro continuava uma silhueta plana (um único `Path` em z fixo) e o tronco podia alongar visualmente em zoom/pan por não compartilhar uma câmera perspective real.
- A malha de 182 pontos, os 43 feixes, as arestas e os conectores eram recalculados a cada tique do `AnimationController` de pulso (60 fps), alocando `Path`/`Paint`/listas repetidamente, e o contorno/sulcos/cerebelo/tronco eram reconstruídos por completo a cada `paint`.
- Não havia camadas de profundidade anatômica: silhueta, sulcos, cerebelo, estrias e tronco viviam todos no mesmo plano, sem oclusão nem atenuação por distância.

## Implementação realizada

### 1. Retorno de `OrbitCamera`/`Vec3` em `_StartCameraTransform`

- `lib/screens/start_graph_screen.dart` volta a importar `package:ske/geometry/orbit_camera.dart`.
- `_BrainTransform` foi substituído por `_StartCameraTransform` (`lib/screens/start_graph_screen.dart`), que cria por frame uma `OrbitCamera` real com:
  - `yaw`/`pitch` internos em radianos (`_startDefaultYaw = 0`, `_startDefaultPitch ≈ 14°`, `yaw ∈ [-0,65; 0,65]`, `pitch ∈ [-0,18; 0,35]`) convertidos para graus ao construir a câmera;
  - `distance = 4,2`, `target = Vec3(0, -0,02, 0)`, `bounds = OrbitBounds(Vec3(-1,15,-1,15,-1,15), Vec3(1,15,1,15,1,15))`, `near = 0,25`;
  - `zoom` com piso `0,82` e `baseUnit = max(rawUnit × zoom, rawUnit × 0,90)`, com `rawUnit = min(largura × 0,36, altura × 0,34)`;
  - `focal = baseUnit × 4,2`, de modo que o cérebro e os nós compartilham exatamente a mesma câmera e o mesmo enquadramento.
- `projectWorld(x, y, z)` mapeia as coordenadas normalizadas (x à direita, y para baixo, z para o observador) para `Vec3(x, -y, -z)` e delega para `OrbitCamera.project`; o pan continua somado em espaço de tela.
- `project(nx, ny, nz)` devolve `_ProjectedPoint` com `depth = camera.viewPoint(Vec3).z` (maior = mais longe), `fadeForDepth` reescalado em torno da distância nominal (`t = ((depth - (4,2 - 0,75)) / 1,5).clamp(0, 1)`, `fade = 1 - 0,3 t`) e `sizeForDepth` com `1 - ((depth - 4,2).clamp(-1, 1)) × 0,12`.
- Arrasto de um dedo passa a usar `0,0061 rad/px` em yaw e `-0,0044 rad/px` em pitch, com clamps nos limites radianos; pinça/pan e reset preservam escala, offset, yaw e pitch.
- Todos os pontos de contato foram migrados: `_buildGraph` (posições e projeções dos nós), `_layoutNodeLabels`, `_focusConnections`, centrais de halos, malha, feixes, conectores, arestas, camadas do cérebro e `_StartGraphPainter.shouldRepaint`.

### 2. Cérebro em 3 camadas volumétricas

- `_BrainLayers` (cacheado por instância de pintor) projeta a geometria normalizada com a mesma `_StartCameraTransform` em três planos de profundidade:
  - **posterior (`z = -0,22`)**: silhueta cortical recuada (leve escala/deslocamento), preenchimento e contorno atenuados e 7 estrias de cerebelo com alpha reduzido (`0,12–0,22`);
  - **média (`z = 0,0`)**: silhueta lateral principal (frontal à esquerda, occipital à direita) com preenchimento em gradiente, sulcos/giros internos recortados por `clipPath`, fissura Sylvian, sulco central, arco parieto-occipital, 12 giros, cerebelo encaixado com contorno duplo e tronco encefálico curto integrado à base (traço externo em alpha `0,28`, sem alongamento por zoom/pan);
  - **anterior (`z = +0,22`)**: realce sutil do contorno frontal (4 primeiros segmentos cúbicos da silhueta) em dois traços de baixa opacidade.
- A ordem de desenho é sempre da menor para a maior profundidade normalizada (posterior → média → anterior → malha → conectores → arestas → nós), e os nós continuam ordenados do mais distante para o mais próximo.
- O tronco foi encurtado (base em `y ≈ 0,70` no caminho e `0,30..0,66` nos pontos da malha), removendo a cauda longa que parecia esticar.

### 3. Geometria normalizada cacheada

- As curvas da anatomia (silhueta cortical, cerebelo, tronco, 12 giros, Sylvian, sulco central, arco parieto-occipital e estrias) foram movidas para especificações normalizadas em cache (`_cerebrumCubics`, `_cerebellumCubics`, `_brainstemCubics`, `_gyriCurves`, `_sulcusSpecs`).
- `_BrainLayers`, `_MeshPlan` e `_GraphCurvePlan` são construídos uma única vez por pintor e reutilizados a cada tique do pulso, eliminando a reconstrução de `Path`, projeções de malha, feixes, conectores e arestas em 60 fps.
- `_MeshPlan` projeta os 182 pontos, ordena os feixes e arestas por profundidade uma vez por transformação; `_GraphCurvePlan` cacheia conectores nó–malha, malha de vizinhos e curvas das arestas reais.

### 4. Enquadramento, nós e rótulos preservados

- Halos central e de núcleo passam a ser ancorados em `projectWorld(0, 0, 0)` e dimensionados por `rawUnit`/`zoom` (com piso `0,90`), deixando de parecer discos soltos ao girar ou aplicar pan.
- Nós em repouso continuam em modo sinapse/joia (núcleo `3,5–5,0 dp`, anel `1,1 px` alpha `≤ 0,55`, halo `≤ 0,16`, alvo de toque `44×44 dp`); seleção/foco/zoom `≥ 1,35` mantêm destaque de anéis/arestas, rótulo completo e mini-cartão.
- Rótulos em repouso mantêm margem mínima de `12 px` e recuo direito de `68 px`; a anticolisão e o truncamento não mudaram.
- Chaves públicas preservadas: `start_graph_zoom_in`, `start_graph_zoom_out`, `start_graph_zoom_reset`, `start_graph_enter_button`, `start_graph_open_hub`, `start_graph_open_map`, `start_graph_refresh`, `start_graph_node_*`, `start_graph_label_*`, `start_graph_mini_card`, `start_graph_card_*`, `start_graph_focused_indicator` e todas as chaves de Hub, Mapa Livre, `RoomScreen` e `StructureScreen`.

## Testes e verificação

- `~/flutter/bin/dart format --output=none --set-exit-if-changed lib/screens/start_graph_screen.dart test/start_graph_screen_test.dart`: `Formatted 2 files (0 changed)`.
- `git diff --check`: limpo.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 51.6s)`.
- `test/start_graph_screen_test.dart`: **15 testes verdes** em `360×640`, incluindo:
  - sem overflow, nós contidos no `Rect` do canvas e rótulos com margem de `12 px`/recuo de `68 px`;
  - novo teste de arrasto extremo (`+600`, `-1200`, `+600`, `-1200 px`) confirmando que os clamps de yaw/pitch mantêm nós e rótulos contidos e sem exceção;
  - ocultação de rótulos em zoom baixo e retorno no nó selecionado;
  - `zoom_in`, `zoom_out` (8 toques) e `zoom_reset` com contenção;
  - rotação yaw/pitch e orientação vertical no reset/rotação;
  - alvos de `44 dp`, mini-cartão, foco de conexões, rótulo completo/opaco, CTA e atalhos.
- Regressões em partes com `--concurrency=1`:
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/walk_mode_test.dart`: 10 verdes.
  - `test/build_mode_test.dart`: 19 verdes.
  - `test/widget_test.dart`: 41 verdes.
- Total verificado nesta rodada: **5 arquivos, 87 testes verdes**.
- A suíte completa em processo único não foi executada no Termux (orientação de testar em partes).

## O que não foi verificado

- **Aparelho físico:** não houve validação visual/tátil em tela real das três camadas do cérebro, da câmera orbital em `OrbitCamera`, dos clamps de yaw/pitch, do encurtamento do tronco, do cache de geometria ou da fluidez em 60 fps.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push da C3.6h não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.5, C3.6–C3.6g.
