# Task 16 - Seletor de Galeria e Persistência Local

- STATUS: SUCESSO
- ARQUIVOS ATUALIZADOS:
  - `pubspec.yaml`
  - `pubspec.lock`
  - `android/app/src/main/AndroidManifest.xml`
  - `lib/services/file_service.dart`
  - `lib/screens/scene_viewer.dart`
  - `test/widget_test.dart`
- TESTES:
  - `flutter pub get`: ok
  - `flutter analyze`: sem issues
  - `flutter test`: 6/6 testes passando
- GIT PUSH: Sucesso (`1a55c08` em `origin/main`)
- OBSERVAÇÕES:
  - Adicionado `image_picker` e permissões Android para leitura de imagens.
  - `FileService.saveImagePermanently` copia imagem selecionada para `getApplicationDocumentsDirectory()` com nome único e retorna caminho absoluto.
  - Edição de cena ganhou botão de galeria; caminho salvo preenche o campo. Renderização suporta `http` (`Image.network`), caminho absoluto `/` (`Image.file`) e demais casos (`Image.asset`).
  - Sem alteração no banco de dados. Teste de edição por texto mantido; ajustes pontuais de sincronização nos testes para estabilidade com animação contínua.
