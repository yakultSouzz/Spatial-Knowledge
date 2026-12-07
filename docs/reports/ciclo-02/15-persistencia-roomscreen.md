# 15 — Persistência completa do RoomScreen

- **Data/Hora (UTC):** 2026-12-07 18:35 UTC
- **Decisões:**
  - D11 = SIM — Paredes/piso/teto são derivadas da geometria; NÃO são SceneParts geométricos.
  - D12 = A — Auto-save em todas as mutações de coluna, dimensão e memória.
  - D13 = A — Memórias de peças (parede/chão/teto) vivem em SceneParts virtuais com part_type='piece_*' e geometria zero.
  - D14 = A — RoomScreen({int? sceneId}). Se null, getOrCreateSingletonEnvironment() cria/recupera 1 ambiente 'environment'.
- **Arquivos alterados:** lib/database/database_helper.dart (3 helpers), lib/screens/room_screen.dart (reescrito), test/room_screen_test.dart (+2 testes).
- **Fora de escopo:** hub listar ambiente (ROADMAP #5), recortes, warping.
- **Nota:** drag de coluna salva no onPanEnd (não a cada frame).
