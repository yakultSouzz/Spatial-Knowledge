# Relatório 58e — C3.6e: Anatomia cerebral detalhada e hierarquia visual na StartGraphScreen

**Data:** 2026-12-31
**Ciclo:** 03
**Marco:** C3.6e
**Estado:** concluído (schema SQLite v20, backup `.zip` v16, dependências e chaves públicas preservados)

## Fase 0 — Diagnóstico e base

- Base publicada: `origin/main` em `eb10eea C3.6d: docs e relatorio 58d`, árvore limpa.
- A C3.6d deixou a malha cortical mais densa, mas a leitura em tela ainda mostrava fatias/arames verticais paralelos no giro, casca anatômica sem definição suficiente e nós/rótulos competindo com o cérebro.
- A C3.6e atua somente na composição visual e na hierarquia da `StartGraphScreen`, reaproveitando `OrbitCamera`/`Vec3`, sem alterar schema, backup, dependências, chaves públicas ou outras telas.

## Implementação realizada

- **Contorno cortical contínuo em 2 passes:** removidas as três silhuetas em camadas Z (trás/meio/frente) e os antigos sulcos 2D. `_paintBrain` agora desenha um único contorno cortical 3D orientado à câmera (`_corticalContourPath`), calculado com `camera.right/up`, `Vec3` e `camera.project` em 72 passos e fechado com curvas suaves. O traço usa um halo discreto (`strokeWidth 8`, alpha 0,12) e um núcleo principal (`strokeWidth 0,68`, alpha 0,68), com preenchimento radial sutil (alpha 0,09/0,025).
- **Curvas anatômicas contínuas (`_BrainMesh.curves`):** adicionada `_BrainCurve` (`points`, `kind`) e curvas estáticas cacheadas na malha:
  - 8 giros por hemisfério (2 frontais, 2 parietais, 2 occipitais e 2 temporais) desenhados como curvas 3D contínuas sobre o elipsoide com dobras suaves;
  - 1 sulco central e 1 fissura Sylvian por hemisfério como referências anatômicas contínuas;
  - 4 estrias de cerebelo por hemisfério acompanhando a base posterior-inferior;
  - 2 contornos laterais do tronco encefálico com afilamento orgânico entre `y = 0,27` e `y = 0,75`;
  - total de 30 curvas, projetadas por `view.project`, ordenadas de trás para frente e desenhadas por `_drawAnatomyCurve` com cores/opacidades próprias (giros ciano, sulco central ouro, Sylvian ciano, cerebelo `_startNote`, tronco ouro).
  - A antiga lista de fatias/sulcos e os helpers de camadas foram removidos; suavização usa `_smoothOpenOffsets`/`_smoothClosedOffsets`.
- **Malha e conectores mais discretos:** mantidos 182 pontos, k-NN k=3/limite 0,30 e 43 feixes. Feixes radiais ficaram em largura 0,50/alpha 0,085; arestas k-NN em largura 0,50/alpha 0,070–0,085 (≤ 0,14); pontos em alpha 0,30, halo 0,075 e núcleo menor (`glowRadius 18`, gradientes/brilho reduzidos). Conectores de nós ficam em alpha 0,12 no repouso (≤ 0,14) e 0,42 em destaque.
- **Hierarquia de nós, arestas e rótulos:**
  - `_paintEdges`: `emphasisKey = focusedKey ?? selectedKey`; arestas reais em repouso com alpha 0,19, largura 0,72 e glow 2,0; em zoom alto 0,32/1,0/3,2; em seleção/foco 0,62/1,35/5,5; inativas 0,07/0,75/2,4.
  - `_paintNodes`: mesmo critério de ênfase; em repouso raio visual 0,90, halos menores/menos opacos e alpha base 0,82; seleção/foco/zoom alto restauram destaque forte e anéis dourados; indicador focado preservado.
  - `_NodeLabelLayout` ganhou `opacity`; micro-rótulos em repouso usam fonte 8,0 (`w500`), largura 80–86, altura 14 e alpha 0,46, com fundo 0,52 e borda 0,12; micro-marcadores compactos ficam em alpha 0,50. O widget aplica `Opacity`.
  - Seleção/foco ou zoom `>= 1,35` exibem rótulo completo com alpha 1,0, mini-cartão e conexões destacadas; alvos de toque de 44 dp e chaves públicas foram preservados.
- **Limites e ergonomia preservados:** 360×640 sem overflow, piso de zoom 0,82, pitch `-4°..34°` sem achatamento extremo, rotação/reset sem inversão de topo.

## Testes e verificação

- `~/flutter/bin/dart format lib/screens/start_graph_screen.dart test/start_graph_screen_test.dart`: aplicado.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 71.6s)`.
- `test/start_graph_screen_test.dart`: **14 testes verdes em 360×640**, com novas verificações de opacidade discreta dos rótulos em repouso (≤ 0,6), restauração para alpha 1,0 no zoom/seleção, mini-cartão e 44 dp, além de rotação/reset e ausência de overflow.
- Regressões em partes com `--concurrency=1`:
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/walk_mode_test.dart`: 10 verdes.
  - `test/build_mode_test.dart`: 16 verdes (grupos e reexecuções individuais quando o runner do Termux foi interrompido).
  - `test/widget_test.dart`: 39 verdes (grupos e reexecuções individuais quando o runner do Termux foi interrompido).
- Total verificado nesta rodada: **5 arquivos, 81 testes verdes**.
- O runner do Flutter no Termux apresentou novamente interrupções do tipo `Bad state: Cannot close sink while adding stream` / `did not complete` em processos longos, sem falha de asserção; os testes afetados foram reexecutados individualmente e passaram. A suíte completa em processo único não foi executada.

## O que não foi verificado

- **Aparelho físico:** não houve nova validação visual/tátil do contorno cortical contínuo, das curvas de giros/sulcos/fissura/cerebelo/tronco, da hierarquia de nós/rótulos e da fluidez em tela real.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push da C3.6e não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.6, C3.6a, C3.6b, C3.6c e C3.6d.
