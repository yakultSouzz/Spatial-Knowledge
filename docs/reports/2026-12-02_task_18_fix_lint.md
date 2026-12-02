# Task 18 - Hotfix Lint Release Android

- STATUS: SUCESSO
- ARQUIVOS ATUALIZADOS:
  - `android/app/build.gradle.kts`
- GIT PUSH: Sucesso (`8f6cbb4` em `origin/main`)
- OBSERVAÇÕES:
  - Adicionado bloco `lint { checkReleaseBuilds = false; abortOnError = false }` no `android {}` do `build.gradle.kts` para contornar crash do Lint no `:image_picker_android:lintVitalAnalyzeRelease`.
