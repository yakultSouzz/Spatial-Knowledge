# 08 — Moldes v1.1: ajustes após conferência visual
- **Data/Hora (UTC):** 2026-12-05 11:14 UTC
- **Contexto:** v1 (f2ca6c6) conferida no aparelho por capturas dos três modos.
- **Sala:** profundidade estava invertida; agora d = 1/z. Raios param na parede de fundo.
- **Rua/Aérea:** raios a cada 15°; linhas secundárias mais opacas.
- **Rua:** 5 verticais com espaçamento uniforme.
- **Pendência:** assinatura fixa do APK (atualização exigiu desinstalar).
- **Fora de escopo:** persistência de VPs, VPs fora da tela, snap, warping, submarino.
- **Validação:** `flutter analyze` = 0 issues. `flutter test` = 34/34 passou (rodado em duas partes por travamento do carregamento no ambiente: `test/database_test.dart test/import_service_test.dart test/perspective_guides_test.dart` = 20 passados; `test/widget_test.dart` = 14 passados). Nenhum teste alterado.
