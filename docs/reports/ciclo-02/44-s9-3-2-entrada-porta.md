# Relatório 44 — S9.3.2: entrada contínua por porta marcada

**Data:** 2026-12-23
**Ciclo:** 02
**Marco:** S9.3.2 (segundo subciclo do S9.3)
**Estado:** concluído; CI do push não conferido (`gh` sem login); validação em aparelho físico pendente

## Objetivo

Permitir marcar uma face de um bloco de andar como porta, desenhar essa porta na vista externa, aproximar o observador em modo Andar e atravessar com um fade curto para `RoomScreen` já posicionado no lado interno correspondente. Ao sair da sala por essa porta, voltar à vista externa em Andar na mesma pose do lado de fora. Manter o fluxo do hub intacto, não introduzir dependências e deixar S9.3.3 fora do escopo.

## Decisões

- **Opção A:** a porta é uma propriedade persistida no bloco (`structure_blocks.door_face`), não uma peça 3D nova; a face externa é desenhada como contorno dourado discreto e a proximidade é calculada por geometria pura.
- **Fluxo do hub preservado:** `RoomScreen` só mostra `Sair` e só usa a pose de entrada quando recebe `entryFace`. Sem `entryFace`, continua no ponto livre anterior e sem o botão novo.
- **Sem recorte de oclusão próprio:** o contorno é desenhado depois das formas somente quando a face está voltada para a câmera (`dot > 0.05`); não altera hit-test nem a ordem de desenho. A oclusão por blocos à frente pode deixar o contorno visível; aceito como marcação discreta e registrado como limite.
- **Fallback seguro na sala:** a pose de entrada é calculada pela face e pela folga interna; se cair dentro de um obstáculo, `RoomScreen` usa a posição livre anterior.

## Implementação

### Schema, backup e importação — `5fbf6d4`

- `lib/models/structure_block.dart`: `structureDoorFaces` (`north`, `east`, `south`, `west`), campo `doorFace`, leitura/escrita em `toMap`/`fromMap` e `copyWith` com `clearDoorFace`.
- `lib/database/database_helper.dart`: schema **v14** com `structure_blocks.door_face TEXT`; `_onCreate` e `insertStructureBlock`/atualização incluem o campo; exportação JSON sobe para **v10**.
- `lib/services/import_service.dart`: aceita backup **v1–v10**; v11+ continua rejeitada com `Versão de backup incompatível`; `structureBlocks.door_face` entra nas colunas importadas. Em v1–v9 o campo ausente vira `null`; valor inválido/não-string em qualquer versão vira `null` e adiciona aviso `'... porta inválida — campo limpo.'`.
- Testes de migração v13→v14, backup v10 com round-trip de `door_face`, importação v1–v10 e rejeição v11.

### Geometria pura — `3d3ddcb`

- Novo `lib/geometry/door_portal.dart`:
  - `doorDefaultClearance = 1.4` m e `doorDefaultNearDistance = 2.0` m.
  - `DoorPortal { face, center, normal, outsidePose }`.
  - `doorPortalFor(block, {clearance})`: calcula centro e normal externa pela face e pelas dimensões/rotação do bloco; `outsidePose` fica recuada na normal e com yaw `atan2(normal.x, normal.z)` em graus.
  - `isNearDoor(pose, block, {maxDistance})`: transforma o observador para o referencial do bloco, exige o lado externo (`outward >= -0.25`) e distância horizontal ao centro da face `<= maxDistance`; suporta bloco rotacionado.
- Novo `test/door_portal_test.dart` com 8 casos (quatro faces, bloco rotacionado, ausência de porta, lado oposto/proximidade e `maxDistance`).

### Interface e vista 3D — `67285a4`

- `lib/screens/structure_screen.dart`:
  - Seletor `block_door_face_selector` no formulário do bloco, com chips `Nenhuma`/`Norte`/`Leste`/`Sul`/`Oeste` (`block_door_face_none`/`_north`/`_east`/`_south`/`_west`), visível apenas para blocos de andar; formas decorativas continuam sem a seção Porta.
  - Salvar `Nenhuma` envia `doorFace: null` e `clearDoorFace: true`; salvar uma face persiste o valor.
  - Em Andar, `_nearestDoorBlock` usa `isNearDoor`; perto da porta aparece `structure_door_enter_button` (`Entrar`, 48 dp) dentro da cena, sem cobrir a barra de passos.
  - `_enterDoor` coloca `WalkWorld` em `outsidePose`, abre `RoomScreen(sceneId, entryFace)` com rota `PageRouteBuilder` de fade de 180 ms (ida e volta) e, ao retornar, reafirma Andar/pose externa e recarrega a estrutura.
  - A folha do bloco continua com `structure_enter_button`; quando há porta, usa o mesmo fluxo de entrada.
- `lib/widgets/structure_3d_view.dart`: `_doorMarkers` desenha o contorno dourado na face marcada voltada para a câmera, com tamanho limitado e pequeno offset na normal; sem mudar hit-test/`draw_order`.
- `lib/screens/room_screen.dart`:
  - `entryFace` opcional e `_entryStart` com mapeamento: norte `(0, -limZ, π)`, sul `(0, +limZ, 0)`, leste `(+limX, 0, -π/2)`, oeste `(-limX, 0, +π/2)`; fallback para `_freeStart` se bloqueado/ausente.
  - `room_door_exit_button` (`Sair`) no AppBar somente com `entryFace`; chama `maybePop`. Sem `entryFace`, o hub mantém o comportamento anterior.
  - `room_door_entry_pose` expõe face/x/z/yaw em Semantics para testes.
- Novo `test/door_flow_test.dart` com 5 testes: seletor marca/limpa porta, decoração não mostra seletor, Andar → `Entrar` → fade → `RoomScreen` na face → `Sair` → pose externa em Andar, hub sem botão de saída e posição inicial correta para as quatro faces.

### Correção descoberta nos testes — `9f1d1d5`

- Testes antigos de migração esperavam `user_version` 13; atualizados para 14 em sete arquivos (`database_migration_test`, `database_v10_migration_test`, `database_v11_migration_test`, `database_v12_migration_test`, `database_v7_test`, `database_v8_migration_test`, `database_v9_migration_test`).
- A migração v14 passou a verificar a existência de `structure_blocks` em `sqlite_master` antes do `ALTER TABLE`, evitando falha em bancos parciais usados por fixtures antigas de v11/v12. Em banco real v13 a tabela existe e a coluna é adicionada; o teste v13→v14 cobre isso.
- Esse endurecimento foi mantido em commit próprio para não misturar a correção com o commit de UI.

## Testes e validação

- **Análise estática:** `flutter analyze --no-pub` final `No issues found! (ran in 22.8s)`; após o código da UI, `No issues found! (ran in 59.6s)`. `git diff --check` limpo.
- **Commit 1:** grupo de 4 arquivos (migração v13→v14, backup, importação, banco S9) `00:09 +53: All tests passed!`.
- **Commit 2:** `test/door_portal_test.dart` `00:00 +8: All tests passed!`.
- **Commit 3:** grupo `door_portal`, `door_flow`, `walk_world`, `walk_mode`, `build_mode`, `room_screen`, `room_cutouts`, `room_objects`: `02:48 +76: All tests passed!`.
- **Widget completo:** `test/widget_test.dart` `03:45 +40: All tests passed!`.
- **Migrações v7–v14:** grupo de 8 arquivos `00:07 +11: All tests passed!`.
- **Demais banco/geometria:** grupo A de 8 arquivos `00:18 +61: All tests passed!`; grupo B de 7 arquivos `00:24 +35: All tests passed!`.
- Cobertura: os **35 arquivos de teste** foram executados em partes, sem uma execução única da suíte completa (orientação do Termux). Somando os grupos há 284 execuções e 274 casos únicos (8 testes de `door_portal` e 2 de v13 repetidos em lotes); todos verdes.
- **Incidente de execução:** uma tentativa de rodar 22 arquivos em um único comando atingiu o timeout de 10 min do terminal e deixou testes sem completar; não foi falha de lógica. Os mesmos arquivos foram rerodados em lotes menores e passaram. A suíte completa em processo único não foi executada.
- As falhas reais encontradas na varredura foram apenas as expectativas antigas de versão 13 e a migração em bancos parciais, corrigidas em `9f1d1d5` e revalidadas.

## Documentos

- `ARCHITECTURE.md`: schema v14/backup v10, `door_portal.dart`, marcador, fluxo de entrada/saída, formulário e limites.
- `PROJECT_STATUS.md` e `HANDOFF.md`: S9.3.2 entregue, schema/backup atuais, resultados de teste, pendências de aparelho e próximo S9.3.3.
- `ROADMAP.md`: S9.3.2 marcado como feito, mantendo S9.3.3 aberto.
- Este relatório 44.

## Não verificado / limites

- Validação visual e de toque em aparelho físico: marcador dourado (oclusão/ângulos baixos), fade de 180 ms, encaixe da câmera na entrada e retorno ao ponto externo; desempenho com muitos blocos também não foi medido.
- CI do push do S9.3.2: **não conferido** (`gh` sem login; não foi possível consultar o GitHub Actions).
- Otimização de culling/desempenho e persistência da pose do observador continuam fora do escopo (S9.3.3).
