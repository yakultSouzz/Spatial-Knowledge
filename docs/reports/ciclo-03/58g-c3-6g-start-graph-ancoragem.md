# Relatório 58g — C3.6g: Espaço único de transformação, ancoragem exata dos nós e acabamento anatômico na StartGraphScreen

**Data:** 2027-01-02
**Ciclo:** 03
**Marco:** C3.6g
**Estado:** concluído (schema SQLite v20, backup `.zip` v16, importação/exportação v1–v16, dependências e chaves públicas preservados)

## Fase 0 — Diagnóstico da retomada

- Base publicada de referência: `origin/main` em `e6e9f74 C3.6f: docs e relatorio 58f`, com `main` sincronizada e sem commits locais à frente.
- `git stash list` vazio.
- A retomada encontrou dois arquivos modificados (WIP coerente e não commitado do C3.6g):
  - `lib/screens/start_graph_screen.dart`: `661` linhas alteradas no diff (`398` inserções, `324` remoções), incluindo a criação de `_BrainTransform`, a remoção de `_GraphView`/`OrbitCamera` da tela, a nova ancoragem determinística dos nós, o novo layout de rótulos com margem e o redesenho dos nós em modo sinapse/joia.
  - `test/start_graph_screen_test.dart`: `61` linhas alteradas com asserções de contenção dos nós no canvas, margem de `12 px`, recuo direito de `68 px` e foco com rótulo completo/mini-cartão.
- O WIP foi inspecionado com `git diff --stat`/`git diff` e preservado; nenhum `reset --hard` ou descarte foi usado.
- `flutter analyze --no-pub` no estado encontrado: `No issues found!`; `git diff --check` limpo.
- Divergência de coordenadas identificada no código da C3.6f:
  - `_paintBrain` calculava sua própria origem e escala: `origin = view.project(0, 0, 0)` e `unit = min(largura × 0,27, altura × 0,30) × view.scale`, com transformações de rotação/escala/paralaxe aplicadas apenas ao cérebro.
  - Os nós reais, arestas, conectores e rótulos usavam `_GraphView.project` via `OrbitCamera`/`Vec3` com `focal` e `yStretch` próprios (`radialBoost` divergente para feixes). Assim, o cérebro e os nós respondiam de formas diferentes a zoom, pan, yaw e pitch, produzindo descolamento/migração de nós e rótulos.
  - Os nós desenhavam discos sólidos de raio `6,2–8,5 dp` com halos externos de `3,8–5,2 dp` e internos de `2,1 dp`, competindo com a anatomia.
  - Não havia piso de `unit` no zoom-out: o cérebro encolhia junto com `scale` até o piso `0,82`, reforçando a sensação de colapso.
  - Rótulos em repouso eram apenas limitados por `4 px` das bordas, sem recuo para a coluna de controles de zoom à direita (`44 px` de largura + margem), encostando nos botões.
- Causa raiz: ausência de uma fonte única de transformação compartilhada entre contorno cortical, sulcos, cerebelo, tronco, malha, arestas, conectores, centros dos nós e rótulos.

## Implementação realizada

### 1. Fonte única de transformação (`_BrainTransform`)

- Criada classe imutável `_BrainTransform` (`lib/screens/start_graph_screen.dart:1086`) com `viewport`, `origin`, `unit`, `scale`, `panOffset`, `yaw` e `pitch`, calculada uma vez por frame em `_buildGraph` (`lib/screens/start_graph_screen.dart:554`) e reutilizada em `_focusConnections`, nos alvos dos nós, no layout dos rótulos e no `_StartGraphPainter`.
- `worldToScreen(Offset normalizedPos, double zDepth)` (`lib/screens/start_graph_screen.dart:1112`) concentra:
  - `origin = centro do viewport`;
  - `unit = max(min(largura × 0,36, altura × 0,34) × scale, min(largura × 0,36, altura × 0,34) × 0,90)`;
  - achatamento horizontal por `yaw` (`1 − 0,11 × |sin yaw|`), leve alongamento vertical por `pitch` (`1 + 0,025 × sin pitch`), rotação controlada (`−0,028 × sin pitch + 0,012 × sin yaw`) e paralaxe por profundidade (`zDepth`);
  - deslocamento vertical de enquadramento `−0,02 × unit` e pan somado na origem.
- `project(nx, ny, nz)` passa a delegar para `worldToScreen`; `fadeForDepth` e `sizeForDepth` derivam de `nz`.
- O contorno cortical, os 14 sulcos/giros, o cerebelo, as 7 estrias, o tronco, a malha de 182 pontos, os 43 feixes, as arestas, os conectores, os halos, os centros dos nós e os rótulos usam exclusivamente `_BrainTransform` — sem multiplicadores radiais divergentes.
- Removidos `_GraphView` e o uso de `OrbitCamera`/`Vec3` na tela (`import 'package:ske/geometry/orbit_camera.dart'` deixou de ser necessário).

### 2. Ancoragem determinística dos nós no envelope cerebral

- `_loadGraphData` (`lib/screens/start_graph_screen.dart:218`) posiciona cada nó real (estrutura, ambiente ou nota) em coordenadas normalizadas estáveis por chave:
  - `nx = cos(ângulo) × radial × 0,50`, limitado a `[-0,52, 0,52]`;
  - `ny = −0,06 + sin(ângulo) × radial × 0,58`, limitado a `[-0,60, 0,44]`;
  - `nz` determinístico em `[-0,55, 0,55]` derivado de `'${node.key}|z'`.
- Ângulo em espiral áurea com jitter determinístico de até `0,12 rad` e variação radial de `±0,016` por hash; nó único em `(0, −0,06, nz)`. Todos permanecem dentro do envelope da silhueta lateral e do volume do cerebelo/tronco, sem escapar na abertura.
- `meshIndex` continua apontando para o ponto mais próximo da malha cerebral, agora ancorado no mesmo espaço normalizado.

### 3. Nós em modo sinapse/joia e rótulos contidos

- Em repouso (`selected == null && focused == null && scale < 1,35`), `_paintNodes` (`lib/screens/start_graph_screen.dart:2290`):
  - núcleo luminoso com raio final `3,5–5,0 dp` (`baseCoreRadius` ouro/estrutura `4,8`, ciano/ambiente `4,4`, violeta/nota `4,0`, multiplicado por `sizeForDepth` e limitado ao intervalo);
  - anel fino `strokeWidth 1,1`, alpha máximo `0,55` (`0,48–0,55` conforme destaque);
  - halo suave com alpha máximo `0,16`;
  - brilho especular discreto no quadrante superior esquerdo;
  - alvo de toque permanece `44×44 dp` em `start_graph_node_*`, sem inflar o desenho visual.
- Em seleção/foco ou `scale >= 1,35`: anel destacado, halo ampliado, arestas conectadas realçadas, rótulo completo (`start_graph_label_*`, opacidade `1,0`, até 28 caracteres no foco) e `start_graph_mini_card`.
- `_layoutNodeLabels` (`lib/screens/start_graph_screen.dart:1174`) em repouso aplica margem mínima de `12 px` em todas as bordas e recuo direito de `68 px` para a coluna de controles de zoom; usa anticolisão com tentativa alternativa acima/abaixo e mede o texto com `TextPainter`. Em zoom/foco/seleção a margem relaxa para `4 px` para privilegiar a leitura do nó.
- `start_graph_mini_card` e `start_graph_focused_indicator` preservados, incluindo indicador e rótulo completo ao focar conexões.

### 4. Acabamento anatômico do cérebro

- Abertura em escala confortável: `unit` base `min(largura × 0,36, altura × 0,34)`; a silhueta lateral ocupa cerca de `62–66%` da largura útil do canvas em `360×640`, dentro da faixa pedida (`~62–72%`).
- Piso de zoom efetivo: `_startMinScale = 0,82` permanece no gesto e nos botões, e `_BrainTransform` aplica piso de `unit` em `0,90` da escala base (`_startMinUnitScale`), evitando colapso do contorno no zoom-out.
- Tronco encefálico: traço externo suavizado para alpha `0,28` (`strokeWidth 1,0`), halo de `0,08` e gradiente vertical integrado à base do córtex/cerebelo.
- Silhueta lateral, fissura Sylvian, sulco central, 12 giros, cerebelo estriado, tronco e paralaxe da C3.6f preservados, agora todos derivados de `_BrainTransform`.

### 5. Chaves públicas e escopo

- Chaves preservadas: `start_graph_zoom_in`, `start_graph_zoom_out`, `start_graph_zoom_reset`, `start_graph_enter_button`, `start_graph_open_hub`, `start_graph_open_map`, `start_graph_refresh`, `start_graph_node_*`, `start_graph_label_*`, `start_graph_mini_card`, `start_graph_card_*`, `start_graph_focused_indicator` e todas as chaves de Hub, Mapa Livre, `RoomScreen` e `StructureScreen`.
- Sem alteração de schema SQLite (v20), backup `.zip` (v16), importação/exportação v1–v16 ou dependências.

## Testes e verificação

- `~/flutter/bin/dart format --output=none --set-exit-if-changed lib/screens/start_graph_screen.dart test/start_graph_screen_test.dart`: `Formatted 2 files (0 changed)`.
- `git diff --check`: limpo.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 98.1s)`.
- `test/start_graph_screen_test.dart`: **14 testes verdes** em `360×640`, incluindo:
  - sem overflow e nós contidos no `Rect` do canvas;
  - rótulos em repouso com margem mínima de `12 px` e recuo direito de `68 px`;
  - `zoom_in`, `zoom_out` (8 toques) e `zoom_reset` mantendo os nós dentro da área útil;
  - alvos de `44 dp`, seleção/foco com `start_graph_mini_card`, `start_graph_label_*` completo/opaco e `start_graph_focused_indicator`;
  - rotação `yaw`/`pitch` por arrasto e orientação vertical sem exceção;
  - piso de zoom sem colapso e reset restaurando o enquadramento.
- Regressões em partes com `--concurrency=1`:
  - `test/world_hub_test.dart`: 2 verdes.
  - `test/walk_mode_test.dart`: 10 verdes.
  - `test/build_mode_test.dart`: 19 verdes.
  - `test/widget_test.dart`: 41 verdes.
- Total verificado nesta rodada: **5 arquivos, 86 testes verdes**.
- A suíte completa em processo único não foi executada no Termux (orientação de testar em partes).

## O que não foi verificado

- **Aparelho físico:** não houve nova validação visual/tátil em tela real do espaço único de transformação, da ancoragem dos nós, dos nós sinapse/joia, da contenção dos rótulos, do piso de zoom ou da fluidez.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push da C3.6g não foi acompanhado.
- **Build release Android:** não foi gerado localmente nesta rodada.
- Permanecem pendentes as validações visuais anteriores de S8.5–S10.2, Passo B, Passo C, C3.1–C3.6, C3.6a, C3.6b, C3.6c, C3.6d, C3.6e e C3.6f.
