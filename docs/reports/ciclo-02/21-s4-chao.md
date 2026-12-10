# 21 — S4: chão pela perspectiva (floor_y, escala e sombra)

- **Data/Hora (UTC):** 2026-12-10
- **Branch/HEAD de partida:** main @ 8719a4c (working tree limpo)
- **Escopo:** geometria pura do chão, botão Chão no construtor (grade + dica) e escala/sombra dos hotspots. Sem schema novo, dependências, workflows, build/assinatura ou mudanças em portais, associações ou hotspots acima do horizonte.

## Entregue

### Commit 1 — `7993412 feat(geometry): módulo puro do chão pela perspectiva`
- `lib/geometry/ground_plane.dart`: `defaultGroundHorizonY = 0.5`, `defaultGroundMinScale = 0.15`, `horizonYFromGuides`, `resolveGroundHorizonY`, `groundScale`, `groundDepth`, `groundYFromDepth`.
- Horizonte: `horizon_y` salvo vence; senão modo 1 usa `vp1_y`, modos 2/3 usam a média de `vp1_y`/`vp2_y`; fallback 0,5.
- `groundScale(y, h) = clamp((y - h) / (1 - h), minScale, 1)`; nulo em `y <= h`. `groundDepth = 1/(y-h)`; `groundYFromDepth` é a inversa.
- `test/ground_plane_test.dart` com **8** testes puros.

### Commit 2 — `db033c1 feat(viewer): botão Chão com grade e dica no modo construtor`
- Botão `floor_toggle_button` no AppBar do modo construtor.
- Grade de chão em `CustomPaint` (`floor_grid_overlay`): linhas de profundidade descendo até `floorY`, 9 linhas convergindo para o VP principal e linha do horizonte; dourado translúcido.
- Dica `floor_hint` aparece enquanto não há horizonte de guias.
- A grade e a dica ficam **só em memória** e só no modo construtor.

### Commit 3 — `037f083 feat(viewer): escala pelo chão e sombra de contato`
- **Chão ligado = `scenes.floor_y` não nulo.** Ao ligar o Chão, `updateSceneGuides` grava `floor_y = _horizonY` (horizonte confirmado); ao desligar, grava `floor_y = null`. `_persistGuides` preserva o `floor_y` atual ao salvar guias. Sem schema novo (coluna já existia no v7, sem uso).
- Lugares com `floor_y` nulo continuam idênticos ao comportamento anterior.
- Escala do hotspot: o `Transform.scale` existente recebe `hotspot.scale * g(y)`, com `g = groundScale(y, floor_y, minScale: 0.5)`. Acima do horizonte, `g` é nulo e a escala original é mantida. `Column`, label, tamanho do widget, `GestureDetector`, posicionamento e keys existentes não mudaram; foi adicionada a key `hotspot_visual_scale_<id>` no `Transform.scale` para teste.
- Sombra de contato: elipse suave em irmão separado dentro do `Stack`, atrás do hotspot, `IgnorePointer`, key `hotspot_ground_shadow_<id>`, só com chão ligado e ponto abaixo do horizonte.
- `test/viewer_ground_test.dart`: banco em memória dentro de `tester.runAsync`; cobre `floor_y` nulo (nenhum hotspot muda de tamanho, sem sombra) e `floor_y = 0.5` (mais baixo fica maior, acima do horizonte não muda, sombra só nos de chão).

**Correção no caminho (primeira falha):** a primeira tentativa do commit 3 alterava o `Column`, o tamanho do widget e as keys, causando `A RenderFlex overflowed by 5.6 pixels on the bottom` em `lib/screens/scene_viewer.dart` durante o teste. O arquivo foi restaurado ao commit 2 e o desenho foi refeito sem tocar no layout do hotspot. Na versão final, a primeira falha do teste novo foi `getMaxScaleOnAxis()` retornando 1,0: a matriz de escala tem eixo Z = 1, então o teste passou a ler `transform.storage[0]` (escala X).

## Mudanças de plano

- O plano original ligava o chão pelo horizonte default (0,5) e alterava os hotspots mesmo em lugares sem chão, o que quebrava testes antigos. O plano revisado usa `scenes.floor_y` como interruptor explícito: só escala/sombra quando o Lugar tem chão salvo.
- Mínimo de escala do hotspot passou de 0,15 para **0,5**, mantendo o alvo de toque grande sem exigir 44 px nem mexer no layout.
- Nenhum commit quebrado foi enviado: `origin/main` continua em `8719a4c`; os três commits estão apenas locais.

## Testes

Contagem por parte (todas passando, executadas separadamente):

- `test/widget_test.dart` + `test/perspective_guides_test.dart`: **25** (18 + 7)
- `test/ground_plane_test.dart` + `test/viewer_ground_test.dart` + `test/room_screen_test.dart`: **16** (8 + 1 + 7)
- **Total executado nesta etapa: 41**

## Validação

- `flutter analyze --no-pub`: **No issues found** nos três commits.
- Testes executados em partes; suíte inteira não foi rodada.

## Arquivos alterados

- `lib/geometry/ground_plane.dart`, `test/ground_plane_test.dart`
- `lib/screens/scene_viewer.dart`, `test/viewer_ground_test.dart`
- `ROADMAP.md`, `docs/IDEIAS.md`, `ARCHITECTURE.md`, este relatório

## Fora de escopo / próximo

- Sem mudança de schema, projeção, câmera, colisão/raycast, portais ou associações.
- Próximo: **S5** (andar na direção do VP, usando `groundDepth`/`groundYFromDepth`) → **S7** (recorte na peça com slots) → **Passo B** (mundos e pastas, schema v8) → **Passo C** (links, busca, grafo e percurso numerado).
