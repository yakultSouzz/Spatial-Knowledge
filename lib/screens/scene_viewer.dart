import 'package:material_ui/material_ui.dart';

class SceneViewer extends StatelessWidget {
  const SceneViewer({super.key});

  static const String _sceneImageUrl =
      'https://images.unsplash.com/photo-1580619305218-8423a7ef79b4?q=80&w=1200&auto=format&fit=crop';

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.network(
              _sceneImageUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => const SizedBox.expand(),
            ),
          ),
          _buildHotspot(
            context: context,
            index: 1,
            x: size.width * 0.30,
            y: size.height * 0.40,
          ),
          _buildHotspot(
            context: context,
            index: 2,
            x: size.width * 0.70,
            y: size.height * 0.60,
          ),
          _buildHotspot(
            context: context,
            index: 3,
            x: size.width * 0.50,
            y: size.height * 0.80,
          ),
        ],
      ),
    );
  }

  Widget _buildHotspot({
    required BuildContext context,
    required int index,
    required double x,
    required double y,
  }) {
    return Positioned(
      left: x,
      top: y,
      child: GestureDetector(
        key: Key('hotspot_$index'),
        onTap: () => _showMemory(context, index),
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

  void _showMemory(BuildContext context, int index) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.black,
      builder: (context) {
        return SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Memória $index',
              style: const TextStyle(color: Colors.white, fontSize: 20),
            ),
          ),
        );
      },
    );
  }
}
