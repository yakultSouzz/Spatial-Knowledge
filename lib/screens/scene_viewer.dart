import 'package:material_ui/material_ui.dart';
import 'package:ske/database/database_helper.dart';
import 'package:ske/models/hotspot.dart';
import 'package:ske/models/scene.dart';
import 'package:ske/screens/memory_viewer.dart';

class SceneViewer extends StatefulWidget {
  const SceneViewer({super.key});

  @override
  State<SceneViewer> createState() => _SceneViewerState();
}

class _SceneViewerState extends State<SceneViewer> {
  late final Future<_SceneData> _sceneDataFuture;

  @override
  void initState() {
    super.initState();
    _sceneDataFuture = _loadSceneData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FutureBuilder<_SceneData>(
        future: _sceneDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Erro ao carregar a cena: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: Text('Nenhuma cena encontrada.'));
          }

          final sceneData = snapshot.data!;
          return LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Positioned.fill(
                    child: Image.network(
                      sceneData.scene.imagePath,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.expand(),
                    ),
                  ),
                  ...sceneData.hotspots.map(
                    (hotspot) => _buildHotspot(context, hotspot, constraints),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<_SceneData> _loadSceneData() async {
    final helper = DatabaseHelper.instance;
    final scene = await helper.getFirstScene();
    if (scene == null || scene.id == null) {
      throw StateError('Nenhuma cena encontrada no banco de dados.');
    }
    final hotspots = await helper.getHotspotsForScene(scene.id!);
    return _SceneData(scene, hotspots);
  }

  Widget _buildHotspot(
    BuildContext context,
    Hotspot hotspot,
    BoxConstraints constraints,
  ) {
    return Positioned(
      left: hotspot.xCoord * constraints.maxWidth,
      top: hotspot.yCoord * constraints.maxHeight,
      child: GestureDetector(
        key: Key('hotspot_${hotspot.id}'),
        onTap: hotspot.id == null
            ? null
            : () => _openMemory(context, hotspot.id!),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.amber.withValues(alpha: 0.5),
            border: Border.all(color: Colors.amber, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.amber.withValues(alpha: 0.6),
                blurRadius: 12,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openMemory(BuildContext context, int hotspotId) async {
    final memory =
        await DatabaseHelper.instance.getMemoryByHotspotId(hotspotId);
    if (!context.mounted) {
      return;
    }
    if (memory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nenhuma memória associada')),
      );
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => MemoryViewerScreen(memory: memory),
      ),
    );
  }
}

class _SceneData {
  const _SceneData(this.scene, this.hotspots);

  final Scene scene;
  final List<Hotspot> hotspots;
}
