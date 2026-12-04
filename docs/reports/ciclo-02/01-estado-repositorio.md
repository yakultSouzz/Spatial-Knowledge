# 01 — Estado do Repositório (Auditoria)
- **Data/Hora (UTC):** 2026-12-04 13:22:44 UTC
- **Executado por:** OpenCode (agente CLI)
- **Ambiente:** Linux localhost 6.17.0-PRoot-Distro #1 SMP PREEMPT_DYNAMIC aarch64 GNU/Linux
- **Branch base:** `* main 130c3dd [origin/main] docs: adiciona report da task 34`
- **Último commit:** `130c3dd` — docs: adiciona report da task 34
- **Árvore limpa?** Sim (antes das alterações desta task)

## 1. Git
```text
$ git branch -vv
* main 130c3dd [origin/main] docs: adiciona report da task 34

$ git status --short --branch
## main...origin/main

$ git log --oneline -15
130c3dd docs: adiciona report da task 34
016055e docs: atualiza roadmap com moldes geometricos e encerra ciclo 01
926f8a4 docs: adiciona report da task 33
5deb302 fix(ui): corrige dialogo de nova cena para usar a galeria
51016e7 docs: adiciona report da task 32
e354d5f docs: finaliza documentacao de handoff do ciclo 01
c26a58f docs: adiciona report da task 31
5db3126 feat(ui): implementa experiencia point-and-click e transicao de camera fade
eb0fc24 docs: adiciona report da task 30
804d9dc feat(core): implementa mundo vazio e navegacao point-and-click
abc3197 docs: adiciona report da task 29
1755c95 feat(map): implementa mapa visual do universo com conexoes de portais
d1d0ec3 docs: adiciona report da task 28
162de4a refactor(ui): remove modo 360 e consolida perspectiva de primeira pessoa
70f453c docs: adiciona report da task 27

$ git tag --list
(sem tags)

$ git remote -v
origin	git@github.com:yakultSouzz/Spatial-Knowledge.git (fetch)
origin	git@github.com:yakultSouzz/Spatial-Knowledge.git (push)
```

## 2. Estrutura de diretórios
```text
.
./.dart_tool
./.git
./.github
./.github/workflows
./.idea
./.idea/libraries
./.idea/runConfigurations
./android
./android/.gradle
./android/.kotlin
./android/.kotlin/sessions
./android/app
./android/app/src
./android/app/src/debug
./android/app/src/main
./android/app/src/main/java
./android/app/src/main/java/io
./android/app/src/main/java/io/flutter
./android/app/src/main/java/io/flutter/plugins
./android/app/src/main/kotlin
./android/app/src/main/kotlin/com
./android/app/src/main/kotlin/com/eduardo
./android/app/src/main/kotlin/com/eduardo/ske
./android/app/src/main/res
./android/app/src/main/res/drawable
./android/app/src/main/res/drawable-v21
./android/app/src/main/res/mipmap-hdpi
./android/app/src/main/res/mipmap-mdpi
./android/app/src/main/res/mipmap-xhdpi
./android/app/src/main/res/mipmap-xxhdpi
./android/app/src/main/res/mipmap-xxxhdpi
./android/app/src/main/res/values
./android/app/src/main/res/values-night
./android/app/src/profile
./android/build
./android/gradle
./android/gradle/wrapper
./assets
./build
./docs
./docs/reports
./docs/reports/ciclo-02
./lib
./lib/database
./lib/models
./lib/screens
./lib/services
./linux
./linux/flutter
./linux/flutter/ephemeral
./linux/flutter/ephemeral/.plugin_symlinks
./linux/runner
./test
```

## 3. Arquivos em lib/
```text
$ find lib -type f -name "*.dart" | sort
lib/database/database_helper.dart
lib/main.dart
lib/models/association.dart
lib/models/hotspot.dart
lib/models/memory.dart
lib/models/scene.dart
lib/screens/memory_viewer.dart
lib/screens/scene_list_screen.dart
lib/screens/scene_viewer.dart
lib/screens/universe_map_screen.dart
lib/services/file_service.dart

---
$ wc -l lib/**/*.dart lib/*.dart 2>/dev/null | tail -1
 2649 total
```

## 4. Dependências (pubspec)
```text
$ sed -n '/^name:/,/^flutter:/p' pubspec.yaml
name: ske
description: "A new Flutter project."
# The following line prevents the package from being accidentally published to
# pub.dev using `flutter pub publish`. This is preferred for private packages.
publish_to: 'none' # Remove this line if you wish to publish to pub.dev

# The following defines the version and build number for your application.
# A version number is three numbers separated by dots, like 1.2.43
# followed by an optional build number separated by a +.
# Both the version and the builder number may be overridden in flutter
# build by specifying --build-name and --build-number, respectively.
# In Android, build-name is used as versionName while build-number used as versionCode.
# Read more about Android versioning at https://developer.android.com/studio/publish/versioning
# In iOS, build-name is used as CFBundleShortVersionString while build-number is used as CFBundleVersion.
# Read more about iOS versioning at
# https://developer.apple.com/library/archive/documentation/General/Reference/InfoPlistKeyReference/Articles/CoreFoundationKeys.html
# In Windows, build-name is used as the major, minor, and patch parts
# of the product and file versions while build-number is used as the build suffix.
version: 1.0.0+1

environment:
  sdk: ^3.14.0

# Dependencies specify other packages that your package needs in order to work.
# To automatically upgrade your package dependencies to the latest versions
# consider running `flutter pub upgrade --major-versions`. Alternatively,
# dependencies can be manually updated by changing the version numbers below to
# the latest version available on pub.dev. To see which dependencies have newer
# versions available, run `flutter pub outdated`.
dependencies:
  flutter:
    sdk: flutter
  provider: ^6.1.2
  sqflite: ^2.3.3+1
  path_provider: ^2.1.3
  flutter_quill: ^11.6.0
  flutter_quill_extensions: ^11.0.0
  path: ^1.9.0
  image_picker: ^1.1.2
  sensors_plus: ^6.1.1
  share_plus: ^10.1.4
  material_ui: ^1.1.0

  # The following adds the Cupertino Icons font to your application.
  # Use with the CupertinoIcons class for iOS style icons.
  cupertino_icons: ^1.0.8
  sqflite_common_ffi: ^2.4.7

dev_dependencies:
  flutter_test:
    sdk: flutter

  # The "flutter_lints" package below contains a set of recommended lints to
  # encourage good coding practices. The lint set provided by the package is
  # activated in the `analysis_options.yaml` file located at the root of your
  # package. See that file for information about deactivating specific lint
  # rules and activating additional ones.
  flutter_lints: ^6.0.0

# For information on the generic Dart part of this file, see the
# following page: https://dart.dev/tools/pub/pubspec

# The following section is specific to Flutter packages.
flutter:

---
$ sed -n '/^dependencies:/,/^dev_dependencies:/p' pubspec.yaml
dependencies:
  flutter:
    sdk: flutter
  provider: ^6.1.2
  sqflite: ^2.3.3+1
  path_provider: ^2.1.3
  flutter_quill: ^11.6.0
  flutter_quill_extensions: ^11.0.0
  path: ^1.9.0
  image_picker: ^1.1.2
  sensors_plus: ^6.1.1
  share_plus: ^10.1.4
  material_ui: ^1.1.0

  # The following adds the Cupertino Icons font to your application.
  # Use with the CupertinoIcons class for iOS style icons.
  cupertino_icons: ^1.0.8
  sqflite_common_ffi: ^2.4.7

dev_dependencies:
```

## 5. Banco de dados (schema e versão)
```text
$ grep -rnE "version *[:=]|onCreate|onUpgrade|CREATE TABLE|ALTER TABLE" lib/ 2>/dev/null | head -80
lib/database/database_helper.dart:32:        version: 5,
lib/database/database_helper.dart:34:        onCreate: _onCreate,
lib/database/database_helper.dart:35:        onUpgrade: _onUpgrade,
lib/database/database_helper.dart:43:        version: 5,
lib/database/database_helper.dart:45:        onCreate: _onCreate,
lib/database/database_helper.dart:46:        onUpgrade: _onUpgrade,
lib/database/database_helper.dart:54:      version: 5,
lib/database/database_helper.dart:56:      onCreate: _onCreate,
lib/database/database_helper.dart:57:      onUpgrade: _onUpgrade,
lib/database/database_helper.dart:65:  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
lib/database/database_helper.dart:68:        'ALTER TABLE hotspots ADD COLUMN targetSceneId INTEGER',
lib/database/database_helper.dart:73:        'ALTER TABLE scenes ADD COLUMN is360 INTEGER DEFAULT 0',
lib/database/database_helper.dart:78:        'ALTER TABLE hotspots ADD COLUMN customIconPath TEXT',
lib/database/database_helper.dart:83:        'ALTER TABLE hotspots ADD COLUMN scale REAL DEFAULT 1.0',
lib/database/database_helper.dart:86:        'ALTER TABLE hotspots ADD COLUMN rotation REAL DEFAULT 0.0',
lib/database/database_helper.dart:89:        'ALTER TABLE hotspots ADD COLUMN zIndex INTEGER DEFAULT 0',
lib/database/database_helper.dart:94:  Future<void> _onCreate(Database db, int version) async {
lib/database/database_helper.dart:96:      CREATE TABLE scenes (
lib/database/database_helper.dart:105:      CREATE TABLE hotspots (
lib/database/database_helper.dart:121:      CREATE TABLE memories (
lib/database/database_helper.dart:130:      CREATE TABLE associations (
```

**Interpretação:** versão detectada = **v5**; tabelas = **scenes, hotspots, memories, associations**.

## 6. Backup / Export
```text
$ grep -rlnE "export|backup|toJson|share_plus|Share\." lib/ 2>/dev/null | sort
lib/database/database_helper.dart
lib/screens/memory_viewer.dart
lib/screens/scene_list_screen.dart

$ grep -rnE "class .*Model|toMap|fromMap|toJson|fromJson" lib/ 2>/dev/null | head -80
lib/models/scene.dart:14:  factory Scene.fromMap(Map<String, dynamic> map) {
lib/models/scene.dart:23:  Map<String, dynamic> toMap() {
lib/models/hotspot.dart:28:  factory Hotspot.fromMap(Map<String, dynamic> map) {
lib/models/hotspot.dart:44:  Map<String, dynamic> toMap() {
lib/models/memory.dart:16:  factory Memory.fromMap(Map<String, dynamic> map) {
lib/models/memory.dart:26:  Map<String, dynamic> toMap() {
lib/models/association.dart:12:  factory Association.fromMap(Map<String, dynamic> map) {
lib/models/association.dart:20:  Map<String, dynamic> toMap() {
lib/database/database_helper.dart:143:    return db.insert('scenes', scene.toMap());
lib/database/database_helper.dart:164:    return _database!.insert('hotspots', hotspot.toMap());
lib/database/database_helper.dart:191:    return Scene.fromMap(rows.first);
lib/database/database_helper.dart:196:    return rows.map((row) => Scene.fromMap(row)).toList();
lib/database/database_helper.dart:209:    return Scene.fromMap(rows.first);
lib/database/database_helper.dart:216:        .map((row) => Hotspot.fromMap(row))
lib/database/database_helper.dart:354:    return db.insert('memories', memory.toMap());
lib/database/database_helper.dart:358:    await _database!.insert('associations', association.toMap());
lib/database/database_helper.dart:426:    return Memory.fromMap(rows.first);
lib/database/database_helper.dart:432:    return rows.map((row) => Memory.fromMap(row)).toList();
lib/database/database_helper.dart:442:    return rows.map((row) => Hotspot.fromMap(row)).toList();
lib/screens/memory_viewer.dart:45:        return Document.fromJson(decoded);
lib/screens/memory_viewer.dart:48:        return Document.fromJson([
lib/screens/memory_viewer.dart:163:          contentMarkdown: jsonEncode(_controller.document.toDelta().toJson()),
```

**Arquivos candidatos a receber o ImportService:** `lib/services/` (novo serviço), `lib/database/database_helper.dart` (operações transacionais e mapeamento), `lib/models/*.dart` (`fromMap`/`toMap` existentes) e `lib/screens/scene_list_screen.dart` (ponto de entrada de UI para importar backup).

## 7. CI/CD
```text
$ test -f .github/workflows/*.yml && cat .github/workflows/*.yml | head -60
name: Build Android APK
on:
  push:
    branches: [ "main" ]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: 'zulu'
          java-version: '17'
      - uses: subosito/flutter-action@v2
        with:
          channel: 'stable'
          cache: true
      - name: Install dependencies
        run: flutter pub get
      - name: Run tests
        run: flutter test
      - name: Build APK
        run: flutter build apk --release
      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: app-release
          path: build/app/outputs/flutter-apk/app-release.apk
```

## 8. Observações do executor
- **Divergências encontradas:**
  - O `ROADMAP.md` ainda listava suporte a imagens panorâmicas 360°, removido do código no Ciclo 01; item eliminado nesta task.
  - Moldes Geométricos e Importação de Backup estavam na Fase 3; foram promovidos para a Fase 2 conforme a nova diretriz.
  - A coluna legada `is360` permanece no schema/migração v5, embora o recurso 360° não exista mais na UI e no modelo `Scene`.
  - Os diretórios raiz `./build` e `./.dart_tool` aparecem na árvore porque os padrões de exclusão removem apenas seus conteúdos internos, não os próprios diretórios.
  - Não há tags no repositório.
- **Riscos identificados:**
  - Não existe `ImportService` nem `fromJson`; a importação exigirá validação de versão, transação atômica e definição de conflitos de IDs.
  - O backup atual é apenas JSON; caminhos de imagens locais podem não existir no dispositivo de destino.
  - A estratégia de importação precisa considerar a coluna legada `is360` e possíveis diferenças de schema entre versões.
  - Não há testes de importação no momento.
- **Recomendações para o Ciclo 02:**
  - Criar `ImportService` com preview, confirmação, validação de schema/versão e transação atômica.
  - Definir política de conflito (substituir, mesclar ou gerar novos IDs) antes de escrever no banco.
  - Validar/copiar arquivos de imagem referenciados pelo JSON ou incluir os arquivos no pacote de backup.
  - Reutilizar `toMap`/`fromMap` dos modelos, adicionando métodos `fromJson` quando necessário.
  - Adicionar testes de round-trip exportação/importação e de falha/rollback.
