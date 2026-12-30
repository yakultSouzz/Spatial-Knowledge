# Relatório 58a — C3.6a: Refino visual da StartGraphScreen

**Data:** 2026-12-30
**Ciclo:** 03
**Marco:** C3.6a
**Estado:** concluído (sem alterar schema SQLite v20, backup `.zip` v16 ou chaves públicas)

## Fase 0 — Diagnóstico

- Base publicada: `origin/main` em `daceb7d C3.6: docs e relatorio 58`, árvore limpa.
- A captura real no aparelho mostrou divergência em relação ao mockup aprovado: grafo preso em card retangular, silhueta simples sem detalhe neural, poucos elementos visuais e ausência de rótulos nos nós.
- Escopo mantido: refino visual da `StartGraphScreen`, preservando toda a lógica de dados, navegação, mini-cartão, chaves públicas e contratos de schema/backup.

## Implementação realizada

- **Canvas sem moldura:** removidos o `Container` com borda/fundo de card e o padding lateral do grafo. A tela ganhou um fundo próprio (`_StartBackdropPainter`) com gradiente azul-noite profundo, glow radial ciano/violeta e vinheta; o grafo ocupa a área central de borda a borda.
- **Malha neural mais rica:** `_StartGraphPainter` passou a desenhar silhueta lateral de cérebro com contorno orgânico (lobos), tronco encefálico, cerebelo, 12 sulcos/dobras, 3 dobras de cerebelo, fissura lateral, halo central suave, 3 anéis orbitais, 26 nós decorativos secundários de baixa opacidade e 9 feixes orbitais curvos. As conexões reais e a malha de vizinhos agora usam curvas quadráticas com feixe/glow; o repaint continua dirigido por um único `AnimationController` para manter 60 fps.
- **Nós reais mais expressivos:** estruturas em ouro, ambientes em ciano e notas em violeta suave (`_startNote`), com halo, anel externo, brilho interno e destaque pulsante em favoritos/recentes; seleção/foco usam anéis dourados. Os alvos de toque de 44 dp (`start_graph_node_*`) foram preservados.
- **Rótulos discretos:** rótulos em pílula (`start_graph_label_<tipo>_<id>`) com truncamento em 13 caracteres, cor do tipo, fundo escuro translúcido e posicionamento com evitar de colisão guloso. Em zoom baixo (`scale < 0.86`) os rótulos não selecionados somem; o nó selecionado/focado mantém o rótulo forçado. Os rótulos não interceptam toque (`IgnorePointer`).
- **Hierarquia do topo/rodapé:** cabeçalho mais discreto (título 18 px, menos padding) e resumo compacto em linha única `N estruturas · N ambientes · N conectados` reposicionado imediatamente acima do CTA `ENTRAR / START`, mantendo as chaves `start_graph_count_structures`, `start_graph_count_environments` e `start_graph_count_connected`.
- **Chaves preservadas:** `start_graph_enter_button`, `start_graph_open_hub`, `start_graph_open_map`, `start_graph_refresh`, `start_graph_node_*`, `start_graph_mini_card`, `start_graph_card_*`, `start_graph_focused_indicator` e todas as chaves de Hub/Mapa Livre/RoomScreen/StructureScreen seguem intactas.

## Testes e verificação

- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 68.4s)`.
- `git diff --check`: limpo.
- `test/start_graph_screen_test.dart`: **7 testes verdes em 360×640** — inclui verificação de rótulos/nós, alvo de 44 dp, proximidade do resumo com o CTA, mini-cartão/foco/abertura, CTA vazio→Hub, CTA última cena→`RoomScreen`, atalhos Hub/Mapa Livre e novo teste de ocultação de rótulo em zoom baixo com retorno no nó selecionado.
- Regressões em partes com `~/flutter/bin/flutter test --no-pub --concurrency=1`:
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/build_mode_test.dart` + `test/walk_mode_test.dart`: 29 verdes (19 + 10).
  - `test/widget_test.dart`: 41 verdes.
- Total desta rodada: **5 arquivos, 79 testes verdes**. A suíte completa em processo único não foi executada no Termux.

## O que não foi verificado

- **Aparelho físico:** não houve nova captura/validação visual e tátil do refino no aparelho; a aderência ao mockup ainda precisa ser conferida em tela real, incluindo densidade da malha, legibilidade dos rótulos, brilho/contraste e fluidez do pulso.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.6a não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.5 e C3.6.
