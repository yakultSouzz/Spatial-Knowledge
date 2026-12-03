# Task 21 - Fix Panorama Dependency

- STATUS: SUCESSO
- ARQUIVOS ATUALIZADOS:
  - `pubspec.yaml`
  - `pubspec.lock`
  - `lib/screens/scene_viewer.dart`
- TESTES:
  - `flutter pub get`: ok
  - `flutter analyze`: sem issues
  - `flutter test`: 7/7 testes passando
- GIT PUSH: Sucesso (`bc15f04` em `origin/main`)
- OBSERVAÇÕES:
  - Substituído `panorama` (obsoleto, dependia de `motion_sensors`/jcenter) por `panorama_viewer: ^3.0.0`.
  - `SceneViewer` atualizado para `PanoramaViewer` com import `hide Hotspot` para evitar conflito com o modelo `Hotspot`.
  - Lógica 2D/InteractiveViewer e demais fluxos mantidos intactos.
