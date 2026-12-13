# 27 — S7.2: faces do molde como portais e refinos do Vestir

- **Data/Hora (UTC):** 2026-12-13
- **Branch/HEAD de partida:** main @ 32ad050 (working tree limpo)
- **Escopo:** transformar as faces do `RoomScreen` em portais para fotos ou outros ambientes, com schema v9 (`scene_parts.target_scene_id`), backup v5, refinos da barra/textura do Vestir e documentação. Sem dependências, workflows ou build novos.

## Entregue

### Commit 1 — refinos do modo Vestir
- A AppBar voltou a priorizar o título do ambiente: o botão do Vestir virou `IconButton` só com ícone, mantendo `Key('dress_mode_button')` e tooltip `Vestir`.
- Estado ligado agora é visível por cor/destaque: fundo dourado e ícone de confirmação; desligado usa o ícone de parede.
- Dica curta em uma linha: `Toque em uma face para vesti-la.`
- **Causa da textura serrilhada/pixelada:** o `ui.ImageShader` não passava `filterQuality`, então usava o default `FilterQuality.none`. Agora usa `FilterQuality.medium`.
- A decodificação continua em resolução cheia: `ui.instantiateImageCodec(bytes)` sem `targetWidth`/`targetHeight`; não há redução de tamanho na leitura.

### Commit 2 — schema v9 e backup v5
- Banco em versão **9**; `_onUpgrade` com `oldVersion < 9` apenas faz `ALTER TABLE scene_parts ADD COLUMN target_scene_id INTEGER`; `_onCreate` já nasce com a coluna.
- `scene_parts.target_scene_id`: nulo por padrão, **sem FK**. `ScenePart` ganhou `targetSceneId`, serialização em `fromMap`/`toMap` e `copyWith`.
- Novas funções de banco `setPiecePortalTarget(sceneId, partType, targetSceneId)` e `clearPiecePortalTarget(sceneId, partType)`:
  - criam a linha `piece_*` com `width/height/depth = 0` se ela não existir;
  - ao definir, alteram somente `target_scene_id`;
  - ao limpar, alteram somente o campo, ou apagam a linha **se** não houver `memory_id`, `image_path` nem `target_scene_id`.
- `deleteScene` continua sem reescrever portais de outras cenas; o portal vira órfão e é tratado na hora de atravessar.
- Exportação JSON agora é **v5** e inclui `target_scene_id`.
- Importação aceita **v1–v5**; v6+ continua rejeitada pela mensagem existente `Versão de backup incompatível`.
- `target_scene_id` entrou na allowlist de `scene_parts`; v1–v4 sem o campo importam como nulo; valor que não seja inteiro é rejeitado.
- Destino inexistente nas cenas do próprio arquivo é convertido para nulo e gera aviso, sem falhar.
- Formato do `.zip` e o fluxo de imagens não mudaram.

### Commit 3 — portais de face no jogo
- Folha do Vestir ganhou `dress_portal_button` (`Portal para…`), lista de fotos e ambientes (exceto o próprio), ícones/medidas curtas e opção `Sem portal` quando há destino.
- A folha mostra o destino atual no formato `Portal → nome`. A escolha grava `scene_parts.target_scene_id`.
- Face com destino recebe aresta dourada mais grossa; a presença é exposta por `Key('portal_face_<part_type>')`.
- Sem Vestir, tocar numa face-portal dentro de 1,8 m abre `portal_face_sheet` com o nome do destino, `portal_cross_button` (`Atravessar`) e, se houver, `portal_memory_button` (`Abrir memória`). Fora do alcance permanece o aviso `Chegue mais perto: ...`.
- Atravessar foto abre `SceneViewer`; ambiente abre `RoomScreen(sceneId: destino)`. A seta padrão da AppBar volta.
- Portal órfão mostra `[Destino não encontrado]` via `showIsekaiMessage`, sem quebrar e sem apagar a peça.
- Face sem portal continua abrindo a memória como antes.
- Imagem, memória e portal podem conviver na mesma linha. Remover imagem ou limpar memória preserva `target_scene_id`; remover a última informação é que apaga a linha.
- Projeção, câmera, colisão, raycast, planta, colunas e o restante do Vestir não mudaram.

### Commit 4 — documentação
- `ROADMAP.md`: S7.1 refinado e S7.2 concluído; próximo é S7.3 (colunas/peças volumétricas como slots com sombra/escala por profundidade), depois Passo B (schema v10) e Passo C.
- `ARCHITECTURE.md`: schema v9, backup v5, regra de dados dos portais de face e `FilterQuality.medium`.
- `docs/IDEIAS.md`: fluxo foto ↔ ambiente nos dois sentidos; portal como propriedade da face, não objeto separado; limites para o S7.3.
- Este relatório.

## Testes

Executados em partes:

- `test/widget_test.dart` + `test/walk_mode_test.dart` + `test/portal_environment_test.dart`: **24** (18 + 2 + 4).
- `test/ground_plane_test.dart` + `test/perspective_guides_test.dart` + `test/viewer_ground_test.dart`: **25** (14 + 7 + 4).
- `test/room_screen_test.dart` + `test/face_texture_test.dart`: **29** (18 + 11), incluindo definição/limpeza de portal, marca visual, travessia para ambiente e foto, portal órfão e face com memória + portal.
- `test/database_test.dart` + `test/database_migration_test.dart` + `test/database_v7_test.dart` + `test/database_v8_migration_test.dart` + `test/import_service_test.dart` + `test/backup_service_test.dart`: **44** (2 + 1 + 4 + 1 + 24 + 6), incluindo migração real v8→v9, definição/limpeza de destino, round-trip v5 e destino inexistente com aviso.
- Total executado: **122**.

`flutter analyze --no-pub`: **No issues found!** em cada commit.

## Incidentes de teste

- Primeira falha: `test/database_migration_test.dart` — `DatabaseException(ffi sqlite_error 1: SqliteException(1): ... no such table: scene_parts ...)` ao executar `ALTER TABLE scene_parts ADD COLUMN target_scene_id INTEGER`. O fixture v7 do teste não criava `scene_parts`; ele foi corrigido para refletir o v7 real.
- Segunda falha: `test/room_screen_test.dart:578` — `Expected: exactly one matching candidate; Actual: Found 2 widgets with type "RoomScreen"` ao empurrar um ambiente sobre outro. A rota anterior continuava no finder; a asserção passou a verificar o título da AppBar do destino.
- Sem travamento de `flutter_tester`.

## Commits

- `ef498f6` — `fix(room): barra superior e textos do modo Vestir`
- `9dfd4d7` — `feat(db): schema v9 com scene_parts.target_scene_id e backup v5`
- `8cd7a47` — `feat(room): faces do molde como portais para outros lugares`
- Este commit de documentação — `docs: registrar S7.2 (portais do molde, schema v9)`

## Arquivos alterados

- `lib/database/database_helper.dart`
- `lib/models/scene_part.dart`
- `lib/services/import_service.dart`
- `lib/screens/room_screen.dart`
- `test/backup_service_test.dart`
- `test/database_migration_test.dart`
- `test/database_v7_test.dart`
- `test/database_v8_migration_test.dart` (novo)
- `test/import_service_test.dart`
- `test/room_screen_test.dart`
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem vestir colunas, criar peças volumétricas, slots, remoção de fundo, recorte de região ou mundos/pastas.
- **S7.3:** colunas e peças volumétricas como slots, com sombra e escala por profundidade.
- Depois: **Passo B** (mundos e pastas, schema v10) e **Passo C** (links, busca, grafo e percurso numerado).
