# 11 — Molde com medidas ajustáveis
- **Data/Hora (UTC):** 2026-12-05 19:43 UTC
- **Escopo:** substituir o quarto de exemplo por molde limpo; medidas largura/comprimento/altura ajustáveis (presets + sliders); 6 peças vazias com cor e malha de 1 m; aviso "Chegue mais perto" limpa ao andar.
- **Limitações:** medidas/memórias só em memória do app; sem formato não retangular; sem colunas/divisórias; sem persistência no banco; sem imagem por peça.
- **Correções ao código recebido:** nenhuma.
- **Validação:** `flutter analyze` = 0 issues. `flutter test` = 36/36 em partes (`test/room_screen_test.dart` 2; `test/database_test.dart test/import_service_test.dart test/perspective_guides_test.dart` 20; `test/widget_test.dart` 14).
