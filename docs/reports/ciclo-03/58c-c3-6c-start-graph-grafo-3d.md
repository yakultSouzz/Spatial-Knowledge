# Relatório 58c — C3.6c: Orientação corrigida e cérebro em grafo volumétrico

**Data:** 2026-12-30
**Ciclo:** 03
**Marco:** C3.6c
**Estado:** concluído (schema SQLite v20, backup `.zip` v16, dependências e chaves públicas preservados)

## Fase 0 — Diagnóstico e base

- Base publicada: `origin/main` em `edf8ace C3.6b: docs e relatorio 58b`, árvore limpa.
- O vídeo real (`video_1.mp4`) mostrou três problemas: cérebro/projeção de cabeça para baixo, anéis 2D dominando sobre a malha e encolhimento estreito ao diminuir o zoom.
- A correção reaproveita `OrbitCamera`/`Vec3` de `lib/geometry/orbit_camera.dart`, sem novas dependências e sem alterar `Structure3DView`, `RoomScreen`, schema ou backup.

## Implementação realizada

- **Orientação Y/pitch corrigida:** `_GraphView.project` agora nega `ny` ao montar o `Vec3` (`-ny * yStretch * scale`), aproveitando o eixo `+Y` para cima da `OrbitCamera` e a projeção `height / 2 - view.y / view.z * focal`. Os pontos superiores do cérebro (lobos) ficam em cima, e cerebelo/tronco ficam embaixo no reset (`yaw = 0`, `pitch = 14°`) e durante a rotação por arrasto; o reset restaura a orientação.
- **Malha cerebral em grafo volumétrico (`_BrainMesh`):** removidos os anéis orbitais 2D e os 26 ornamentos circulares que dominavam a cena. Uma malha determinística (seed 3606) com 80 pontos 3D distribui hemisférios cerebrais (2 × 26), lobos temporais (2 × 5), cerebelo (2 × 6, `kind = 1`) e tronco encefálico (6, `kind = 2`). As arestas conectam os 2 vizinhos mais próximos de cada ponto (limite de distância 0,62), formando uma nuvem/malha volumétrica de pontos e arestas. A silhueta em camadas Z foi mantida como contorno discreto de fundo.
- **Profundidade, paralaxe e atenuação:** pontos e arestas da malha são projetados pela `OrbitCamera` a cada quadro, ordenados do mais distante para o mais próximo e atenuados por `fade` conforme a profundidade. O tamanho aparente dos pontos também varia com a profundidade.
- **Nós reais conectados à malha:** cada nó recebe `meshIndex` do ponto 3D mais próximo; em `_paintNodeConnectors` são desenhadas curvas 3D com brilho entre o nó real (estrutura/ambiente/nota) e o ponto correspondente da malha, com fade e destaque quando selecionado/focado. As arestas reais e a malha de vizinhos continuam em curvas 3D com `bend`/`lift` e atenuação.
- **Zoom/enquadramento:** escala mínima elevada de `0,65` para `0,82`, evitando o colapso em faixa estreita; `start_graph_zoom_out` respeita esse piso e `start_graph_zoom_reset` restaura escala `1,0`, pan zero, yaw `0` e pitch `14°`. O limiar de micro-marcadores passou para `0,86`, mantendo a ocultação em zoom baixo.
- **Rótulos focados:** nós selecionados/focados usam até 28 caracteres e largura de texto até `min(200, viewport.width - 24)`, reduzindo truncamento excessivo; rótulos completos não focados continuam com 13 caracteres e anticolisão. Micro-marcadores e chaves `start_graph_label_*` permanecem.
- **Chaves e contratos:** todas as chaves públicas existentes foram preservadas, incluindo `start_graph_zoom_in/out/reset`, nós, rótulos, mini-cartão, CTA, atalhos e chaves de Hub/Mapa Livre/RoomScreen/StructureScreen.

## Testes e verificação

- `~/flutter/bin/dart format lib/screens/start_graph_screen.dart test/start_graph_screen_test.dart`: aplicado.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 71.5s)`.
- `git diff --check`: limpo.
- `test/start_graph_screen_test.dart`: **13 testes verdes em 360×640**, incluindo:
  - orientação vertical não invertida no reset e após rotação yaw/pitch;
  - `zoom_out` repetido respeita o piso sem colapsar e reset restaura largura/altura;
  - nó focado com nome longo mostra rótulo completo sem truncamento excessivo;
  - controles de zoom em 44 dp, dispersão radial, rotação/profundidade, micro-marcadores, zoom baixo, mini-cartão, CTA e atalhos.
- Regressões em partes com `--concurrency=1`:
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/build_mode_test.dart`: 19 verdes.
  - `test/walk_mode_test.dart`: 10 verdes.
  - `test/widget_test.dart`: 41 verdes.
- Total desta rodada: **5 arquivos, 85 testes verdes**. A suíte completa em processo único não foi executada no Termux.

## O que não foi verificado

- **Aparelho físico:** não houve nova captura/validação visual e tátil do cérebro em grafo volumétrico, da orientação corrigida, da paralaxe/atenuação, do piso de zoom ou dos rótulos focados em tela real.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.6c não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.6, C3.6a e C3.6b.
