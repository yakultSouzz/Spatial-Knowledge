# 29 — S8.1: estruturas e blocos de ambientes

- **Data/Hora (UTC):** 2026-12-14
- **Branch/HEAD de partida:** main @ `f1bf60d` (working tree limpo)
- **Escopo:** criar estruturas empilháveis com blocos de ambientes, schema **v10**, backup/importação **v6**, hub só com Ambientes/Estruturas, nova `StructureScreen` e documentação. Sem dependências, workflows ou build novos.

## Entregue

### Commit 1 — schema v10
- Banco em versão **10**; `_onCreate` nasce com as tabelas e `_onUpgrade` real com `oldVersion < 10` cria `structures` e `structure_blocks` preservando os dados do v9.
- Tabelas novas:
  - `structures`: `name` obrigatório, `kind` DEFAULT `'building'`, `created_at`, `updated_at`.
  - `structure_blocks`: `structure_id` e `scene_id` **sem FK**, `shape` DEFAULT `'box'`, `label` nulo, `pos_x/pos_y/pos_z` em metros, `rot_y` em graus, `size_w/size_d/size_h`, `sort_order`.
- Modelos `Structure` e `StructureBlock` com `fromMap`/`toMap`/`copyWith`.
- CRUD completo e operações de composição:
  - `addFloorBlock`: copia medidas do ambiente; sem medidas usa **4 × 4 × 3 m**; `pos_x = pos_z = 0`; `pos_y` = soma das alturas; próximo `sort_order`.
  - `reorderStructureBlocks`: valida a lista completa e recalcula `sort_order`/`pos_y` de baixo para cima.
  - `deleteStructure`: apaga blocos e estrutura em transação, **nunca** ambientes.
  - `getStructuresUsingScene`: lista estruturas que usam um ambiente.
- Testes de estruturas e migração v9→v10; expectativa de versão do banco atualizada para **10**.

### Commit 2 — backup v6
- Exportação JSON v6 inclui `structures` e `structureBlocks`; o `.zip`/imagens não mudou.
- `replaceAllData` limpa e reimporta as duas tabelas na ordem correta.
- Importação aceita **v1–v6**; **v7+** é rejeitada com `Versão de backup incompatível`.
- v1–v5 sem as tabelas importam vazio.
- Validação: `name`, `kind` na allowlist, datas, números, `label` e `sort_order`; PKs duplicadas rejeitadas.
- `scene_id` inexistente vira nulo com aviso; `shape` desconhecido vira `'box'` com aviso; bloco com `structure_id` inexistente é rejeitado.
- `BackupPreview` ganhou `structureCount`/`structureBlockCount`.
- Testes T25–T30 em `import_service_test` e zip v6 em `backup_service_test`.

### Commit 3 — hub e tela de estrutura
- `scene_list_screen.dart` agora mostra só **Ambientes** e **Estruturas**; cenas de foto ficam ocultas na lista, mas continuam no banco, backup, portais e texturas.
- A folha **Novo lugar** oferece só **Novo ambiente** e **Nova estrutura**. Criação por foto removida da UI.
- Seções, contagens e ações:
  - `new_structure_button`, `create_structure_dialog`, `structure_kind_<kind>`, `structure_tile_<id>`.
  - Toque na estrutura abre `StructureScreen`.
  - Toque longo permite renomear/excluir.
- Excluir ambiente consulta `getStructuresUsingScene` e avisa: `Ele aparece em N estrutura(s); os blocos continuarão como órfãos.` Os blocos **não** são reescritos.
- `structure_screen.dart` novo:
  - Lista vertical de cima para baixo, com quantidade de andares e altura total.
  - `add_floor_button`, escolha de ambiente, mover para cima/baixo, renomear rótulo e remover.
  - Tocar num bloco com ambiente abre `RoomScreen(sceneId:)`.
  - Bloco órfão mostra `[Ambiente não encontrado]` e só permite remover.
  - Sem 3D, câmera orbital ou renderização volumétrica.
- `getAllStructureBlocks` evita N consultas para contar andares no hub.
- `universe_map_screen.dart` passou a iniciar as duas consultas com `Future.wait`; comportamento visual inalterado.
- `widget_test` ampliado: criação de estrutura, fluxo de andares/reordenação/renomeação/remoção, órfão, aviso ao excluir ambiente usado e hub sem fotos.

### Commit 4 — documentação
- `ROADMAP.md`: S8.1 concluído; Passo B passa a schema **v11**; depois Passo C.
- `ARCHITECTURE.md`: schema v10, tabelas e regras de estruturas/blocos, backup v6 e hub com Ambientes/Estruturas.
- `docs/IDEIAS.md`: decisões do S8.1 e plano atualizado.
- Este relatório.

## Regras de dados

- Estrutura **não** é um tipo de cena; é uma composição vertical de ambientes.
- Bloco guarda uma cópia das dimensões do ambiente; alterar o ambiente depois não reescreve o bloco.
- `shape` está reservado; a UI usa só `'box'`.
- Excluir estrutura apaga seus blocos; excluir ambiente deixa blocos órfãos.
- O hub esconde fotos, mas o mapa, portais e texturas continuam usando esses dados.

## Testes

Executados em partes com `~/flutter/bin/flutter test --no-pub`:

- `test/widget_test.dart`: **22** testes.
- `test/database_test.dart`, `database_migration_test`, `database_v7_test`, `database_v8_migration_test`, `database_v9_migration_test`, `database_structures_test`, `backup_service_test`, `import_service_test`: **57** testes.
- `test/face_orientation_test.dart`, `face_texture_test`, `ground_plane_test`, `perspective_guides_test`, `portal_environment_test`, `room_screen_test`, `viewer_ground_test`, `walk_mode_test`: **66** testes.
- Total: **145** testes passando.

`flutter analyze --no-pub`: **No issues found!**

## Incidentes de teste

- Primeira falha: `hub oculta cenas de foto mas preserva os dados` — `empty_create_place_button` não encontrado; a tela ficava em `CircularProgressIndicator` porque o `_loadHub` fazia awaits sequenciais e o `FutureBuilder` não completava dentro do teste. Solução: iniciar as consultas com `Future.wait` e usar um helper de teste que alterna `runAsync`/`pump` após mutações que disparam recarga.
- `test/database_v7_test.dart` e `test/database_v8_migration_test.dart` ainda esperavam versão **9**; falha exata `Expected: <9> Actual: <10>`. Expectativas e nomes atualizados para v10.
- Toque longo de ambiente abre primeiro o diálogo de ações; os testes passaram a tocar em `delete_environment_button` antes de procurar `delete_environment_dialog`.
- O menu de bloco precisava de `pumpAndSettle` para a animação antes de tocar em `Renomear andar`/`Remover`.
- Sem `flutter_tester` travado e sem `pkill`.

## Commits

- `8fd343e` — `feat(db): adicionar estruturas e blocos no schema v10`
- `1b55910` — `feat(backup): incluir estruturas no backup v6`
- `52ec1c7` — `feat(hub): criar estruturas e empilhar blocos de ambientes`
- Este commit de documentação — `docs: registrar S8.1 (estruturas e blocos, schema v10)`

## Arquivos alterados

- `lib/database/database_helper.dart`
- `lib/models/structure.dart` (novo)
- `lib/models/structure_block.dart` (novo)
- `lib/services/import_service.dart`
- `lib/screens/scene_list_screen.dart`
- `lib/screens/structure_screen.dart` (novo)
- `lib/screens/universe_map_screen.dart`
- `test/database_structures_test.dart` (novo)
- `test/database_v9_migration_test.dart` (novo)
- `test/database_migration_test.dart`
- `test/database_v7_test.dart`
- `test/database_v8_migration_test.dart`
- `test/database_test.dart`
- `test/import_service_test.dart`
- `test/backup_service_test.dart`
- `test/widget_test.dart`
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem renderização 3D, câmera orbital, formas além de `'box'`, colunas como slots ou mundos/pastas.
- **S7.3** continua pendente: colunas e peças volumétricas como slots, com sombra e escala por profundidade.
- Depois: **Passo B — mundos e pastas** (schema **v11**) e **Passo C** (links, busca, grafo e percurso numerado).
