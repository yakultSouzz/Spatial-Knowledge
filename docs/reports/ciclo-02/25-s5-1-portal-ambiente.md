# 25 — S5.1: portal de foto para ambiente + refinos

- **Data/Hora (UTC):** 2026-12-11
- **Branch/HEAD de partida:** main @ 44c19f2 (working tree limpo)
- **Escopo:** permitir atravessar de uma foto para um ambiente construído por portal, padronizar avisos do visualizador, reorganizar o diálogo do chão e fazer `floor_y` acompanhar as guias. Sem mudança de schema, versão do banco, backup, dependências, workflows ou build.

## Entregue

### Portal de foto para ambiente
- O dropdown de destino do portal agora lista cenas de foto **e** ambientes. Ambientes aparecem como `Nome · ambiente`; a cena de origem continua fora da lista.
- Portal para foto continua abrindo outro `SceneViewer`. Portal para ambiente abre `RoomScreen(sceneId: ...)`. A seta da AppBar volta para a foto de origem, como na navegação entre fotos.
- Portal órfão (destino excluído ou id inexistente) mostra `[Destino não encontrado]` via `showIsekaiMessage` e mantém o hotspot; nada quebra.
- **Exclusão de ambiente:** escolhida a opção mais simples e segura — os portais que apontavam para ele **não são reescritos**. Ficam órfãos e passam pelo aviso acima. Sem schema novo, sem migration e sem escrita extra no banco.
- O hotspot continua sendo comum para escala, sombra e andar (`onGround` decide como antes). O mapa-múndi continua listando só fotos e sem arestas para ambientes.

### Refinos do visualizador
- Todos os avisos do `SceneViewer` passaram para `showIsekaiMessage`, no formato `[ ... ]`: `[Hotspot criado]`, `[Portal criado]`, `[Hotspot atualizado]`, `[Hotspot excluído]`, `[Cena atualizada]`, `[Destino não encontrado]`, `[Toque na imagem para adicionar um ponto]`, entre outros.
- O controle “Pousado no chão” foi reorganizado na criação e no long-press: título e switch na mesma linha, explicação abaixo em largura total e texto menor. A key `hotspot_on_ground_switch` e o comportamento foram mantidos.
- **Horizonte do chão:** ao terminar o arraste de um VP ou trocar o modo das guias, se `floor_y != null`, o novo horizonte derivado dos VPs é gravado em `floor_y` junto das guias, na mesma chamada `updateSceneGuides`, e o desenho é atualizado no mesmo `setState`. Com Chão desligado, `floor_y` continua nulo.
- Modo Andar, chão por objeto, keys e estrutura do hotspot foram preservados.

## Testes

Executados em partes:

- `test/widget_test.dart`: **18**.
- `test/walk_mode_test.dart`: **2**.
- `test/portal_environment_test.dart`: **4** — dropdown lista foto e ambiente; portal abre `RoomScreen` e volta; órfão avisa sem quebrar; excluir ambiente mantém o viewer vivo e o portal vira órfão.
- `test/ground_plane_test.dart` + `test/perspective_guides_test.dart`: **21** (14 + 7).
- `test/viewer_ground_test.dart`: **4** — inclui Chão ligado atualizando `floor_y` e a escala após arrastar o VP, e Chão desligado mantendo nulo.
- `test/room_screen_test.dart` + `test/database_test.dart`: **15**.
- `test/import_service_test.dart` + `test/backup_service_test.dart` + `test/database_migration_test.dart` + `test/database_v7_test.dart`: **28**.
- Total executado: **92**.

`flutter analyze --no-pub`: **No issues found!** nos dois commits de código.

## Commits

- `0b7d830` — `feat(viewer): portal de foto para ambiente construído`
- `6340c60` — `fix(viewer): avisos no estilo do sistema, diálogo e horizonte do chão`

## Incidente de teste

- A execução conjunta `widget_test.dart + walk_mode_test.dart` ficou sem saída e estourou 540 s, sem falha de asserção. Havia processos `flutter_tester` antigos (PIDs 2498 e 27896); depois de encerrá-los, cada arquivo passou separadamente.
- Primeira falha de asserção real durante o ajuste: `test/widget_test.dart:493` — `Found 0 widgets with text "Modo Construtor: Arraste e pinça os objetos. O zoom da imagem está desativado"`, porque o texto agora leva colchetes. Teste atualizado para `[Modo Construtor: ...]` e verde.

## Arquivos alterados

- `lib/screens/scene_viewer.dart`
- `test/portal_environment_test.dart` (novo)
- `test/viewer_ground_test.dart`
- `test/widget_test.dart`
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem mudança de schema, backup, dependências, workflows ou build.
- Portais **ambiente → foto** ficam para o **S7** (peças do molde que viram portais).
- Ordem seguinte: **S7** → **Passo B** (mundos/pastas, schema v9) → **Passo C** (links, busca, grafo e percurso numerado).
