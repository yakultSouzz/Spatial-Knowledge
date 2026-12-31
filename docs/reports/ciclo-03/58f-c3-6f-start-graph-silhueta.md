# Relatório 58f — C3.6f: Silhueta anatômica explícita de cérebro na StartGraphScreen

**Data:** 2026-12-31
**Ciclo:** 03
**Marco:** C3.6f
**Estado:** concluído (schema SQLite v20, backup `.zip` v16, dependências e chaves públicas preservados)

## Fase 0 — Diagnóstico e base

- Base publicada: `origin/main` em `51e2461 C3.6e: docs e relatorio 58e`, árvore limpa.
- A validação visual real da C3.6e mostrou um “ovo/esfera lisa azulada” com um “rabisco roxo” solto (cerebelo) e “fios finos” (tronco encefálico), apesar da malha cortical densa.
- Causa no código anterior:
  - `_paintBrain` desenhava o córtex a partir de `_corticalContourPath`, um contorno suave derivado da projeção de um elipsoide em 72 passos, sem silhueta lateral anatômica explícita (frontal, parietal, occipital, temporal e concavidade cerebellar).
  - O cerebelo e o tronco eram apenas curvas abertas de `_BrainMesh.curves` (`_drawAnatomyCurve`), sem preenchimento, sem recorte e sem conexão anatômica com a base do cérebro, produzindo rabiscos/fios finos.
  - Os giros/sulcos eram traços 3D soltos sobre o elipsoide, sem clipping pela silhueta cortical.
- A C3.6f atua somente na composição visual da `StartGraphScreen`, preservando `OrbitCamera`/`Vec3`, schema v20, backup v16, dependências e chaves públicas.

## Implementação realizada

- **Removidos do caminho antigo:** `_corticalContourPath`, `_drawAnatomyCurve`, `_smoothClosedOffsets`, `_smoothOpenOffsets`, `_BrainCurve`, `_BrainMesh.curves`, `_buildCurves` e `_surfacePoint`. `_BrainMesh` mantém 182 pontos, k-NN k=3/limite `0,30` e 43 feixes para a malha subordinada do grafo.
- **Silhueta cortical explícita (`_buildCerebrumSilhouette`, `lib/screens/start_graph_screen.dart:1898`):** `Path` fechado com `cubicTo` em coordenadas normalizadas `[-1, 1]` (frontal à esquerda, occipital à direita, parietal no topo, base/temporal embaixo), partindo de `(-0.92, 0.08)`, subindo pela frontal até `(-0.62, -0.58)`, arco superior com ondulações de giros até `(0.38, -0.56)`, occipital até `(0.90, -0.02)`, base posterior `(0.62, 0.34)`, concavidade cerebellar até `(0.10, 0.32)`, polo temporal `(-0.42, 0.42)` e retorno à frontal. Elimina o contorno de círculo/elipsoide liso.
- **Cerebelo encaixado (`_buildCerebellumPath`, `lib/screens/start_graph_screen.dart:1930`):** `Path` fechado em meia-lua/concha em `x 0.08..0.68`, `y 0.24..0.64`, preenchido com gradiente índigo/roxo, contorno duplo suave e `clipPath` próprio. `_buildCerebellumStriations` (`lib/screens/start_graph_screen.dart:1951`) gera 7 estrias curvas paralelas (`cubicTo`, `strokeWidth 1,0`, alpha `0,28..0,48`, ciano/azul), recortadas pelo contorno do cerebelo para não vazarem.
- **Tronco encefálico coeso (`_buildBrainstemPath`, `lib/screens/start_graph_screen.dart:1980`):** `Path` fechado com ponte arredondada e bulbo afilando em `x -0.08..0.14`, `y 0.28..0.82`, nascendo dentro da base do cérebro e à frente do cerebelo; preenchimento com gradiente vertical de alpha `0,16` para `0,02` e borda dupla suave (`strokeWidth 1,1`, alpha `0,45`).
- **Giros e sulcos internos (`_buildCortexSulci`, `lib/screens/start_graph_screen.dart:2008`):** classe `_BrainSulcus` (`lib/screens/start_graph_screen.dart:2444`) lista 14 curvas em S com `cubicTo` — fissura Sylvian de `(-0.78, 0.14)` a `(0.12, -0.02)` (`strokeWidth 1,4`, alpha `0,55`), sulco central de `(-0.04, -0.58)` a `(-0.18, -0.02)` (`strokeWidth 1,2`, alpha `0,42`) e 12 giros/sulcos em frontal, parietal, occipital e temporal (alpha `0,22..0,38`, halo `strokeWidth 3,5`, alpha `0,08`). Tudo desenhado sob `canvas.clipPath(cerebrumPath)`.
- **Pseudo-3D controlado (`_paintBrain`, `lib/screens/start_graph_screen.dart:1701`):** origem pela projeção `view.project(0, 0, 0)`, `unit = min(largura * 0,27, altura * 0,30) * view.scale`, centro ajustado em `y = -0,02 * unit`, `horizontal = 1 - 0,11 * |yaw|`, `vertical = 1 + 0,025 * pitch`, rotação `-0,028 * pitch + 0,012 * yaw`, com paralaxe diferencial para sulcos, cerebelo (`0,045/0,012`) e tronco (`0,018`). Pitch permanece limitado para não separar nem achatar a silhueta.
- **Hierarquia do grafo:** arestas reais em repouso passam a alpha `0,12` (`lib/screens/start_graph_screen.dart:2266`), mantendo `0,32` em zoom alto e `0,62` em seleção/foco; conectores, malha e feixes já ficavam em `<= 0,12`. Nós, rótulos, mini-cartão, alvos de 44 dp, destaque em seleção/foco/zoom `>= 1,35`, piso de zoom `0,82`, `360×640` sem overflow e todas as chaves públicas foram preservados.

## Testes e verificação

- `~/flutter/bin/dart format lib/screens/start_graph_screen.dart test/start_graph_screen_test.dart`: `Formatted 2 files (0 changed)`.
- `git diff --check`: limpo.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 59.1s)`.
- `test/start_graph_screen_test.dart`: **14 testes verdes em 360×640**, incluindo nova asserção de proporção lateral na rotação (`lateralAspect` entre `0,45` e `2,8`), além de sem overflow, alvos de 44 dp, zoom/reset, foco/mini-cartão e rótulos em repouso/foco.
- Regressões em partes com `--concurrency=1` (execuções individuais e em pares com timeout adequado):
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/build_mode_test.dart`: 16 verdes.
  - `test/walk_mode_test.dart`: 10 verdes.
  - `test/widget_test.dart`: 39 verdes.
- Total verificado nesta rodada: **5 arquivos, 81 testes verdes**.
- O runner do Flutter no Termux apresentou interrupções `Bad state: Cannot close sink while adding stream` / `did not complete` durante recompilação e processos longos, sem falha de asserção; os testes afetados foram reexecutados em grupos menores/pares e passaram. A suíte completa em processo único não foi executada.

## O que não foi verificado

- **Aparelho físico:** não houve nova validação visual/tátil da silhueta lateral explícita, do cerebelo estriado recortado, do tronco coeso, dos giros/sulcos internos, da paralaxe e da fluidez em tela real.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push da C3.6f não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.6, C3.6a, C3.6b, C3.6c, C3.6d e C3.6e.
