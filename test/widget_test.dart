import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/geometry/orbit_camera.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/models/structure.dart';
import 'package:ske/models/structure_block.dart';
import 'package:ske/screens/memory_viewer.dart';
import 'package:ske/screens/room_screen.dart';
import 'package:ske/screens/scene_list_screen.dart';
import 'package:ske/screens/scene_viewer.dart';
import 'package:ske/screens/structure_screen.dart';
import 'package:ske/screens/universe_map_screen.dart';
import 'package:ske/theme/isekai_theme.dart';
import 'package:ske/widgets/structure_3d_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _settleDb(WidgetTester tester, {int ms = 300}) async {
  for (var round = 0; round < 5; round++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration(milliseconds: ms));
    });
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _clearStructuresAndEnvironments() async {
  for (final structure in await DatabaseHelper.instance.getAllStructures()) {
    await DatabaseHelper.instance.deleteStructure(structure.id!);
  }
  for (final scene in await DatabaseHelper.instance.getAllScenes()) {
    if (scene.type == 'environment') {
      await DatabaseHelper.instance.deleteScene(scene.id!);
    }
  }
}

Finder memoryContentContaining(String text) {
  return find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText().contains(text),
  );
}

Finder _choiceChip(String label) {
  return find.byWidgetPredicate(
    (widget) => widget is ChoiceChip && (widget.label as Text).data == label,
  );
}

double _channelLuminance(int value) {
  final channel = value / 255.0;
  return channel <= 0.03928
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  final red = _channelLuminance((color.r * 255).round());
  final green = _channelLuminance((color.g * 255).round());
  final blue = _channelLuminance((color.b * 255).round());
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
}

double _contrastRatio(Color a, Color b) {
  final first = _relativeLuminance(a);
  final second = _relativeLuminance(b);
  final lighter = math.max(first, second);
  final darker = math.min(first, second);
  return (lighter + 0.05) / (darker + 0.05);
}

Future<void> _toggleStructureView(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('structure_view_toggle')));
  await tester.pumpAndSettle();
  final option = find.byKey(const Key('structure_view_toggle_option'));
  expect(option, findsOneWidget);
  await tester.tap(option);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late Scene salarScene;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await DatabaseHelper.instance.initDb(databasePath: inMemoryDatabasePath);
    await DatabaseHelper.instance.seedDatabase();
    final scenes = await DatabaseHelper.instance.getAllScenes();
    salarScene = scenes.first;
  });

  setUp(() async {
    await _clearStructuresAndEnvironments();
  });

  testWidgets('hub oculta cenas de foto mas preserva os dados', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Universo Mental'), findsOneWidget);
    expect(find.byKey(const Key('scene_tile_1')), findsNothing);
    expect(find.text('Salar de Uyuni'), findsNothing);
    expect(find.byKey(const Key('empty_create_place_button')), findsOneWidget);

    await tester.runAsync(() async {
      final scenes = await DatabaseHelper.instance.getAllScenes();
      expect(scenes.any((scene) => scene.name == 'Salar de Uyuni'), isTrue);
    });
  });


  testWidgets('hub mostra ambientes em carrossel horizontal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    late List<int> ids;
    await tester.runAsync(() async {
      final now = DateTime.now();
      ids = [];
      for (final name in ['Sala A', 'Sala B', 'Sala C']) {
        ids.add(
          await DatabaseHelper.instance.insertScene(
            Scene(
              name: name,
              imagePath: '',
              createdAt: now,
              type: 'environment',
              width: 4,
              depth: 5,
              height: 2.8,
            ),
          ),
        );
      }
    });
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await _settleDb(tester, ms: 500);

    final carousel = find.byKey(const Key('scene_carousel'));
    expect(carousel, findsOneWidget);
    expect(tester.widget<ListView>(carousel).scrollDirection, Axis.horizontal);
    final first = find.byKey(Key('scene_tile_${ids.first}'));
    expect(first, findsOneWidget);
    expect(find.byKey(Key('scene_tile_${ids[1]}')), findsOneWidget);
    final before = tester.getTopLeft(first).dx;

    await tester.drag(carousel, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(first).dx, lessThan(before));
    expect(tester.takeException(), isNull);
  });

  testWidgets('SceneViewer edits and persists rich text memory', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('scene_interactive_viewer')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_1')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_2')), findsOneWidget);
    expect(find.byKey(const Key('hotspot_3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(find.text('O EIXO (Propósito)'), findsOneWidget);
    expect(memoryContentContaining('Tornar-se um polímata'), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_edit_button')));
    await tester.pump();

    expect(find.byKey(const Key('memory_title_field')), findsOneWidget);
    expect(find.byKey(const Key('memory_save_button')), findsOneWidget);
    expect(find.byType(QuillSimpleToolbar), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('memory_title_field')),
      'O EIXO (Editado)',
    );
    final editor = tester.widget<QuillEditor>(
      find.byKey(const Key('memory_editor')),
    );
    editor.controller.document.insert(
      editor.controller.document.length - 1,
      ' Novo texto persistido.',
    );
    editor.controller.formatText(0, 6, const BoldAttribute());
    await tester.pump();

    await tester.tap(find.byKey(const Key('memory_save_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    late String savedContent;
    await tester.runAsync(() async {
      final memory = await DatabaseHelper.instance.getMemoryByHotspotId(1);
      savedContent = memory!.contentMarkdown;
    });
    final decodedDelta = jsonDecode(savedContent);
    expect(decodedDelta, isA<List<dynamic>>());
    expect(savedContent, contains('"bold":true'));
    expect(savedContent, contains('Novo texto persistido.'));

    expect(find.text('Memória salva com sucesso'), findsAtLeastNWidgets(1));
    expect(find.text('O EIXO (Editado)'), findsOneWidget);
    expect(memoryContentContaining('Novo texto persistido.'), findsOneWidget);
    expect(find.byKey(const Key('memory_edit_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_back_button')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(MemoryViewerScreen), findsNothing);

    await tester.tap(find.byKey(const Key('hotspot_1')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(find.text('O EIXO (Editado)'), findsOneWidget);
    expect(memoryContentContaining('Novo texto persistido.'), findsOneWidget);
  });

  testWidgets('SceneViewer creates hotspot with associated memory', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('add_hotspot_button')));
    await tester.pump();

    expect(
      find.text('[Toque na imagem para adicionar um ponto]'),
      findsAtLeastNWidgets(1),
    );

    await tester.tapAt(const Offset(100, 100));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.byKey(const Key('new_memory_title_field')), findsOneWidget);
    expect(find.byKey(const Key('new_memory_content_field')), findsOneWidget);
    expect(find.byKey(const Key('add_hotspot_icon_button')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('new_memory_title_field')),
      'Novo Ponto de Memória',
    );
    await tester.enterText(
      find.byKey(const Key('new_memory_content_field')),
      'Conteúdo do novo hotspot',
    );
    await tester.tap(find.byKey(const Key('save_hotspot_button')));
    await _settleDb(tester, ms: 500);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(const Key('add_hotspot_button')), findsOneWidget);

    late int createdHotspotId;
    await tester.runAsync(() async {
      final hotspots = await DatabaseHelper.instance.getHotspotsForScene(1);
      createdHotspotId = hotspots
          .firstWhere((hotspot) => hotspot.label == 'Novo Ponto de Memória')
          .id!;
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(Key('hotspot_$createdHotspotId')), findsOneWidget);

    await tester.tap(find.byKey(Key('hotspot_$createdHotspotId')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(MemoryViewerScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(MemoryViewerScreen),
        matching: find.text('Novo Ponto de Memória'),
      ),
      findsOneWidget,
    );
    expect(memoryContentContaining('Conteúdo do novo hotspot'), findsOneWidget);

    await tester.tap(find.byKey(const Key('memory_back_button')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    expect(find.byKey(Key('hotspot_$createdHotspotId')), findsOneWidget);

    await tester.longPress(find.byKey(Key('hotspot_$createdHotspotId')));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      find.text('Deseja excluir este ponto e sua memória associada?'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('confirm_delete_hotspot_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byKey(Key('hotspot_$createdHotspotId')), findsNothing);

    await tester.runAsync(() async {
      final hotspots = await DatabaseHelper.instance.getHotspotsForScene(1);
      expect(
        hotspots.any((hotspot) => hotspot.id == createdHotspotId),
        isFalse,
      );
      final memories = await DatabaseHelper.instance.getAllMemories();
      expect(
        memories.any((memory) => memory.title == 'Novo Ponto de Memória'),
        isFalse,
      );
    });
  });

  testWidgets('SceneViewer navigates to another scene through portal hotspot', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('hotspot_4')), findsOneWidget);

    await tester.tap(find.byKey(const Key('hotspot_4')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 700));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(find.byType(SceneViewer), findsWidgets);
    expect(find.text('Cidade Flutuante'), findsWidgets);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Salar de Uyuni'), findsWidgets);
    expect(find.byKey(const Key('hotspot_1')), findsOneWidget);
  });

  testWidgets('SceneViewer edits scene name and updates AppBar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('edit_scene_button')));
    await tester.pump();

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('edit_scene_name_field')),
      'Salar Editado',
    );
    await tester.tap(find.byKey(const Key('save_scene_edit_button')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Salar Editado'), findsWidgets);
    expect(find.text('[Cena atualizada]'), findsAtLeastNWidgets(1));

    await tester.runAsync(() async {
      final scene = await DatabaseHelper.instance.getSceneById(1);
      await DatabaseHelper.instance.updateScene(
        Scene(
          id: scene!.id,
          name: 'Salar de Uyuni',
          imagePath: scene.imagePath,
          createdAt: scene.createdAt,
        ),
      );
    });
  });

  testWidgets('hub exclui ambiente pelo toque longo', (
    WidgetTester tester,
  ) async {
    late int sceneId;
    await tester.runAsync(() async {
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Ambiente para excluir na UI',
          imagePath: '',
          createdAt: DateTime.now(),
          type: 'environment',
          width: 4,
          depth: 4,
          height: 2.8,
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(Key('scene_tile_$sceneId')), findsOneWidget);

    await tester.longPress(find.byKey(Key('scene_tile_$sceneId')));
    await tester.pump();
    expect(find.byKey(const Key('environment_actions_dialog')), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete_environment_button')));
    await _settleDb(tester);

    expect(find.byKey(const Key('delete_environment_dialog')), findsOneWidget);
    expect(
      find.textContaining("Deseja excluir o ambiente 'Ambiente para excluir"),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('confirm_delete_environment_button')),
    );
    await _settleDb(tester, ms: 500);
    await _settleDb(tester, ms: 500);

    expect(find.byKey(Key('scene_tile_$sceneId')), findsNothing);
    expect(find.text('[Lugar excluído]'), findsOneWidget);
    await _settleDb(tester, ms: 500);
    expect(tester.takeException(), isNull);
  });

  testWidgets('SceneViewer renders custom hotspot icon image', (
    WidgetTester tester,
  ) async {
    late int hotspotId;
    await tester.runAsync(() async {
      hotspotId = await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: 1,
          xCoord: 0.2,
          yCoord: 0.2,
          type: 'orientation',
          label: 'Baú',
          customIconPath: '/tmp/icone_bau_fake.png',
          scale: 1.4,
          rotation: 0.3,
          zIndex: 2,
        ),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final iconFinder = find.byKey(Key('hotspot_icon_$hotspotId'));
    expect(iconFinder, findsOneWidget);
    expect(tester.widget<Image>(iconFinder), isA<Image>());

    await tester.tap(find.byKey(Key('hotspot_$hotspotId')));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    expect(find.text('[Nenhuma memória associada]'), findsOneWidget);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.deleteHotspot(hotspotId);
    });
  });

  testWidgets('SceneViewer toggles builder mode', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: salarScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('scene_interactive_viewer')), findsOneWidget);

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      find.text(
        '[Modo Construtor: Arraste e pinça os objetos. O zoom da imagem está desativado]',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    expect(find.byKey(const Key('builder_mode_button')), findsOneWidget);
  });

  testWidgets('UniverseMapScreen opens and shows scene names', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SceneListScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('open_universe_map_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Mapa-múndi'), findsOneWidget);
    expect(find.text('Salar de Uyuni'), findsOneWidget);
    expect(find.text('Cidade Flutuante'), findsOneWidget);
  });

  testWidgets('hub mostra estado vazio e cria o primeiro ambiente', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SceneListScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Nenhum lugar neste mundo ainda'), findsOneWidget);
    expect(
      find.text('Crie seu primeiro lugar para começar a construir seu mundo.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('empty_create_place_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('empty_create_place_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Novo lugar'), findsOneWidget);
    expect(find.byKey(const Key('new_photo_place_option')), findsNothing);
    expect(find.byKey(const Key('new_structure_button')), findsOneWidget);
    expect(find.byKey(const Key('add_environment_button')), findsOneWidget);
    expect(find.text('Ambiente construído'), findsOneWidget);

    await tester.tap(find.byKey(const Key('add_environment_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('create_environment_dialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('new_environment_name_field')),
      'Primeiro Ambiente',
    );
    await tester.tap(find.byKey(const Key('save_environment_button')));
    await tester.pump();
    await _settleDb(tester, ms: 600);
    await _settleDb(tester, ms: 400);

    expect(find.text('Primeiro Ambiente'), findsWidgets);
    await tester.runAsync(() async {
      final environments = (await DatabaseHelper.instance.getAllScenes())
          .where((scene) => scene.type == 'environment')
          .toList();
      expect(environments.single.name, 'Primeiro Ambiente');
    });
  });

  testWidgets('builder mode drag persists hotspot position', (
    WidgetTester tester,
  ) async {
    late Scene testScene;
    late Hotspot original;
    await tester.runAsync(() async {
      final sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Cena de blocagem',
          imagePath: 'assets/salar.jpg',
          createdAt: DateTime.now(),
        ),
      );
      await DatabaseHelper.instance.insertHotspot(
        Hotspot(
          sceneId: sceneId,
          xCoord: 0.5,
          yCoord: 0.5,
          type: 'formation',
          label: 'Objeto arrastável',
        ),
      );
      testScene = (await DatabaseHelper.instance.getSceneById(sceneId))!;
      original = (await DatabaseHelper.instance.getHotspotsForScene(sceneId))
          .single;
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneViewer(scene: testScene),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();

    await tester.drag(
      find.byKey(Key('hotspot_${original.id}')),
      const Offset(60, 40),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    late Hotspot saved;
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getHotspotsForScene(testScene.id!))
          .single;
      await DatabaseHelper.instance.deleteScene(testScene.id!);
    });

    expect(saved.xCoord, greaterThan(original.xCoord));
    expect(saved.yCoord, greaterThan(original.yCoord));
  });

  testWidgets('backup export/import ficam no menu overflow', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SceneListScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('import_backup_button')), findsNothing);

    await tester.tap(find.byKey(const Key('overflow_menu_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('import_backup_button')), findsOneWidget);
    expect(find.byKey(const Key('export_backup_button')), findsOneWidget);
    expect(find.text('Importar backup'), findsOneWidget);
    expect(find.text('Exportar backup'), findsOneWidget);
  });

  testWidgets('guias de perspectiva aparecem ao entrar no Modo Construtor', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: salarScene)));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byKey(const Key('perspective_guides_button')), findsNothing);

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('perspective_guides_button')), findsOneWidget);
    expect(find.byKey(const Key('vp_0')), findsNothing);

    await tester.tap(find.byKey(const Key('perspective_guides_button')));
    await tester.pump();

    expect(find.byKey(const Key('vp_0')), findsOneWidget);
  });

  testWidgets('viewer restaura guias salvas e persiste o arraste', (
    tester,
  ) async {
    late Scene guideScene;
    await tester.runAsync(() async {
      final id = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Cena com guias',
          imagePath: 'assets/salar.jpg',
          createdAt: DateTime.now(),
          vpMode: 2,
          vp1X: 0.2,
          vp1Y: 0.4,
          vp2X: 0.8,
          vp2Y: 0.4,
          horizonY: 0.4,
        ),
      );
      guideScene = (await DatabaseHelper.instance.getSceneById(id))!;
    });

    await tester.pumpWidget(MaterialApp(home: SceneViewer(scene: guideScene)));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('builder_mode_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('vp_0')), findsOneWidget);
    expect(find.byKey(const Key('vp_1')), findsOneWidget);
    expect(find.byKey(const Key('vp_2')), findsNothing);

    await tester.drag(find.byKey(const Key('vp_0')), const Offset(40, 20));
    await tester.pump();
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();

    late Scene saved;
    await tester.runAsync(() async {
      saved = (await DatabaseHelper.instance.getSceneById(guideScene.id!))!;
      await DatabaseHelper.instance.deleteScene(guideScene.id!);
    });

    expect(saved.vpMode, 2);
    expect(saved.vp1X, isNotNull);
    expect(saved.vp1X!, greaterThan(0.2));
    expect(saved.vp2Y, closeTo(saved.vp1Y!, 1e-9));
  });

  testWidgets('hub mostra ambiente com medidas e abre o RoomScreen', (
    tester,
  ) async {
    final now = DateTime.now();
    late int environmentId;
    await tester.runAsync(() async {
      environmentId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Estúdio',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4.0,
          depth: 5.0,
          height: 2.8,
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final tile = find.byKey(Key('scene_tile_$environmentId'));
    expect(tile, findsOneWidget);
    expect(find.text('4 × 5 × 2,8 m'), findsOneWidget);

    await tester.tap(tile);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.byType(RoomScreen), findsOneWidget);

    await tester.runAsync(() async {
      await DatabaseHelper.instance.deleteScene(environmentId);
    });
  });

  testWidgets('hub lista ambiente e oculta cena de foto', (tester) async {
    await tester.runAsync(() async {
      await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Torre do Grimório',
          imagePath: '',
          createdAt: DateTime.now(),
          type: 'environment',
          width: 3.0,
          depth: 3.0,
          height: 2.7,
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.byType(IsekaiPlaceCard), findsOneWidget);
    expect(find.text('Salar de Uyuni'), findsNothing);
    expect(find.text('Torre do Grimório'), findsOneWidget);
  });

  testWidgets('ambiente mostra medidas e cena de foto fica oculta', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Estúdio',
          imagePath: '',
          createdAt: DateTime.now(),
          type: 'environment',
          width: 4.0,
          depth: 5.0,
          height: 2.8,
        ),
      );
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('4 × 5 × 2,8 m'), findsOneWidget);
    expect(find.text('Cena com foto'), findsNothing);
    expect(find.text('Salar de Uyuni'), findsNothing);
    expect(find.text('assets/salar.jpg'), findsNothing);
  });

  testWidgets('FAB abre a folha Novo lugar com ambiente e estrutura', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const Key('add_scene_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Novo lugar'), findsOneWidget);
    expect(find.byKey(const Key('new_photo_place_option')), findsNothing);
    expect(find.byKey(const Key('add_environment_button')), findsOneWidget);
    expect(find.byKey(const Key('new_structure_button')), findsOneWidget);
    expect(find.text('Ambiente construído'), findsOneWidget);
    expect(find.text('Nova estrutura'), findsOneWidget);
  });

  testWidgets('hub cria estrutura e mostra a contagem de andares', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();

    await tester.tap(find.byKey(const Key('add_scene_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('new_structure_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('create_structure_dialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('new_structure_name_field')),
      'Cidade Alta',
    );
    await tester.tap(find.byKey(const Key('structure_kind_city')));
    await tester.tap(find.byKey(const Key('save_structure_button')));
    await tester.pump();
    await _settleDb(tester, ms: 600);
    await _settleDb(tester, ms: 400);

    late int structureId;
    await tester.runAsync(() async {
      structureId =
          (await DatabaseHelper.instance.getAllStructures()).single.id!;
    });
    expect(find.byKey(Key('structure_tile_$structureId')), findsOneWidget);
    expect(find.text('Cidade • 0 andares'), findsOneWidget);
  });

  testWidgets('estrutura empilha, reordena, renomeia e remove andares', (
    tester,
  ) async {
    late int salaId;
    late int quartoId;
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      salaId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 5,
          depth: 6,
          height: 2.8,
        ),
      );
      quartoId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Quarto',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4,
          depth: 4,
          height: 3,
        ),
      );
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Casa', createdAt: now, updatedAt: now),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);

    expect(find.text('0 andares • soma das alturas 0 m'), findsOneWidget);

    await tester.tap(find.byKey(const Key('structure_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_floor_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('choose_environment_dialog')), findsOneWidget);
    await tester.tap(find.byKey(Key('choose_environment_$salaId')));
    await _settleDb(tester);

    await tester.tap(find.byKey(const Key('structure_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_floor_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('choose_environment_$quartoId')));
    await _settleDb(tester);

    late List<int> blockIds;
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      blockIds = blocks.map((block) => block.id!).toList();
      expect(blocks.map((block) => block.sceneId), [salaId, quartoId]);
      expect(blocks[1].posY, closeTo(2.8, 1e-9));
    });

    // S8.2.1: a lista mostra Andar N • medidas (sem y técnico).
    expect(find.text('2 andares • soma das alturas 5,8 m'), findsOneWidget);
    expect(find.textContaining('Andar 1 • 5 × 6 × 2,8 m'), findsOneWidget);
    expect(find.textContaining('Andar 2 • 4 × 4 × 3 m'), findsOneWidget);
    expect(find.textContaining('y 0 m'), findsNothing);
    expect(
      find.byKey(Key('structure_block_tile_${blockIds[0]}')),
      findsOneWidget,
    );
    expect(
      find.byKey(Key('structure_block_tile_${blockIds[1]}')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(Key('move_block_up_${blockIds[0]}')));
    await _settleDb(tester);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.map((block) => block.id), [blockIds[1], blockIds[0]]);
      expect(blocks[0].posY, closeTo(0, 1e-9));
      expect(blocks[1].posY, closeTo(3, 1e-9));
    });

    await tester.tap(find.byKey(Key('structure_block_tile_${blockIds[0]}')));
    await _settleDb(tester, ms: 500);
    expect(find.byType(RoomScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _settleDb(tester);

    await tester.tap(find.byKey(Key('block_menu_${blockIds[1]}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renomear andar'));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('rename_block_label_field')),
      'Cobertura',
    );
    await tester.tap(find.byKey(const Key('save_block_label_button')));
    await _settleDb(tester);
    expect(find.text('Cobertura'), findsOneWidget);

    await tester.tap(find.byKey(Key('block_menu_${blockIds[1]}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('remove_block_${blockIds[1]}')));
    await _settleDb(tester);

    expect(
      find.byKey(Key('structure_block_tile_${blockIds[1]}')),
      findsNothing,
    );
    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.single.id, blockIds[0]);
    });
  });

  testWidgets('bloco órfão mostra aviso e só permite remover', (tester) async {
    late int sceneId;
    late int structureId;
    late int blockId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Ambiente órfão',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4,
          depth: 4,
          height: 3,
        ),
      );
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Estrutura', createdAt: now, updatedAt: now),
      );
      blockId = await DatabaseHelper.instance.addFloorBlock(
        structureId,
        sceneId,
      );
      await DatabaseHelper.instance.deleteScene(sceneId);
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);

    expect(find.text('[Ambiente não encontrado]'), findsOneWidget);
    await tester.tap(find.byKey(Key('structure_block_tile_$blockId')));
    await tester.pump();
    expect(find.byType(RoomScreen), findsNothing);

    await tester.tap(find.byKey(Key('block_menu_$blockId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('remove_block_$blockId')));
    await _settleDb(tester);

    expect(find.byKey(Key('structure_block_tile_$blockId')), findsNothing);
  });

  testWidgets('excluir ambiente usado em estrutura deixa bloco órfão', (
    tester,
  ) async {
    late int sceneId;
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      sceneId = await DatabaseHelper.instance.insertScene(
        Scene(
          name: 'Sala compartilhada',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4,
          depth: 4,
          height: 3,
        ),
      );
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Prédio', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.addFloorBlock(structureId, sceneId);
    });

    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: [FlutterQuillLocalizations.delegate],
        home: SceneListScreen(),
      ),
    );
    await _settleDb(tester, ms: 500);

    await tester.longPress(find.byKey(Key('scene_tile_$sceneId')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('delete_environment_button')));
    await _settleDb(tester);

    expect(
      find.textContaining('Ele aparece em 1 estrutura(s)'),
      findsOneWidget,
    );
    expect(find.textContaining('órfãos'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('confirm_delete_environment_button')),
    );
    await _settleDb(tester, ms: 500);

    await tester.runAsync(() async {
      expect(await DatabaseHelper.instance.getSceneById(sceneId), isNull);
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.single.sceneId, sceneId);
    });
  });
  _outsideTests();
}

OrbitCamera _painterCamera(WidgetTester tester) {
  final CustomPaint paint = tester.widget(
    find
        .descendant(
          of: find.byKey(const Key('structure_3d_view')),
          matching: find.byType(CustomPaint),
        )
        .first,
  );
  return (paint.painter! as dynamic).camera as OrbitCamera;
}

Future<void> _tapStructurePoint(
  WidgetTester tester,
  Vec3 point, {
  bool settle = true,
}) async {
  final finder = find.byKey(const Key('structure_3d_view'));
  final camera = _painterCamera(tester);
  final size = tester.getSize(finder);
  final local = camera.project(point, size, structureFocalFor(size))!;
  await tester.tapAt(tester.getTopLeft(finder) + local);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<(int, int, int)> _outsideFixture() async {
  final now = DateTime.now();
  final sceneId = await DatabaseHelper.instance.insertScene(
    Scene(
      name: 'Sala externa',
      imagePath: '',
      createdAt: now,
      type: 'environment',
      width: 5,
      depth: 6,
      height: 2.8,
    ),
  );
  final structureId = await DatabaseHelper.instance.insertStructure(
    Structure(name: 'Casa', createdAt: now, updatedAt: now),
  );
  final blockId = await DatabaseHelper.instance.addFloorBlock(
    structureId,
    sceneId,
  );
  return (sceneId, structureId, blockId);
}

void _outsideTests() {
  testWidgets('chip selecionado usa texto escuro sobre dourado', (
    WidgetTester tester,
  ) async {
    final theme = buildIsekaiTheme();
    var kind = 'building';
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Wrap(
              children: [
                for (final entry in const {
                  'building': 'Prédio',
                  'city': 'Cidade',
                }.entries)
                  ChoiceChip(
                    key: Key('structure_kind_${entry.key}'),
                    label: Text(entry.value),
                    selected: kind == entry.key,
                    onSelected: (_) => setState(() => kind = entry.key),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final predio = tester.widget<ChoiceChip>(_choiceChip('Prédio'));
    final cidade = tester.widget<ChoiceChip>(_choiceChip('Cidade'));
    expect(predio.selected, isTrue);
    expect(cidade.selected, isFalse);
    expect(predio.labelStyle?.color, isNull);
    expect(theme.chipTheme.secondaryLabelStyle?.color, IsekaiColors.background);
    expect(theme.chipTheme.selectedColor, IsekaiColors.gold);
    expect(
      cidade.labelStyle?.color ?? theme.chipTheme.labelStyle?.color,
      IsekaiColors.goldSoft,
    );
  });

  testWidgets('aviso some ao navegar para outra rota', (
    WidgetTester tester,
  ) async {
    final navKey = GlobalKey<NavigatorState>();
    final homeKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildIsekaiTheme(),
        navigatorObservers: [isekaiRouteObserver],
        navigatorKey: navKey,
        home: Scaffold(body: SizedBox(key: homeKey)),
      ),
    );
    await tester.pump();

    showIsekaiMessage(homeKey.currentContext!, 'Andar adicionado');
    await tester.pump();
    expect(find.text('[Andar adicionado]'), findsOneWidget);

    navKey.currentState!.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: SizedBox(key: Key('next_page'))),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('next_page')), findsOneWidget);
    expect(find.text('[Andar adicionado]'), findsNothing);
  });

  testWidgets('hub atualiza contagem ao voltar da estrutura', (
    WidgetTester tester,
  ) async {
    late int salaId;
    late int structureId;
    await tester.runAsync(() async {
      final db = DatabaseHelper.instance;
      await db.initDb();
      await _clearStructuresAndEnvironments();
      final now = DateTime.now();
      salaId = await db.insertScene(
        Scene(
          name: 'Sala',
          imagePath: '',
          createdAt: now,
          type: 'environment',
          width: 4,
          depth: 4,
          height: 2.8,
        ),
      );
      structureId = await db.insertStructure(
        Structure(name: 'Torre', createdAt: now, updatedAt: now),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildIsekaiTheme(),
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        navigatorObservers: [isekaiRouteObserver],
        home: const SceneListScreen(),
      ),
    );
    await _settleDb(tester, ms: 500);
    expect(find.textContaining('0 andares'), findsOneWidget);

    await tester.tap(find.byKey(Key('structure_tile_$structureId')));
    await _settleDb(tester, ms: 500);
    await tester.tap(find.byKey(const Key('structure_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_floor_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('choose_environment_$salaId')));
    await _settleDb(tester);
    expect(find.text('1 andar • soma das alturas 2,8 m'), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _settleDb(tester);

    expect(find.byKey(Key('structure_tile_$structureId')), findsOneWidget);
    expect(find.textContaining('Prédio • 1 andar'), findsOneWidget);
    expect(find.textContaining('1 andares'), findsNothing);
  });

  testWidgets('estrutura com blocos abre em Fora e alterna as visões', (
    WidgetTester tester,
  ) async {
    late int structureId;
    late int blockId;
    await tester.runAsync(() async {
      final fixture = await _outsideFixture();
      structureId = fixture.$2;
      blockId = fixture.$3;
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);

    expect(find.byKey(const Key('structure_3d_view')), findsOneWidget);
    await _toggleStructureView(tester);
    expect(find.byKey(Key('structure_block_tile_$blockId')), findsOneWidget);
    await _toggleStructureView(tester);
    expect(find.byKey(const Key('structure_3d_view')), findsOneWidget);
  });

  testWidgets('arrastar gira a câmera e reenquadrar ajusta a distância', (
    WidgetTester tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _outsideFixture()).$2;
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);

    final before = _painterCamera(tester);
    final viewFinder = find.byKey(const Key('structure_3d_view'));
    await tester.drag(viewFinder, const Offset(80, -40));
    await tester.pump();
    final center = tester.getCenter(viewFinder);
    final first = await tester.startGesture(
      center - const Offset(30, 0),
      pointer: 1,
    );
    final second = await tester.startGesture(
      center + const Offset(30, 0),
      pointer: 2,
    );
    await tester.pump();
    await first.moveBy(const Offset(-40, 0));
    await second.moveBy(const Offset(40, 0));
    await tester.pump();
    await first.up();
    await second.up();
    await tester.pump();
    final dragged = _painterCamera(tester);
    expect(dragged.yaw, greaterThan(before.yaw));
    expect(dragged.pitch, greaterThan(before.pitch));
    expect(dragged.distance, isNot(closeTo(before.distance, 1e-6)));

    await tester.tap(find.byKey(const Key('structure_reset_camera')));
    await tester.pumpAndSettle();
    final reset = _painterCamera(tester);
    expect(reset.distance, isNot(closeTo(dragged.distance, 1e-6)));
    expect(reset.distance, closeTo(before.distance, 1e-6));
    expect(reset.distance, greaterThanOrEqualTo(reset.minDistance));
    expect(reset.distance, lessThanOrEqualTo(reset.maxDistance));
  });

  testWidgets('tocar num bloco abre a folha e Entrar abre o ambiente', (
    WidgetTester tester,
  ) async {
    late int sceneId;
    late int structureId;
    await tester.runAsync(() async {
      final fixture = await _outsideFixture();
      sceneId = fixture.$1;
      structureId = fixture.$2;
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);

    final before = _painterCamera(tester);
    await _tapStructurePoint(tester, const Vec3(0, 1.5, 0));
    expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
    expect(find.byKey(const Key('structure_enter_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('structure_enter_button')));
    await _settleDb(tester, ms: 500);
    expect(find.byType(RoomScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _settleDb(tester);
    expect(find.byKey(const Key('structure_3d_view')), findsOneWidget);
    final after = _painterCamera(tester);
    expect(after.yaw, closeTo(before.yaw, 1e-6));
    expect(after.pitch, closeTo(before.pitch, 1e-6));
    expect(sceneId, isNotNull);
  });

  testWidgets('bloco órfão na vista Fora só permite remover', (
    WidgetTester tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final fixture = await _outsideFixture();
      structureId = fixture.$2;
      await DatabaseHelper.instance.deleteScene(fixture.$1);
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);
    await _toggleStructureView(tester);

    await _tapStructurePoint(tester, const Vec3(0, 1.5, 0));
    expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
    expect(find.byKey(const Key('structure_enter_button')), findsNothing);

    await tester.tap(find.byKey(const Key('structure_remove_block_button')));
    await _settleDb(tester, ms: 500);
    expect(find.byKey(const Key('structure_block_sheet')), findsNothing);
    await tester.runAsync(() async {
      expect(
        await DatabaseHelper.instance.getBlocksForStructure(structureId),
        isEmpty,
      );
    });
  });
  testWidgets('estrutura vazia mostra dica na vista Fora', (
    WidgetTester tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Vazia', createdAt: now, updatedAt: now),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);
    await _toggleStructureView(tester);
    expect(find.byKey(const Key('structure_empty_hint')), findsOneWidget);
    expect(find.text('[ Sem andares para mostrar ]'), findsOneWidget);
  });

  test('focal da vista externa usa abertura de 42 graus', () {
    final focal = structureFocalFor(const Size(800, 600));
    final expected = 800 / (2 * math.tan(42 * math.pi / 180));
    expect(focal, closeTo(expected, 1e-6));
  });

  testWidgets('forma decorativa é desenhada e selecionável na vista Fora', (
    WidgetTester tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Planetas', createdAt: now, updatedAt: now),
      );
      await DatabaseHelper.instance.addShapeBlock(
        structureId,
        'sphere',
        label: 'Planeta',
        sizeW: 4,
        sizeD: 4,
        sizeH: 4,
      );
      await DatabaseHelper.instance.addShapeBlock(
        structureId,
        'sphere',
        label: 'Lua',
        sizeW: 2,
        sizeD: 2,
        sizeH: 2,
      );
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      await DatabaseHelper.instance.updateStructureBlock(
        blocks.last.copyWith(posX: 8),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);
    await _toggleStructureView(tester);

    final finder = find.byKey(const Key('structure_3d_view'));
    expect(finder, findsOneWidget);
    final camera = _painterCamera(tester);
    final size = tester.getSize(finder);
    final point = camera.project(Vec3(0, 2, 0), size, structureFocalFor(size));
    expect(point, isNotNull);
    await tester.tapAt(tester.getTopLeft(finder) + point!);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('structure_block_sheet')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('structure_block_sheet')),
        matching: find.text('Planeta'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('structure_enter_button')), findsNothing);
    expect(find.text('[Formas são só exteriores]'), findsOneWidget);
    expect(find.byKey(const Key('structure_selected_label')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('structure_selected_label')),
        matching: find.text('Planeta'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('structure_selected_label')),
        matching: find.text('Lua'),
      ),
      findsNothing,
    );
  });

  testWidgets('adiciona forma decorativa a partir da vista Fora', (
    WidgetTester tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Galeria', createdAt: now, updatedAt: now),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);
    await tester.tap(find.byKey(const Key('structure_add_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add_shape_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('shape_option_cylinder')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('shape_save_button')));
    await _settleDb(tester);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.length, 1);
      expect(blocks.single.shape, 'cylinder');
      expect(blocks.single.sceneId, isNull);
    });
  });

  testWidgets('abre o editor da forma com posição, campos e steppers e salva', (
    WidgetTester tester,
  ) async {
    late int structureId;
    late int blockId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Obras', createdAt: now, updatedAt: now),
      );
      blockId = await DatabaseHelper.instance.addShapeBlock(
        structureId,
        'cylinder',
        label: 'Pilar',
        sizeW: 1,
        sizeD: 1,
        sizeH: 3,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);
    await tester.tap(find.byKey(Key('block_menu_$blockId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('structure_edit_block_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    expect(find.text('Identidade'), findsOneWidget);
    expect(find.text('Tamanho (m) e giro'), findsOneWidget);
    expect(find.text('Largura'), findsOneWidget);
    expect(find.text('Prof.'), findsOneWidget);
    expect(find.text('Altura'), findsOneWidget);
    expect(find.text('Profundidade'), findsNothing);
    expect(find.text('Aparência'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('shape_save_button'))).height,
      greaterThanOrEqualTo(44),
    );
    expect(
      find.byKey(const Key('structure_block_pos_x_field')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('shape_size_w_field')), findsOneWidget);
    expect(find.byKey(const Key('shape_size_d_field')), findsOneWidget);
    expect(find.byKey(const Key('shape_size_h_field')), findsOneWidget);
    expect(find.byKey(const Key('shape_rot_y_field')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('shape_size_w_plus')));
    await _tapVisible(tester, find.byKey(const Key('shape_rot_y_minus')));
    await _tapVisible(
      tester,
      find.byKey(const Key('structure_block_pos_x_plus')),
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('shape_size_w_field')))
          .controller!
          .text,
      '1,5',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('shape_rot_y_field')))
          .controller!
          .text,
      '-15',
    );
    await _tapVisible(tester, find.byKey(const Key('shape_save_button')));
    await _settleDb(tester);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.single.sizeW, 1.5);
      expect(blocks.single.rotY, -15);
      expect(blocks.single.posX, 0.5);
    });
    expect(
      find.textContaining('Forma • Cilindro • 1,5 × 1 × 3 m'),
      findsOneWidget,
    );
  });

  testWidgets('adiciona forma com imagem e cor em tela de 360 dp', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const name =
        'Estrutura com nome bem longo para caber em trezentos e sessenta';
    const imagePath = 'assets/salar.jpg';
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: name, createdAt: now, updatedAt: now),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(
          structureId: structureId,
          pickShapeImage: () async => imagePath,
        ),
      ),
    );
    await _settleDb(tester, ms: 500);
    expect(find.text(name), findsOneWidget);

    await _tapVisible(tester, find.byKey(const Key('structure_add_button')));
    expect(find.byKey(const Key('structure_add_sheet')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('add_shape_button')));
    expect(find.byKey(const Key('shape_choice_sheet')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('shape_option_cylinder')));
    expect(find.byKey(const Key('structure_block_edit_sheet')), findsOneWidget);
    await _tapVisible(tester, find.byKey(const Key('shape_image_button')));
    await _tapVisible(tester, find.byKey(const Key('shape_color_0')));
    await _tapVisible(tester, find.byKey(const Key('shape_save_button')));
    await _settleDb(tester);

    await tester.runAsync(() async {
      final blocks = await DatabaseHelper.instance.getBlocksForStructure(
        structureId,
      );
      expect(blocks.single.imagePath, imagePath);
      expect(blocks.single.color, 0xFFD8B65A);
    });
  });

  testWidgets('imagem em carregamento mantém a vista desenhada', (
    WidgetTester tester,
  ) async {
    final imagePath = File('assets/salar.jpg').absolute.path;
    final block = StructureBlock(
      structureId: 1,
      shape: 'sphere',
      imagePath: imagePath,
      sizeW: 2,
      sizeD: 2,
      sizeH: 2,
    );
    final bounds = OrbitBounds(const Vec3(-1, 0, -1), const Vec3(1, 2, 1));
    var camera = OrbitCamera(
      yaw: 30,
      pitch: 20,
      distance: 1,
      target: bounds.center,
      bounds: bounds,
    ).fitTo(bounds);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Structure3DView(
              blocks: [block],
              scenes: const {},
              parts: const {},
              camera: camera,
              selectedBlockId: null,
              onCameraChanged: (value) => setState(() => camera = value),
              onSelectBlock: (_) {},
              onViewportChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('structure_3d_view')), findsOneWidget);
    expect(find.byKey(const Key('structure_images_loading')), findsOneWidget);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    expect(find.byKey(const Key('structure_images_loading')), findsNothing);
  });

  testWidgets('alternador organiza controles sem perder chaves antigas', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _outsideFixture()).$2;
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);

    expect(find.byKey(const Key('structure_mode_switch')), findsOneWidget);
    expect(find.byKey(const Key('structure_build_toggle')), findsOneWidget);
    expect(find.byKey(const Key('structure_add_button')), findsOneWidget);
    expect(find.byKey(const Key('build_mode_drawer')), findsNothing);

    await tester.tap(find.byKey(const Key('structure_build_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('build_mode_drawer')), findsOneWidget);
    expect(find.byKey(const Key('build_mode_hint')), findsOneWidget);
    expect(find.byKey(const Key('drawer_add_button')), findsOneWidget);
    expect(find.byKey(const Key('drawer_prefab_button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('structure_explore_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('build_mode_drawer')), findsNothing);
  });

  testWidgets('gaveta de construção cabe em 360x640 com bloco selecionado', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late int structureId;
    await tester.runAsync(() async {
      structureId = (await _outsideFixture()).$2;
    });
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [FlutterQuillLocalizations.delegate],
        home: StructureScreen(structureId: structureId),
      ),
    );
    await _settleDb(tester, ms: 500);
    await tester.tap(find.byKey(const Key('structure_build_toggle')));
    await tester.pumpAndSettle();
    await _tapStructurePoint(tester, const Vec3(0, 1.5, 0));

    expect(find.byKey(const Key('build_mode_drawer')), findsOneWidget);
    expect(
      find.byKey(const Key('drawer_edit_selected_button')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('move_pad')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('structure_3d_view'))).height,
      greaterThan(0),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('mapa mostra estruturas como nós somente leitura', (
    tester,
  ) async {
    late int structureId;
    await tester.runAsync(() async {
      final now = DateTime.now();
      structureId = await DatabaseHelper.instance.insertStructure(
        Structure(name: 'Casa do mapa', createdAt: now, updatedAt: now),
      );
    });
    await tester.pumpWidget(const MaterialApp(home: UniverseMapScreen()));
    await _settleDb(tester, ms: 500);

    final node = find.byKey(Key('map_structure_node_$structureId'));
    expect(node, findsOneWidget);
    expect(find.text('Casa do mapa'), findsOneWidget);
    expect(
      find.descendant(of: node, matching: find.byType(IgnorePointer)),
      findsOneWidget,
    );
    expect(find.text('Mapa-múndi'), findsOneWidget);
  });

  test('texto escuro sobre ciano e dourado tem contraste minimo 4.5', () {
    expect(
      _contrastRatio(IsekaiColors.background, IsekaiColors.cyan),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(IsekaiColors.background, IsekaiColors.gold),
      greaterThanOrEqualTo(4.5),
    );
  });
}
