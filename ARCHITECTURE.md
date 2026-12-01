# ARCHITECTURE

## Modelo de Dados (SQLite)
O banco de dados será local e conterá as seguintes tabelas principais:
1. scenes: id, name, image_path, created_at.
2. hotspots: id, scene_id, x_coord, y_coord, type, label.
3. memories: id, title, content_markdown, created_at, updated_at.
4. associations: hotspot_id, memory_id, relation_type.

## Stack
- UI: Flutter (Material 3).
- Editor de Texto: Flutter Quill ou AppFlowy Editor (para suportar Markdown e Imagens).
- Banco: SQLite via pacote sqflite ou drift.
