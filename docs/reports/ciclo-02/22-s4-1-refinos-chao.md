# 22 — S4.1: refinos do chão (sombra, rótulo e dica)

- **Data/Hora (UTC):** 2026-12-10
- **Branch/HEAD de partida:** main @ 58752b3 (working tree limpo)
- **Escopo:** centralizar a sombra de contato, impedir que o rótulo escale com o chão e ajustar quando/onde a dica do Chão aparece. Sem schema, dependências, workflows ou build.

## Entregue

### Sombra centralizada
- A sombra saiu do `Positioned` solto no `Stack` externo e passou a ser irmã do hotspot dentro de um `Stack` interno que dimensiona pela largura real do `Column`.
- Com `Positioned(left: 0, right: 0)` + `Center`, o centro X da sombra coincide com o centro X do hotspot (incluindo quando o rótulo é mais largo que o ícone, caso em que o deslocamento antigo ficava visível).
- A largura continua acompanhando a escala: `iconSize * 0.9 * effectiveScale`; a altura é `0.3 * largura`.
- A sombra fica atrás do hotspot, com `IgnorePointer` e key `hotspot_ground_shadow_<id>`.

### Rótulo sem escala do chão
- O `Transform.scale` que recebe `groundScale` agora envolve **apenas** `_buildHotspotIcon`; o `Column`, o espaçamento e o rótulo não mudaram.
- A key existente `hotspot_visual_scale_<id>` foi mantida no `Transform.scale` do ícone.
- Resultado: o rótulo mantém tamanho e legibilidade mesmo com o hotspot pequeno no fundo do chão, sem overflow (o `Column` continua com a mesma estrutura).

### Dica do Chão
- `_hasGuideHorizon` passou a ser `_guidesMode > 0` (basta haver guias/horizonte definido, sem depender de a lista de VPs estar materializada).
- A dica continua aparecendo só com o Chão ligado no modo construtor e sem horizonte nas guias; com guias definidas, some.
- Posição mudou de `bottom: 12` para `top: 12`, no topo da foto, sem cobrir o botão +.

## Testes

`test/viewer_ground_test.dart` (1 teste, várias asserções):
- sem `floor_y`: nenhum hotspot muda de escala e não há sombra;
- com `floor_y`: mais baixo > mais alto, acima do horizonte fica em 1.0, sombra só nos de chão;
- **novo:** centro X da sombra == centro X do `hotspot_<id>`;
- **novo:** tamanho do texto do rótulo é o mesmo com e sem chão;
- **novo:** dica some com guias definidas e aparece sem guias, acima do botão +.

Contagem por parte (todas passando, executadas separadamente):
- `test/viewer_ground_test.dart`: **1**
- `test/ground_plane_test.dart` + `test/room_screen_test.dart`: **15** (8 + 7)
- `test/widget_test.dart` + `test/perspective_guides_test.dart`: **25** (18 + 7)
- **Total executado: 41**

## Validação

- `flutter analyze --no-pub`: **No issues found**.
- Testes executados em partes; suíte inteira não foi rodada.

## Mudanças de plano

- A sombra deixou de ser um `Positioned` calculado por coordenada no `Stack` externo; agora usa a largura real do hotspot para centralizar. Continua fora do `Column`.
- A escala do chão passou a ser aplicada só ao ícone; `hotspot.scale` também não afeta mais o rótulo, que fica sempre legível.
- O critério da dica simplificou para “guias ligadas = horizonte definido”.

## Arquivos alterados

- `lib/screens/scene_viewer.dart`
- `test/viewer_ground_test.dart`
- `ROADMAP.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem mudança de banco/`floor_y`, schema, projeção, câmera, portais ou associações.
- Próximo: **S5** (andar na direção do VP).
