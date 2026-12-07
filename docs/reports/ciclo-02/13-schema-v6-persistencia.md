# 13 — Schema v6: Persistência de Ambientes

- **Data/Hora (UTC):** 2026-12-07 15:29 UTC
- **Decisões travadas:**
  - D-A: Ambiente = Scene com type='environment' (sem tabela nova ambientes)
  - D-B: Warping fica na Fase 3
  - D-C: ROADMAP Fase 2B reordenado — persistência primeiro
- **Escopo deste commit:** DB layer apenas. RoomScreen integra em commit seguinte.
- **Migração v5→v6:**
  - `ALTER TABLE scenes ADD COLUMN type TEXT DEFAULT 'image'`
  - `ALTER TABLE scenes ADD COLUMN width REAL`
  - `ALTER TABLE scenes ADD COLUMN depth REAL`
  - `ALTER TABLE scenes ADD COLUMN height REAL`
  - `CREATE TABLE scene_parts (...)`
- **Backup:** versão do arquivo sobe para 2. Import aceita v1 e v2. Export sempre v2.
- **Fora de escopo:** RoomScreen, recortes, warping, worlds.
