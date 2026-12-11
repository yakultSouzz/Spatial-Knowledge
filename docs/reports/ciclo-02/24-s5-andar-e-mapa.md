# 24 — S5: andar na direção do ponto de fuga + Mapa-múndi enquadrado

- **Data/Hora (UTC):** 2026-12-11
- **Branch/HEAD de partida:** main @ fcac3ce (working tree limpo)
- **Escopo:** abrir o Mapa-múndi já enquadrado nos lugares e implementar o S5 (andar/recuar dentro de uma foto com chão), sem mudar schema, backup, versão do banco, dependências, workflows ou build.

## Entregue

### Mapa-múndi enquadrado
- `UniverseMapScreen` abre com fit automático no conteúdo (`_needsFit` + `_scheduleFit`) em vez de mostrar o canvas 2000×2000 no canto.
- O fit usa os limites reais dos nós, infla 80 px para respiro, limita a escala entre 0,2 e 1,0 e centraliza o conjunto no viewport.
- Botão **Enquadrar lugares** (`map_fit_button`) refaz o fit quando o usuário se perde no zoom/arraste.
- O comportamento existente (lista de cenas semeadas, portais, estado vazio) foi preservado; a decisão sobre ambientes no mapa continua pendente.

### Andar na direção do ponto de fuga (S5)
- Matemática pura em `lib/geometry/ground_plane.dart`, sem Flutter e sem banco:
  - `walkVanishingX`: `vp1_x` no modo 1; `0.5` nos modos 2/3.
  - `walkFactor` / `isPassed`: `Z = 1 / (y - floor_y)`; escala do chão é `Z / (Z - d)`.
  - `walkedPoint`: posição radial em torno de `(vx, horizonte)`.
  - `backgroundWalkScale`: meia-paralaxe `1 + k·(d/dMax)`.
- No `SceneViewer`, o modo Andar só aparece no visualizador e com `floor_y != null` (`walk_toggle_button`). Entrar no construtor desliga e zera; sair do modo Andar também zera `d` e o olhar.
- `dMax` é a profundidade `Z` do objeto pousado mais próximo menos `passThreshold`, limitada a `0.5..6.0`; sem objeto pousado, `1,8`.
- `passThreshold = 0.05`: o objeto "passado" some com `AnimatedOpacity` (120 ms) e fica `IgnorePointer`; recuar o traz de volta.
- Foto e objetos flutuantes usam `1 + 0,35·(d/dMax)` em torno de `(vx, horizonte)`; no chão a escala existente é multiplicada pelo fator novo, sem dobrar. Em `d = 0` o desenho é idêntico ao S4.
- O rótulo continua sem escala; a sombra acompanha o ícone.
- Controles: arraste vertical avança/recua (altura da tela = `dMax`), arraste horizontal olha dentro da margem da foto, e a barra `◀ Passo` / `Passo ▶` avança em passos fixos de `0,30` (`walk_step`), com `walk_bar` e `walk_distance_label`.
- Sem persistência da posição de caminhada e sem consulta ao banco por frame. O `GestureDetector`, as keys e a estrutura do hotspot foram mantidos; foram acrescentadas apenas keys de caminhada (`walk_*`, `hotspot_walk_*`).

## Testes

Executados em partes:

- `test/ground_plane_test.dart` + `test/walk_mode_test.dart`: **16** — matemática pura de chão/andar e dois fluxos de widget (botão/arraste, `d = 0` idêntico, escala do chão maior que a do fundo, rótulo fixo, objeto passado oculto/ignorado e recuo).
- `test/viewer_ground_test.dart` + `test/perspective_guides_test.dart`: **9** — regressão do chão por objeto e guias.
- `test/widget_test.dart` + `test/room_screen_test.dart`: **25** — navegação, mapa, construtor, hotsposts, planta e hub.
- Total executado: **50**.

`flutter analyze --no-pub`: **No issues found!** nos dois commits de código.

## Commits

- `c712d5c` — `fix(map): abrir o Mapa-múndi enquadrando os lugares`
- `41c6e7c` — `feat(viewer): andar na direção do ponto de fuga em fotos com chão`

## Arquivos alterados

- `lib/screens/universe_map_screen.dart`
- `lib/geometry/ground_plane.dart`
- `lib/screens/scene_viewer.dart`
- `test/ground_plane_test.dart`
- `test/walk_mode_test.dart` (novo)
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem schema novo, sem mudança de backup, dependências, workflows ou build.
- Sem persistir a posição do observador; começar em `d = 0` a cada entrada.
- Próximo: **S7** (recorte de foto na peça com slots auto-ajustáveis), decidir o mapa para ambientes e seguir para o Passo B (mundos/pastas, schema v9).
