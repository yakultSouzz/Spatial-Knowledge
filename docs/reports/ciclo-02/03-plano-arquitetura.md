# 03 — Plano de Arquitetura do ImportService

- **Data/Hora (UTC):** 2026-12-04 17:15:04 UTC
- **Autor:** CTO/PM (Ciclo 02)
- **Base:** `docs/reports/ciclo-02/01-estado-repositorio.md`, `02-arquivos-criticos.md`
- **Escopo:** Fase 2 do Ciclo 02 — Importação de Backup
- **Não escopo:** Moldes Geométricos (task seguinte), Warping (Fase 3)

## 1. Decisões herdadas (confirmadas)

| # | Decisão | Origem |
|---|---|---|
| D1 | Política de import = **Substituir Tudo** + preview obrigatório | Ciclo 02 |
| D2 | Imagens ausentes = **avisar e continuar** com placeholder + contagem no preview | Ciclo 02 |
| D3 | Schema **v5 mantido** no Ciclo 02 (sem bump) | Ciclo 02 |
| D4 | `is360` órfã = **intocada** (preservada no import) | Ciclo 02 |
| D5 | Warping = Fase 3 | Ciclo 02 |

## 2. Descobertas críticas do dump

- **F1.** Nenhum `Provider` / `ChangeNotifierProvider`. Estado é `StatefulWidget` + `FutureBuilder`. Import dispara refresh via `_reloadScenes()` na UI.
- **F2.** Export = `db.query()` → `jsonEncode`. Chaves de topo: `version` (1), `exportedAt`, `scenes`, `hotspots`, `memories`, `associations`. Linhas cruas incluem `is360`.
- **F3.** Apenas `deleteScene(int)` usa `db.transaction(...)`. Ordem: `associations → hotspots → scenes`.
- **F4.** Não existe método de limpeza global no `DatabaseHelper`.
- **F5.** `file_picker` ausente no `pubspec`. `image_picker` só serve para imagens.
- **F6.** CI roda `flutter test` a cada push.
- **F7.** Modelos sem `==`/`hashCode`/`copyWith`.
- **F8.** `FileService` só persiste imagens de galeria; nenhum método de leitura.

## 3. Estratégia de Importação

### 3.1 Formato de backup aceito
- Somente `version: 1`. Outras versões rejeitadas em `parse()` com `ImportException("Versão de backup incompatível: N")`.
- Estrutura: `{ version: 1, exportedAt: <ISO-8601>, scenes: [...], hotspots: [...], memories: [...], associations: [...] }`.

### 3.2 Validação (em `parse()`, sem tocar no banco)
1. `jsonDecode` — rejeitar `FormatException`.
2. Top-level é `Map<String, dynamic>`.
3. `version == 1`.
4. As 4 chaves de dados existem e são `List`.
5. Cada row tem os campos obrigatórios e só campos conhecidos (whitelist por tabela).
6. Integridade referencial:
   - `hotspot.scene_id` ∈ IDs de `scenes`.
   - `hotspot.targetSceneId` (se ≠ null) ∈ IDs de `scenes`.
   - `association.hotspot_id` ∈ IDs de `hotspots`.
   - `association.memory_id` ∈ IDs de `memories`.
7. Colisão de PK dentro da própria lista → rejeitar.

### 3.3 Preparação de linhas
- Whitelist de colunas:
  - `scenes`: `id, name, image_path, created_at, is360`
  - `hotspots`: `id, scene_id, x_coord, y_coord, type, label, targetSceneId, customIconPath, scale, rotation, zIndex`
  - `memories`: `id, title, content_markdown, created_at, updated_at`
  - `associations`: `hotspot_id, memory_id, relation_type`
- Substituição de imagens ausentes (D2):
  - `scenes[*].image_path` inexistente → `'assets/salar.jpg'`. Contar em `missingSceneImages`.
  - `hotspots[*].customIconPath` inexistente → `null`. Contar em `missingHotspotImages`.

### 3.4 Execução atômica (em `execute()`)
Uma única `db.transaction`:
```
DELETE FROM associations;
DELETE FROM hotspots;
DELETE FROM memories;
DELETE FROM scenes;
INSERT INTO scenes       (linha preparada) ...;
INSERT INTO memories     (linha preparada) ...;
INSERT INTO hotspots     (linha preparada) ...;
INSERT INTO associations (linha preparada) ...;
```
Qualquer exceção dentro da transação → rollback automático do SQLite.

IDs preservados (`INSERT` inclui `id`). `sqlite_sequence` não é resetado — próximos autoincrements continuam do maior já usado.

## 4. Contrato do `ImportService`

Arquivo novo: `lib/services/import_service.dart`

```dart
class ImportException implements Exception {
  final String message;
  const ImportException(this.message);
  @override String toString() => 'ImportException: $message';
}

class BackupPreview {
  final int backupVersion;
  final DateTime? exportedAt;
  final int sceneCount;
  final int hotspotCount;
  final int memoryCount;
  final int associationCount;
  final int missingSceneImages;
  final int missingHotspotImages;
  final List<String> warnings;
}

class ParsedBackup {
  final BackupPreview preview;
  final Map<String, dynamic> _raw;
}

class ImportResult {
  final int importedScenes;
  final int importedHotspots;
  final int importedMemories;
  final int importedAssociations;
}

class ImportService {
  Future<ParsedBackup> parse(String jsonContent);
  Future<ImportResult> execute(ParsedBackup backup);
}
```

## 5. Adição ao `DatabaseHelper`

Adicionar **um** método em `lib/database/database_helper.dart`:

```dart
Future<void> replaceAllData({
  required List<Map<String, dynamic>> scenes,
  required List<Map<String, dynamic>> hotspots,
  required List<Map<String, dynamic>> memories,
  required List<Map<String, dynamic>> associations,
}) async {
  final db = await database;
  await db.transaction((txn) async {
    await txn.delete('associations');
    await txn.delete('hotspots');
    await txn.delete('memories');
    await txn.delete('scenes');
    for (final row in scenes)       { await txn.insert('scenes', row); }
    for (final row in memories)     { await txn.insert('memories', row); }
    for (final row in hotspots)     { await txn.insert('hotspots', row); }
    for (final row in associations) { await txn.insert('associations', row); }
  });
}
```

## 6. UI — `SceneListScreen`

### 6.1 Novo botão na AppBar
Ao lado do `export_backup_button`:
`IconButton(key: Key('import_backup_button'), icon: Icon(Icons.file_download), tooltip: 'Importar backup', onPressed: _confirmImportBackup)`.

### 6.2 Fluxo do `_confirmImportBackup`
1. `FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['json'])`.
2. Ler `File(path).readAsString()`.
3. `parse(content)` — erro → SnackBar com `e.message`, parar.
4. Dialog de preview: contagens + aviso de imagens ausentes + botões Cancelar / Substituir Tudo.
5. Confirmado → `execute(parsed)`.
6. Sucesso → `_reloadScenes()` + SnackBar.
7. Erro → SnackBar, banco intacto.

### 6.3 Chaves de teste
`import_backup_button`, `import_backup_preview_dialog`, `confirm_import_backup_button`, `cancel_import_backup_button`.

## 7. Dependência nova — `file_picker`

- Motivo: escolher arquivo `.json`. `image_picker` não serve.
- `pubspec.yaml` → `dependencies`: `file_picker: ^8.0.0`.
- Android: SAF, sem permissão em `AndroidManifest.xml`.

## 8. Plano de Testes

Arquivo novo `test/import_service_test.dart`:

| # | Teste | Asserção |
|---|---|---|
| T1 | Round-trip fiel | export→parse→execute→export idêntico (ignorando `exportedAt`) |
| T2 | JSON malformado | `parse` lança `ImportException`, DB intocado |
| T3 | Versão inválida | `parse` lança `ImportException` com "Versão" |
| T4 | Backup vazio | `execute` deixa DB zerado |
| T5 | Integridade quebrada | `parse` lança `ImportException` |
| T6 | Imagens ausentes | `preview.missingSceneImages > 0`, `image_path` vira `'assets/salar.jpg'` |
| T7 | Rollback em falha | DB permanece igual após falha injetada |
| T8 | Colisão de PK | `parse` lança `ImportException` |
| T9 | `is360` preservada | `is360 == 1` após import |
| T10 | IDs preservados | IDs `[1,5,9]` mantidos |

Extensão em `test/widget_test.dart`: apenas verificar existência de `import_backup_button`.

## 9. Arquivos a criar/modificar

| Arquivo | Ação |
|---|---|
| `lib/services/import_service.dart` | Criar |
| `lib/database/database_helper.dart` | Adicionar `replaceAllData(...)` |
| `lib/screens/scene_list_screen.dart` | Adicionar botão + `_confirmImportBackup` + imports |
| `pubspec.yaml` | Adicionar `file_picker: ^8.0.0` |
| `test/import_service_test.dart` | Criar |
| `test/widget_test.dart` | Adicionar teste do botão |

## 10. Riscos residuais

| Risco | Mitigação |
|---|---|
| `file_picker` quebrar CI | `flutter pub get && flutter test` antes de commit |
| Widget tests sensíveis à AppBar | Revisar antes de adicionar botão |
| JSON grande estourar memória | Aceitável neste ciclo (backup individual < 1 MB) |
| JSON editado à mão | Validação de `parse` cobre |
| Race com `_reloadScenes()` | Só chamado após `await execute()` |

## 11. Fora de escopo

- Bump de schema v5 → v6.
- Bump de backup `version: 1` → `2`.
- Inclusão de imagens no `.json`.
- Merge de backups.
- Notificação via `ChangeNotifier`.
