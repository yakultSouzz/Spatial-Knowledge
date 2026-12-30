# Relatório 58b — C3.6b: Cérebro pseudo-3D e expandir/diminuir na StartGraphScreen

**Data:** 2026-12-30
**Ciclo:** 03
**Marco:** C3.6b
**Estado:** concluído (schema SQLite v20, backup `.zip` v16 e chaves públicas preservados)

## Fase 0 — Diagnóstico e base

- Base publicada: `origin/main` em `e7e7af4 C3.6a: docs e relatorio 58a`, árvore limpa.
- C3.6a já tinha removido o card e enriquecido a malha 2D, mas a captura real ainda mostrava um diagrama chapado e sem controle explícito de expandir/diminuir.
- A projeção reaproveita o mesmo motor leve do projeto: `OrbitCamera` e `Vec3` de `lib/geometry/orbit_camera.dart`, usados pela `Structure3DView`. A `StartGraphScreen` mantém sua própria composição visual e não altera `Structure3DView`/`RoomScreen`.

## Implementação realizada

- **Projeção pseudo-3D (`_GraphView`):** câmera orbital com distância fixa 3.6, `near = 0.25`, focal derivado da largura do viewport e `yStretch` para preservar a elipse do grafo. Cada nó recebe `nz` determinístico em `[-0.55, 0.55]` via `_stableHash(key)`. A projeção devolve posição, profundidade (`view.z`) e fator de atenuação atmosférica; o tamanho aparente dos nós/ornamentos também varia com a profundidade.
- **Yaw/pitch por arrasto:** arrasto com um dedo gira suavemente `yaw`/`pitch` (pitch limitado a `-8°..55°`); pinça e pan continuam com dois dedos, preservando o gesto existente. O toque simples continua selecionando/limpando seleção.
- **Profundidade nos elementos neurais:** os 3 anéis orbitais são polilinhas 3D com 48 segmentos e ondulação Z; os 9 filamentos orbitais e as arestas/malha reais usam curvas quadráticas 3D com `bend`/`lift`; os 26 nós decorativos têm Z próprio. O cérebro ganhou camadas em Z: silhueta traseira (`-0.42`), tronco (`-0.12`), silhueta principal (`0`), cerebelo (`0.10`), silhueta frontal (`0.30`), sulcos em `-0.18/0.08/0.28`, dobras do cerebelo (`0.16`) e fissura (`0.34`). Nós, ornamentos e sulcos são desenhados do mais distante para o mais próximo, com atenuação atmosférica por profundidade.
- **Expandir / diminuir / redefinir:** controles discretos no canto superior direito do canvas, com alvos de 44 dp: `start_graph_zoom_in`, `start_graph_zoom_out` e `start_graph_zoom_reset`. O zoom usa fator 1,18, limite `0.65..2.4`, e o reset volta escala, pan, yaw e pitch aos padrões. Ao expandir, os anéis/nós orbitais recebem leve dispersão radial adicional (`1 + (scale - 1) * 0.18`, limitada a `0.88..1.35`), além da escala normal do grafo. Todo o estado é apenas em memória.
- **Rótulos mais limpos:** em escala normal (`< 1.35`) os nós não selecionados/focados usam micro-marcadores circulares de 7 dp (sem texto), reduzindo a poluição no centro; rótulos completos curtos aparecem apenas no nó selecionado/focado ou quando `scale >= 1.35`, com anticolisão. Abaixo de `scale < 0.75` os micro-marcadores somem, exceto o nó selecionado/focado. A chave pública `start_graph_label_*` é preservada tanto no rótulo completo quanto no micro-marcador.
- **Preservação de contrato:** todas as chaves existentes (`start_graph_enter_button`, `start_graph_open_hub`, `start_graph_open_map`, `start_graph_refresh`, `start_graph_node_*`, `start_graph_mini_card`, `start_graph_card_*`, `start_graph_focused_indicator`, contagens, título e chaves de Hub/Mapa Livre/RoomScreen/StructureScreen) permanecem. Schema v20 e backup v16 não foram tocados.

## Testes e verificação

- `~/flutter/bin/dart format lib/screens/start_graph_screen.dart test/start_graph_screen_test.dart`: aplicado.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 99.3s)`.
- `git diff --check`: limpo.
- `test/start_graph_screen_test.dart`: **10 testes verdes em 360×640**, incluindo:
  - nós reais, resumo, controles de zoom presentes e alvos ≥ 44 dp;
  - micro-marcadores no lugar de rótulos completos em escala normal;
  - rótulos somem no zoom baixo e voltam no nó selecionado;
  - expandir aumenta a distância radial do nó, diminuir reduz e reset restaura a visão;
  - arrasto com um dedo gira yaw/pitch e mantém a projeção por profundidade sem exceção;
  - zoom maior mostra rótulos completos e a seleção mantém o rótulo completo;
  - mini-cartão/foco/abertura, CTA vazio→Hub, CTA última cena→`RoomScreen` e atalhos Hub/Mapa Livre continuam verdes.
- Regressões em partes com `--concurrency=1`:
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/build_mode_test.dart`: 19 verdes.
  - `test/walk_mode_test.dart`: 10 verdes (reexecutado isoladamente; a execução combinada build+walk excedeu o timeout do shell após o build).
  - `test/widget_test.dart`: 41 verdes.
- Total desta rodada: **5 arquivos, 82 testes verdes**. A suíte completa em processo único não foi executada no Termux.

## O que não foi verificado

- **Aparelho físico:** não houve captura/validação visual e tátil do cérebro pseudo-3D, da rotação, da dispersão radial, dos micro-marcadores ou da legibilidade dos rótulos em tela real.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.6b não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.6 e C3.6a.
