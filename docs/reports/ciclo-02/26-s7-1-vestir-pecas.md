# 26 — S7.1: vestir as peças do molde com imagens

- **Data/Hora (UTC):** 2026-12-12
- **Branch/HEAD de partida:** main @ 4412e88 (working tree limpo)
- **Escopo:** permitir que paredes, chão e teto do `RoomScreen` recebam uma imagem (`scene_parts.image_path`), com texturização em perspectiva, cache e remoção segura. Sem mudança de schema, versão do banco, backup, dependências, workflows ou build.

## Entregue

### Commit 1 — matemática pura (`lib/geometry/face_texture.dart`)
- `subdivideFaceQuad`: quad paramétrico subdividido em N×N, gerando triângulos 3D com parâmetros (u,v); N fica configurável.
- `clipTriangleNearPlane` / `clipTrianglesNearPlane`: recorte contra o plano próximo com a mesma regra de `_cut`, interpolando UV junto da posição; devolve 0, 1 ou 2 triângulos.
- `ImageUvRect.cover`: calcula o recorte centralizado da imagem para preencher a face sem distorcer; trata imagem mais larga, mais alta, igual e casos degenerados.
- `vertexUvPixels`: converte (u,v) no retângulo de UV em pixels para `drawVertices`.
- Suposições documentadas no topo (face paramétrica, UV em pixels, plano próximo, winding preservado).

### Commit 2 — vestir no jogo
- Botão **Vestir** na AppBar (`dress_mode_button`, tooltip, ícone de parede, tema dourado). Ligado, mostra “Toque em uma parede, no chão ou no teto para vesti-lo.”.
- Tocar numa face em modo Vestir usa o raycast existente, **sem** o alcance de 1,8 m e **ignorando colunas**. Abre a folha inferior `dress_sheet` com o nome da face, **Escolher imagem** (`dress_pick_button`), **Remover imagem** (`dress_remove_button`, só com imagem) e **Cancelar**.
- Escolha de imagem segue o padrão do `SceneViewer` (`ImagePicker` + `saveImagePermanently`), com costura injetável `RoomScreen.pickDressedImage` para testes.
- Dados: cada face é uma linha `scene_parts` com `part_type` `piece_wall_front|right|back|left`, `piece_floor` ou `piece_ceiling`; `width/height/depth = 0` quando criada só para imagem/memória. A mesma linha pode ter `memory_id` e `image_path`.
- Remover imagem limpa `image_path`; a linha só é apagada se `memory_id` também for nulo. Limpar a memória de uma peça vestida preserva a linha e a imagem.
- `_load` mapeia `part_type` → `image_path` e carrega cada arquivo uma vez em cache `ui.Image`; troca/remoção/saída fazem `dispose`. Arquivo ausente ou inválido cai na cor sólida sem quebrar.
- Desenho: cor base da peça primeiro (transparência aparece), depois `drawVertices` com `ImageShader` e UV `cover`, recorte no plano próximo e arestas por cima. A grade fica desligada nas faces vestidas.
- Escurecimento por face em preto (alpha): frente 0,08; direita 0,12; trás 0,16; esquerda 0,20; chão 0,10; teto 0,04. Subdivisão escolhida: **12×12**.
- Ambientes sem `image_path` continuam no caminho de desenho antigo; planta, colunas, memórias e projeção não mudaram.
- Confirmado: `backup_service` já coleta/restaura `sceneParts.image_path` no `.zip`; nenhuma mudança necessária.

## Testes

Executados em partes:

- `test/widget_test.dart` + `test/walk_mode_test.dart` + `test/portal_environment_test.dart`: **24** (18 + 2 + 4).
- `test/ground_plane_test.dart` + `test/perspective_guides_test.dart` + `test/viewer_ground_test.dart`: **25** (14 + 7 + 4).
- `test/room_screen_test.dart` + `test/face_texture_test.dart`: **23** (12 + 11) — inclui Vestir ligado/desligado, folha com face certa, escolha grava `piece_wall_front`, remoção preserva memória, remoção sem memória apaga a linha, imagem inexistente não quebra, e memória de peça continua abrindo sem Vestir.
- `test/database_test.dart` + `test/database_migration_test.dart` + `test/database_v7_test.dart` + `test/import_service_test.dart` + `test/backup_service_test.dart`: **36**.
- Total executado: **108**.

`flutter analyze --no-pub`: **No issues found!** no Commit 1 e no Commit 2.

## Incidentes de teste

- Primeira falha de asserção: `test/face_texture_test.dart:24` — `Expected: a numeric value within <1e-9> of <100>; Actual: <50.0>` no caso “imagem mais estreita corta verticalmente”. A implementação de `cover` estava correta (altura recortada = 50); a expectativa do teste foi corrigida.
- Primeiro travamento: `flutter test test/room_screen_test.dart` ficou sem saída e estourou 360 s (`Bad state: Cannot close sink while adding stream`). Causa: I/O assíncrono (`File.exists`/`readAsBytes`) e escrita de PNG dentro do fake async do widget test. Corrigido com I/O síncrono em `_decodeImage` e `_writePng`.
- Falha seguinte: `test/room_screen_test.dart:259` — `Expected: <1>; Actual: <0>` ao consultar o banco logo após escolher a imagem. O `Future` da folha só avança depois da animação de fechamento; resolvido com `pumpAndSettle` após o pop antes de aguardar o banco.

## Commits

- `0471917` — `feat(room): utilitários puros para texturizar faces em perspectiva`
- `41dc5a0` — `feat(room): vestir paredes, chão e teto com imagens`
- Este commit de documentação — `docs: registrar S7.1 (vestir peças com imagens)`

## Arquivos alterados

- `lib/geometry/face_texture.dart` (novo)
- `lib/screens/room_screen.dart`
- `test/face_texture_test.dart` (novo)
- `test/room_screen_test.dart`
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem vestir colunas, peças volumétricas novas, slots auto-ajustáveis, portal ambiente → foto, remoção de fundo, recorte de região, escolha esticar × cobrir por peça ou empilhamento. Tudo isso fica para o **S7.2**.
- **S7.2** consome o schema v9; o **Passo B** (mundos/pastas) passa a schema v10; depois **Passo C** (links, busca, grafo e percurso numerado).
