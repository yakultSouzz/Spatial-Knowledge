# Relatório 47 — S9.4: gavetas inferiores compactas e carrossel de salas

**Data:** 2026-12-24
**Ciclo:** 02
**Marco:** S9.4
**Estado:** concluído; CI do push não conferido (`gh` sem login); validação em aparelho físico pendente

## Diagnóstico da retomada

- Base no início da sessão: `main` em `73fb1d0` (`S9.3.3: docs e relatorio 46`), árvore limpa, schema **v14** e backup **v10**.
- A S9.4 ainda não tinha código, testes, documentação nem relatório. Foram preservados todos os fluxos e chaves públicas das telas de Estrutura, Sala e Hub.
- Cronograma mantido: `S9.4 → prefabs → Passo B → Passo C`; prefabs e Passo B não foram iniciados.

## Objetivo

Compactar as gavetas inferiores de construção e de recortes, tornando-as recolhíveis por arrasto sem esconder controles essenciais, e transformar a lista de ambientes do hub num carrossel horizontal de salas. Sem schema/backup novos, sem dependências novas e sem alterar lógica de domínio, geometria, câmera ou encaixe.

## Decisões

- **Sem SQLite v15/backup v11:** a S9.4 é só interface e estado em memória; schema permanece **v14** e backup permanece **v10**.
- **Gaveta de construção compacta:** a linha do cartão do bloco e o botão `Adicionar` passaram a dividir uma única linha de 44 dp; o `move_pad` continua abaixo. A gaveta expandida caiu de **236 dp para 176 dp**; recolhida permanece com **80 dp** (alça no topo + Adicionar), preservando o alvo de arrasto acima de avisos e todos os comandos/chaves.
- **Gaveta de recortes mais baixa e recolhível por arrasto:** `RoomCutoutDrawer` passou de 236 dp para **220 dp** quando aberta e mantém **46 dp** recolhida; a alça ganhou arrasto vertical (para cima abre, para baixo fecha) além do toque existente. Os controles secundários da sala (`room_secondary_controls`: Passo, medidas, Snap, editar/remover objeto, desfazer) continuam sempre visíveis em `Wrap`, fora da gaveta, para não quebrar o fluxo e os testes de 360 dp; a gaveta recolhe sem escondê-los.
- **Carrossel horizontal de ambientes:** no `SceneListScreen`, os ambientes viraram `ListView.separated` horizontal (`scene_carousel`) com cartões de 264 dp de largura e 76 dp de altura, mantendo `scene_tile_<id>`, medidas, toque para abrir e toque longo para ações. A lista de estruturas continua vertical e o estado vazio não mudou.

## Implementação

- `lib/screens/structure_screen.dart`: `_StructureBuildDrawer` com altura 176/80, `DrawerHandle` parametrizado por altura e linha única com `drawer_add_button` + `_SelectedBlockCard`; `move_pad`, `drawer_edit_selected_button`, `drawer_remove_selected_button` e `structure_duplicate_selected_button` preservados.
- `lib/screens/room_cutout_drawer.dart`: `_RoomDrawerHandle` stateful com toque e arrasto vertical; altura 220/46; abas, dica, importação, estado vazio e itens inalterados.
- `lib/screens/room_screen.dart`: `_secondaryControls()` extraído para `room_secondary_controls` em `Wrap` compacto, mantendo as chaves `room_snap_toggle`, `room_edit_object_button` e `room_undo_object_button` e o comportamento em 360×640.
- `lib/screens/scene_list_screen.dart`: seção **Ambientes** com `scene_carousel` horizontal; `IsekaiPlaceCard` reutilizado com largura fixa.
- Testes: `test/build_mode_test.dart` ganhou caso da gaveta compacta/recolhida; `test/room_cutouts_test.dart` ganhou caso de arrasto da gaveta com controles visíveis; `test/widget_test.dart` ganhou caso do carrossel horizontal em 360×640.

## Diagnóstico de falhas no desenvolvimento

- A primeira versão colocou os controles da sala apenas dentro da gaveta e com isso quebrou testes existentes que tocam medidas e “Remover coluna” com a gaveta recolhida; a solução foi manter os controles sempre visíveis e deixar a gaveta apenas recolhível/compacta.
- A gaveta de construção recolhida inicialmente ficou baixa demais e o centro da alça caía sob o aviso flutuante no teste de arrasto; a altura voltou a 80 dp com a alça no topo.
- A gaveta de recortes aberta em 324 dp reduziu demais a Planta no teste de snap e o arrasto ficou abaixo do touch slop; o ajuste para 280 dp e depois 220 dp (com controles fora) restaurou o comportamento.
- Um `@override` ficou na posição errada ao extrair `_secondaryControls()`; a análise estática apontou e a anotação foi corrigida antes do commit.

## Testes e validação

- **Análise estática:** `~/flutter/bin/flutter analyze --no-pub` final `No issues found! (ran in 68.6s)`.
- **`git diff --check`:** limpo.
- **Testes em partes (Termux, `--concurrency=1`):**
  - `test/build_mode_test.dart`: **12** testes verdes (inclui gaveta compacta/recolhida).
  - `test/room_cutouts_test.dart`: **15** testes verdes (inclui arrasto da gaveta em 360×640).
  - `test/widget_test.dart`: **41** testes verdes (inclui carrossel horizontal).
  - `test/room_screen_test.dart`: **18** testes verdes; `test/room_objects_test.dart`: **7** verdes.
  - `test/walk_mode_test.dart`: **7** verdes; `test/door_flow_test.dart`: **14** verdes.
- Nenhuma migração, backup ou importação foi alterada; os testes de schema/backup existentes não foram executados nesta rodada e permanecem como cobertura anterior do v14/v10.

## Documentos

- `ARCHITECTURE.md`: nova seção S9.4 com decisões de altura, arrasto e carrossel; descrições das telas/arquivos atualizadas.
- `PROJECT_STATUS.md`: S9.4 marcado como entregue, próximo prefabs, testes e pendência de aparelho atualizados.
- `HANDOFF.md`: estado, próximos passos e reports 32–47 atualizados.
- `ROADMAP.md`: S9.4 marcado como feito; cronograma prefabs → Passo B → Passo C mantido.
- `docs/IDEIAS.md`: registro curto das decisões da S9.4 e atualização dos próximos marcos.
- Este relatório 47.

## Não verificado / limites

- Validação em aparelho físico: altura real das gavetas em 360×640, arrasto da gaveta de recortes, rolagem do carrossel e sensação de uso não foram observados; os testes de widget cobrem layout/chaves sem substituir o aparelho.
- A gaveta de recortes aberta em 220 dp deixa uma área de lista menor que os 236 dp anteriores; a rolagem horizontal de recortes e a importação seguem funcionais nos testes.
- CI do push: **não conferido** (`gh` sem login).
- Cronograma seguinte (prefabs/Passo B/Passo C) não foi iniciado.
