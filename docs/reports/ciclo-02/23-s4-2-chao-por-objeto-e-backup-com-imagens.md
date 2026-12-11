# 23 — S4.2: chão por objeto e backup com imagens

- **Data/Hora (UTC):** 2026-12-11
- **Branch/HEAD de partida:** main @ 57c1c92 (working tree limpo)
- **Escopo:** tornar “pousado no chão” uma escolha por hotspot (schema v8), permitir ligar/desligar isso também em objeto existente e evoluir o backup para `.zip` com as imagens locais. Inclui a investigação do Mapa-múndi vazio, sem alterar o mapa.

## Entregue

### Schema v8: `hotspots.on_ground`
- Coluna nova `on_ground INTEGER NOT NULL DEFAULT 0`, criada no `_onCreate` e por `ALTER TABLE` na migração.
- Migração v7→v8 marca `on_ground = 1` nos hotspots de cenas com `floor_y IS NOT NULL`; hotspots de cenas sem chão continuam `0`.
- `Hotspot` ganhou `onGround` (default `false`), `fromMap`/`toMap`/`copyWith` e helper `DatabaseHelper.updateHotspotOnGround`.
- O backup JSON passou a `version: 4`; a importação aceita v1–v4 e normaliza `on_ground` ausente para `0`, rejeitando valores que não sejam `0`/`1`.
- Novos hotspots nascem com `onGround = false`, mesmo em cena com chão ligado.

### Escolha por objeto no visualizador
- Diálogo de criação ganhou o switch **“Pousado no chão”** (key `hotspot_on_ground_switch`), com o texto: “Objetos pousados mudam de tamanho com a distância e ganham sombra. Objetos flutuando mantêm o tamanho.”
- No modo construtor, pressionar e segurar um hotspot existente abre o mesmo switch; “Salvar” persiste via `updateHotspotOnGround` e atualiza o desenho na hora.
- Regra final: escala/sombra só quando `floor_y != null` **e** `hotspot.onGround` **e** o hotspot está abaixo do horizonte. Objeto flutuante mantém escala original e não ganha sombra, mesmo na cena com chão.
- `_withSpatial` preserva `onGround` ao arrastar, escalar ou rotacionar.

### Backup `.zip` com imagens
- Exportação agora gera `ske_backup.zip` contendo `backup.json` (v4) + pasta `images/`; os caminhos no JSON viram nomes relativos `images/...`.
- Imagens locais de `scenes.image_path`, `hotspots.customIconPath` e `scene_parts.image_path` entram no zip; assets e URLs são mantidos como estão; arquivo local ausente é ignorado sem quebrar a exportação.
- Importação aceita `.json` e `.zip`. No zip, valida `backup.json`, rejeita caminho absoluto, `..`, unidade/colon, link simbólico, entrada duplicada, entrada fora de `backup.json`/`images/`, zip com muitos arquivos ou grande demais.
- Tudo é validado antes de substituir o banco. Imagens do zip vão para `getApplicationDocumentsDirectory()` com nome novo (`backup_<timestamp>_<n>.<ext>`); imagem ausente no zip usa o placeholder existente e só gera aviso.
- A pasta de mídia usada pelo app é a de documentos do app (`getApplicationDocumentsDirectory`), a mesma de `FileService.saveImagePermanently`.
- Dependência nova: apenas `archive: ^4.7.1`. Nenhum workflow, build ou assinatura foi alterado.

## Testes

Executados em partes:

- `test/viewer_ground_test.dart`: **2** — chão só escala objetos `onGround`; flutuante continua em 1.0 e sem sombra; trocar o switch cria sombra, muda a escala e persiste no banco.
- `test/widget_test.dart` + `test/perspective_guides_test.dart`: **25** (18 + 7).
- `test/room_screen_test.dart` + `test/database_test.dart`: **15**.
- `test/import_service_test.dart` + `test/database_migration_test.dart` + `test/database_v7_test.dart` + `test/backup_service_test.dart`: **28**.
- `test/backup_service_test.dart` (5): exporta zip com `backup.json` e imagens; importa zip e copia imagens; imagem ausente vira placeholder; zip slip é rejeitado sem tocar no banco; backup inválido não substitui dados.
- Total executado: **70**.

`flutter analyze --no-pub`: **No issues found!** nos três commits de código.

## Commits

- `feb4c80` — `feat(db): schema v8 com hotspots.on_ground e backup v4`
- `531e2ce` — `feat(viewer): escolher por objeto se está pousado no chão`
- `b03848f` — `feat(backup): incluir imagens em backup zip`

## Investigação: Mapa-múndi vazio

O mapa não está quebrado: `test/widget_test.dart` abre o Mapa-múndi e encontra “Salar de Uyuni” e “Cidade Flutuante”. O estado vazio (“Nenhum lugar no mapa ainda.”) aparece quando a lista filtrada fica vazia.

Causa mais provável para um mapa vazio com dados existentes:
- `UniverseMapScreen._loadMapData` filtra `scene.type != 'environment'`. Se o universo do usuário tiver só **ambientes** (`type='environment'`), o mapa fica vazio de propósito, embora o hub liste esses lugares.
- Portais para ambientes também não desenham aresta, porque o alvo não está em `positions`; os nós de ambientes nem são criados.
- Com uma ou mais cenas do tipo foto, os nós aparecem em círculo no canvas 2000×2000; sem portais, só não há setas.

Não foi alterado código do mapa nesta etapa. Decisão pendente: incluir ambientes no mapa, mostrar estado vazio específico (“só ambientes”) ou manter o mapa apenas para lugares-foto.

## Arquivos alterados

- `lib/models/hotspot.dart`
- `lib/database/database_helper.dart`
- `lib/services/import_service.dart`
- `lib/services/backup_service.dart` (novo)
- `lib/screens/scene_viewer.dart`
- `lib/screens/scene_list_screen.dart`
- `pubspec.yaml`, `pubspec.lock`
- `test/database_migration_test.dart`, `test/database_v7_test.dart`, `test/import_service_test.dart`, `test/viewer_ground_test.dart`, `test/backup_service_test.dart` (novo)
- `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`, este relatório

## Fora de escopo / próximo

- Sem mudança de projeção, câmera, portais ou associações.
- Próximo: **S5** (andar na direção do VP), decidir o comportamento do Mapa-múndi para ambientes e seguir para o Passo B (mundos/pastas).
