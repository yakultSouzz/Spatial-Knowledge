import 'package:flutter_test/flutter_test.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/memory.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('inserts and retrieves a memory', () async {
    final now = DateTime.now();
    final memory = Memory(
      title: 'Memória de teste',
      contentMarkdown: '# Conteúdo\nteste',
      createdAt: now,
      updatedAt: now,
    );

    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    final id = await DatabaseHelper.instance.insertMemory(memory);
    final memories = await DatabaseHelper.instance.getAllMemories();

    expect(id, greaterThan(0));
    expect(memories, hasLength(1));
    expect(memories.first.id, id);
    expect(memories.first.title, memory.title);
    expect(memories.first.contentMarkdown, memory.contentMarkdown);
  });
}
