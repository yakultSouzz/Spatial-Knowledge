# Relatório 43 — S9.3.1: terreno e andar por fora

**Data:** 2026-12-22
**Ciclo:** 02
**Marco:** S9.3.1 (primeiro subciclo do S9.3)
**Estado:** concluído; CI do push não conferido (`gh` sem login)

## Objetivo

Entregar o primeiro subciclo do mundo contínuo: chão plano/infinito, câmera em primeira pessoa, andar por fora da estrutura, colisão com blocos, grade alinhada, culling e barra de passos. Manter a órbita atual idêntica e não iniciar S9.3.2/S9.3.3, não criar schema/backup novos e não alterar as chaves públicas existentes.

## Interrupção e retomada

A sessão foi interrompida por falta de internet. Ao retomar, o trabalho **não foi recomeçado**: os commits 1 e 2 já existiam e o commit 3 (documentos/relatório) estava pendente. O diagnóstico abaixo foi feito antes de qualquer edição.

### Diagnóstico literal ao retomar

`git status --short`:

```text
(vazio)
```

`git log --oneline -8`:

```text
81036ee S9.3.1: modo Andar por fora (ceu, chao, passo, colisao)
e7f6285 S9.3.1: geometria do mundo (camera de andar, colisao, grade infinita)
15e12f9 S9.2.1: registra ideia e relatorio 42
bbc375c S9.2.1: estabiliza teste de exclusao de ambiente
d75e168 S9.2.1: revisar no cartao e pino Loci legivel
c19b44b S9.2: docs e relatorio
d309ae8 S9.2: carrega objetos e memorias em uma consulta
699852c S9.2: carrega dados da sala em paralelo
```

`git status -sb`:

```text
## main...origin/main [ahead 2]
```

`git stash list`:

```text
(vazio)
```

`ls docs/reports/ciclo-02/ | tail -5`:

```text
38-s8-5-1-ordem-de-desenho-e-gaveta.md
39-s9-1-recortes-na-sala.md
40-s9-1-1-refinos-recortes.md
41-s9-2-explorar-memoria.md
42-s9-2-1-revisar-e-ideia.md
```

### Classificação dos itens do prompt original

1. **Fase 0 — feito.** Leitura de `Structure3DView`, `OrbitCamera`, `draw_order.dart`, `outer_faces.dart`, `block_snap.dart`, `RoomScreen` e campos de `StructureBlock`; abstração escolhida em `ViewCamera` (`e7f6285`) e aplicada na UI (`81036ee`).
2. **Commit 1 — feito em `e7f6285`.** `walk_world.dart` com `ObserverPose`, `WalkCamera`, colisão/deslizamento, grade infinita, culling e pose inicial; `test/walk_world_test.dart` com 8 testes verdes.
3. **Commit 2 — feito em `81036ee`.** Alternador Órbita | Andar, céu/chão/grade no painter, gestos, barra Passo/Reposicionar, toque no bloco com “Entrar” e `test/walk_mode_test.dart` com 5 testes verdes.
4. **Commit 3 — parcial/não feito ao retomar.** Relatório 43 inexistente e documentos ainda sem S9.3.1; concluído nesta retomada.

## Fase 0 — leitura e decisão de câmera

- `Structure3DView` recebia `OrbitCamera` e usava `project`, `viewPoint`, `viewDirection`, `position` e `near` para projeção, ordenação, hit-test e recorte no plano próximo.
- `draw_order.dart` ordenava faces/triângulos pela profundidade no espaço da câmera; `outer_faces.dart` só gera geometria/UV; `block_snap.dart` usava `project`/`position`.
- `RoomScreen` já tinha arraste horizontal/vertical e barra `◀ Passo`/`Passo ▶` com `_move` e colisão `_blocked`; foi reaproveitada a linguagem de interação, não o código.
- O alternador de vista existente é o menu ⋮ (`structure_view_toggle`/`structure_view_toggle_option`), separado da câmera.
- **Decisão:** criar a interface `ViewCamera` (`position`, `near`, `viewPoint`, `viewDirection`, `project`) em `lib/geometry/orbit_camera.dart`; `OrbitCamera` e `WalkCamera` implementam. `draw_order.dart` e `block_snap.dart` passam a aceitar `ViewCamera`. `Structure3DView.camera` continua público como `OrbitCamera` para preservar a regressão; `_activeCamera` escolhe a câmera ativa.
- Campos reais usados de `StructureBlock`: `id`, `structureId`, `sceneId`, `shape`, `label`, `posX`, `posY`, `posZ`, `rotY`, `sizeW`, `sizeD`, `sizeH`, `sortOrder`, `imagePath`, `color`.

## Implementação

### Geometria — `e7f6285`

- `ObserverPose` (x, z, yaw, pitch) com altura dos olhos fixa em 1,6 m; `WalkCamera` com FOV 70°, `near` 0,05 e pitch limitado a −20°…+35°.
- `WalkWorld`: raio 0,3 m, passo padrão 1 m, subpassos de 0,05 m, colisão círculo contra OBB (`BlockBounds`), deslizamento em paredes e empurrão com folga `1e-6` para nunca terminar dentro/tangente. Só bloqueia bloco com base `< 2,0 m`; `posY >= 2,0 m` deixa passar por baixo.
- `initialObserverPose`: distância `max(10 m, 1,5 × raio dos limites)` da borda, no centro em X e além de `max.z`, olhando para o centro.
- `cullBlocksByDistance`: mantém blocos cuja pegada mais próxima está a até 300 m.
- `buildGroundGrid`: grade global alinhada de 1 m, linhas fortes a cada 10 m, raio 60 m, teto de 600 linhas e passo adaptado para não estourar o teto.
- `orbit_camera.dart`: `Vec3.cross`, interface `ViewCamera` e `OrbitCamera implements ViewCamera`; `draw_order.dart` passa a usar `ViewCamera`.

### Interface — `81036ee`

- `Structure3DView`: novos `walkMode`, `walkPose` e `onWalkPoseChanged`; `_walkCamera` e `_activeCamera`; arraste em Andar controla yaw/pitch; rótulo de seleção oculto; painter aceita `ViewCamera` e `walkCamera`.
- Em Andar: céu em degradê (`IsekaiColors.background` → `0xFF2B2350`), chão escuro, horizonte conforme pitch e grade ciano recortada no plano próximo. O chão/grade antigos continuam apenas na órbita.
- `StructureScreen`: alternador segmentado Órbita | Andar na barra (`structure_camera_toggle`, `structure_camera_orbit`, `structure_camera_walk`), padrão Órbita; culling em Andar; `_StructureWalkBar` (`structure_walk_bar`) com `structure_walk_step_back`, `structure_walk_step_forward`, `structure_walk_pose` (Semantics) e `structure_walk_reset`.
- Passo ◀/▶ repete a cada 180 ms após segurar; Reposicionar volta à pose inicial; em Andar somem Adicionar/Enquadrar/gaveta; Construir volta à órbita; toque no bloco abre a mesma folha com `structure_enter_button`.
- `block_snap.dart`: `faceHitTest`/`faceHitTestBox` aceitam `ViewCamera`.
- Sem schema novo (**v13**), sem backup novo (**v9**), sem dependência nova.

### Testes de widget e estabilização — `e0f0875`

- `test/walk_world_test.dart` (8): pose inicial, passo, colisão frontal/lateral, deslizamento, passagem sob bloco com base `>= 2,0 m`, grade alinhada/teto e culling.
- `test/walk_mode_test.dart` (5): alternância/passo/reset, arraste yaw/pitch, colisão e bloco flutuante, toque abre folha com Entrar e 360×640 sem overflow.
- A suíte completa sequencial revelou dois testes de widget sensíveis a tempo sob carga, **sem relação com a lógica do S9.3.1**:
  - `hub exclui ambiente pelo toque longo` ainda encontrava `scene_tile_3` após a exclusão; foi acrescentado mais um `_settleDb(ms: 500)` antes da asserção.
  - `SceneViewer creates hotspot with associated memory` ainda encontrava o `AlertDialog` aberto após salvar; o `runAsync`/`pump` fixo foi trocado por `_settleDb(tester, ms: 500)`.
- Nenhum código de produção foi alterado por essas estabilizações; somente `test/widget_test.dart`.

## Documentos

- `ROADMAP.md`: S9.3.1 marcado como feito; S9.3.2 e S9.3.3 como próximos.
- `ARCHITECTURE.md`: `ViewCamera`, `WalkCamera`/`WalkWorld`, grade/culling, alternador e barra do modo Andar.
- `docs/IDEIAS.md`: pop-up/coordenadas/mundo que cresce continuam apenas ideia; S9.3.1 entregou só chão plano e andar externo.
- `HANDOFF.md` e `PROJECT_STATUS.md`: estado do S9.3.1, schema/backup inalterados, pendência de validação no aparelho e próximos passos.

## Resultados literais

- `flutter analyze --no-pub`: `No issues found! (ran in 83.0s)`.
- Teste isolado `hub exclui ambiente pelo toque longo`: `00:26 +1: All tests passed!`.
- `test/widget_test.dart` completo: `02:25 +40: All tests passed!`.
- Teste isolado `SceneViewer creates hotspot with associated memory`: `00:10 +1: All tests passed!`.
- Grupos já verdes antes da retomada: geometria 72; construir/andar 16; sala/objetos/recortes 39.
- Suíte completa sequencial final: `12:40 +259: All tests passed!`.
- `git diff --check`: limpo.

## Commits

- `e7f6285` — S9.3.1: geometria do mundo (camera de andar, colisao, grade infinita).
- `81036ee` — S9.3.1: modo Andar por fora (ceu, chao, passo, colisao).
- `e0f0875` — S9.3.1: estabiliza testes de widget em carga.
- Commit de documentos/relatório: commit desta retomada (hash no `git log`; não é auto-referenciável no próprio arquivo).

## Riscos e limites

- Chão é plano: não há relevo, escadas ou elevador.
- Colisão usa a pegada retangular girada (OBB) como proxy, inclusive para formas curvas; não há colisão vertical/queda.
- Ordenação continua painter's algorithm por primitivo, sem árvore espacial/BSP.
- S9.3.2 (entrada contínua por porta marcada) e S9.3.3 (pose salva/culling/desempenho) **não foram iniciados**.
- Sem schema/backup novos; nenhum dado existente foi migrado.

## Não verificado

- Validação visual e de toque em aparelho físico: **não verificada**.
- Desempenho com muitos blocos/linhas de grade: **não medido**.
- CI do push: **não conferido** (`gh` sem login).
