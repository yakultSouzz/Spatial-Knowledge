# 12 — Planta com colunas e ajustes do molde
- **Data/Hora (UTC):** 2026-12-05 20:48 UTC
- **Escopo:** vista "Planta" (topo) para criar/mover/remover colunas; colunas (40x40 cm, grade 25 cm) renderizadas no 3D com colisão e memória por toque; margem de 40 cm; malha 50 cm/1 m; hint com altura fixa; reset de sessão para testes.
- **Limitações:** colunas/memórias/medidas só em memória do app; sem divisórias; sem formato não retangular; sem persistência no banco; sem imagem por peça.
- **Correções ao código recebido:** nenhuma (analyze e testes do quarto passaram sem alteração).
- **Validação:** `flutter analyze` = 0 issues. `flutter test` = 37/37 em partes (`test/room_screen_test.dart` 3; `test/database_test.dart test/import_service_test.dart test/perspective_guides_test.dart` 20; `test/widget_test.dart` 14).
