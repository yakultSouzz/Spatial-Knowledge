# Fix: compileSdk 36 em subprojetos

## Causa raiz

O plugin `file_picker` 8.3.7 fixa internamente `compileSdk 34`. O CI falha em
`:file_picker:checkReleaseAarMetadata` porque o AAR exige `compileSdk >= 36`.
A alteração anterior em `android/app/build.gradle.kts` eleva apenas o módulo
`:app`; não altera o `compileSdk` efetivo dos subprojetos de plugins.

## Solução

Adicionar um bloco `subprojects { afterEvaluate { ... } }` no Gradle raiz
(`android/build.gradle.kts`) para sobrescrever `compileSdkVersion(36)` em todos
os subprojetos que exponham a extensão Android, incluindo `:file_picker`.

O override é aplicado após a avaliação de cada subprojeto, garantindo que ele
prevaleça sobre o valor definido internamente pelo plugin.

## Validação

- `android/app/build.gradle.kts`: `compileSdk = 36`.
- `android/build.gradle.kts`: override de `compileSdkVersion(36)` em subprojetos.
- `flutter analyze`: sem issues.
- `flutter test`: todos os testes passam.
- Build do APK é validado pelo CI, pois o ambiente local não possui SDK 36.
