# Relatório 45 — S9.3.2.1: porta por dentro e refinos de interface

**Data:** 2026-12-23
**Ciclo:** 02
**Marco:** S9.3.2.1 (refino do S9.3.2)
**Estado:** concluído; CI do push não conferido (`gh` sem login); validação em aparelho físico pendente

## Objetivo

Refinar a interface da sala e da estrutura, eliminar a tela preta na entrada pela porta e tornar a porta visível por dentro, permitindo sair da sala por um botão flutuante quando o observador está perto dela. Manter o fluxo do hub inalterado, não introduzir schema/backup novos, preservar as chaves públicas existentes e deixar o S9.3.3 fora do escopo.

## Decisões

- **Sem schema/backup:** schema permanece **v14** e backup permanece **v10**; todos os dados novos são derivados de `door_face` e da `entryFace` já existentes.
- **Pré-carregamento com teto:** `RoomScreen.preload` tenta carregar e decodificar a sala por até 1,5 s em cache estático; sucesso abre a sala já pronta no primeiro quadro, falha/timeout não bloqueia e cai no carregamento normal.
- **Scrim em vez de tela preta:** durante a espera do pré-carregamento, `_enterDoor` mostra um scrim do tema (`AnimatedOpacity` de 140 ms, fundo escuro com alpha 0,62) e depois faz o push; o hub não passa por esse fluxo.
- **Porta interna como desenho puro:** o contorno dourado é desenhado na parede correspondente à `entryFace` sem hit-test nem alteração da geometria; a saída usa um botão flutuante ativado por proximidade (≤1,5 m) e `maybePop()`, restaurando a pose externa existente.
- **Sem `entryFace`, nada muda:** o contorno, o botão flutuante e o `Sair` só aparecem em salas abertas por porta; o hub mantém posição livre e comportamento anteriores.
- **Explorar preservado:** em Explorar, o cartão modal de memória cobre o botão flutuante, sem conflito de toque.

## Implementação

### Refinos de interface — `c990927`

- `lib/screens/room_screen.dart`: título da sala com `FittedBox(scaleDown)` para não truncar “Ambiente 1”; `room_door_exit_button` vira `IconButton` com `tooltip: 'Sair'`.
- `lib/screens/structure_screen.dart`: chips `_StructureCameraToggle` compactos (54×34, fonte 11, maior contraste em Órbita/Andar), `_CommandButton` compacto e barra de comandos continua rolável.
- `lib/widgets/structure_3d_view.dart`: indicador `structure_images_loading` troca o texto `[Carregando imagens…]` por `LinearProgressIndicator` fino, mantendo a chave.
- Testes adicionados em `test/door_flow_test.dart` (título em 360×640) e `test/walk_mode_test.dart` (`structure_reset_camera` alcançável em 360×640 sem overflow).

### Entrada pré-carregada sem tela preta — `6331232`

- `lib/screens/room_screen.dart`: extração de `_RoomLoadData`, `_readRoomData`, `_decodeImage` e cache estático `_preloadedRooms`; novo `RoomScreen.preload(sceneId, timeout: 1500 ms)`, tolerante a falha/timeout; `_load()` consome o cache de forma síncrona para evitar o indicador no primeiro quadro; indicador do fluxo normal do hub mantém `room_loading_indicator`.
- `lib/screens/structure_screen.dart`: `_enterDoor` mostra o scrim `structure_door_scrim` (`AnimatedOpacity`, 140 ms, `IsekaiColors.background.withValues(alpha: 0.62)`), aguarda o pré-carregamento com teto de 1,5 s e então abre `RoomScreen(sceneId, entryFace)`.
- Testes em `test/door_flow_test.dart`: hub mantém o carregamento inicial, sala pré-carregada abre pronta, entrada pela porta não exibe indicador e falha de pré-carregamento não bloqueia a abertura.

### Porta visível por dentro e saída pela porta — `a068117`

- `lib/geometry/door_portal.dart`: constantes `roomDoorWidth = 1.0`, `roomDoorHeight = 2.1`, `roomDoorNearDistance = 1.5`; funções `interiorDoorCenter(...)` e `isNearInteriorDoor(...)` com validação dos limites internos da sala e suporte às quatro faces.
- `lib/screens/room_screen.dart`: `_RoomPainter` desenha o contorno dourado da porta na parede da `entryFace` via `_doorOutline`, com Semantics `room_door_outline` (`door_outline;<face>`); quando `isNearInteriorDoor` é verdadeiro, aparece o botão flutuante `room_door_exit_near_button`, que chama `maybePop()`; funciona também em Explorar e não aparece sem `entryFace`.
- Testes em `test/door_portal_test.dart`: geometria interna para as quatro faces. Testes em `test/door_flow_test.dart`: contorno, proximidade, saída para a pose externa, Explorar/cartão modal e 360×640 sem overflow.

### Documentação — commit de docs

- Atualizados `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, `HANDOFF.md` e `PROJECT_STATUS.md`; criado este relatório 45.

## Testes e validação

- **Análise estática:** `flutter analyze --no-pub` final `No issues found! (ran in 58.0s)`; `git diff --check` limpo.
- **Testes direcionados por etapa:**
  - Commit 1: `test/door_flow_test.dart` (incluindo o novo teste de título) e `test/walk_mode_test.dart` (6 casos) verdes após ajuste de `pump` no teste do título; teste do título isolado `+1: All tests passed!`.
  - Commit 2: fluxo de `test/door_flow_test.dart` verde após ajuste de timing em um teste de pré-carregamento; execução direcionada do teste ajustado `+1: All tests passed!`.
  - Commit 3: `test/door_portal_test.dart` + `test/door_flow_test.dart` `+27: All tests passed!`.
- **Suíte completa sequencial:** `~/flutter/bin/flutter test --no-pub --concurrency=1` — `12:48 +290: All tests passed!` (inclui `door_flow_test.dart` 14, `door_portal_test.dart` 13 e `walk_mode_test.dart` 6).
- **Falhas reais durante o desenvolvimento:** apenas timing de `pump` nos novos testes de título/fluxo; os testes foram ajustados e reexecutados com sucesso, sem alteração de lógica de produção.
- Nenhuma alteração de schema, backup ou importação foi feita neste marco; os testes existentes de migração/backup v14/v10 permaneceram verdes na suíte completa.

## Documentos

- `ARCHITECTURE.md`: seção S9.3.2.1 com refinos, pré-carregamento, scrim, geometria interna da porta e limites; referências de `door_portal.dart`, `structure_3d_view.dart`, `room_screen.dart` e `structure_screen.dart` atualizadas.
- `PROJECT_STATUS.md` e `HANDOFF.md`: S9.3.2.1 entregue, resultados de teste, schema/backup inalterados, pendências visuais e próximo S9.3.3 (posição do observador salva e culling/desempenho).
- `ROADMAP.md`: S9.3.2.1 marcado como feito; S9.3.3 segue aberto.
- `docs/IDEIAS.md`: ideias futuras para porta (largura/posição escolhidas, mais de uma porta por bloco e interior desenhado pela mesma câmera — opção B); pendências técnicas do S9.3.3 registradas como fora do escopo.
- Este relatório 45.

## Não verificado / limites

- Validação em aparelho físico: aspecto do scrim de entrada, tempo real do pré-carregamento (teto de 1,5 s), legibilidade do contorno dourado dentro da sala em ângulos variados e conforto do `Sair` flutuante em telas pequenas; os testes de widget cobrem 360×640 sem overflow, mas não substituem a verificação visual.
- O contorno interno é um desenho 2D sem recorte de oclusão próprio; pode ficar visível através de objetos/colunas à frente. O botão flutuante não é bloqueado por colisão/obstáculos, só pela distância à porta.
- Desempenho com salas grandes/muitos objetos e custo real da decodificação no pré-carregamento não foram medidos.
- CI do push da S9.3.2.1: **não conferido** (`gh` sem login; não foi possível consultar o GitHub Actions).
- S9.3.3 (posição do observador salva e culling/desempenho) não foi iniciado.
