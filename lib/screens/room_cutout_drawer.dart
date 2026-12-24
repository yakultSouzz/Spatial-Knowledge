import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:ske/models/cutout.dart';
import 'package:ske/theme/isekai_theme.dart';

class RoomCutoutDrawer extends StatelessWidget {
  const RoomCutoutDrawer({
    super.key,
    required this.collapsed,
    required this.activeTab,
    required this.cutouts,
    required this.onToggle,
    required this.onTabChanged,
    required this.onImport,
    required this.onPlace,
    required this.onDeleteCutout,
  });

  static const Map<String, String> tabs = {
    'surface': 'Superf.',
    'architecture': 'Arquit.',
    'prop': 'Obj.',
    'import': 'Importar',
  };

  final bool collapsed;
  final String activeTab;
  final List<Cutout> cutouts;
  final VoidCallback onToggle;
  final ValueChanged<String> onTabChanged;
  final Future<void> Function() onImport;
  final ValueChanged<Cutout> onPlace;
  final ValueChanged<Cutout> onDeleteCutout;

  @override
  Widget build(BuildContext context) {
    final visible = cutouts.where((c) => c.category == activeTab).toList();
    return Container(
      key: const Key('room_cutout_drawer'),
      height: collapsed ? 46 : 220,
      decoration: BoxDecoration(
        color: IsekaiColors.surfaceHigh,
        border: Border(
          top: BorderSide(color: IsekaiColors.cyan.withValues(alpha: 0.55)),
        ),
      ),
      child: Column(
        children: [
          _RoomDrawerHandle(
            collapsed: collapsed,
            count: cutouts.length,
            onToggle: onToggle,
          ),
          if (!collapsed) ...[
            if (cutouts.isNotEmpty)
              SizedBox(
                height: 18,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'Toque num recorte para colocar na sala',
                    key: const Key('room_cutout_place_hint'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: IsekaiColors.textMuted,
                    ),
                  ),
                ),
              ),
            SizedBox(
              height: 40,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    for (final entry in tabs.entries)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: InkWell(
                            key: Key('room_cutout_tab_${entry.key}'),
                            onTap: () => onTabChanged(entry.key),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: activeTab == entry.key
                                    ? IsekaiColors.cyan.withValues(alpha: 0.22)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: activeTab == entry.key
                                      ? IsekaiColors.cyan
                                      : IsekaiColors.textMuted.withValues(
                                          alpha: 0.35,
                                        ),
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                entry.value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: activeTab == entry.key
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: activeTab == entry.key
                                      ? IsekaiColors.cyan
                                      : IsekaiColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: activeTab == 'import'
                  ? _importPanel(context)
                  : _cutoutList(context, visible),
            ),
          ],
        ],
      ),
    );
  }

  Widget _importPanel(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Escolha um PNG ou imagem da galeria. O recorte é copiado para o app.',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('cutout_import_button'),
            onPressed: onImport,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: const Text('Importar recorte'),
          ),
        ],
      ),
    );
  }

  Widget _cutoutList(BuildContext context, List<Cutout> visible) {
    if (visible.isEmpty) {
      if (cutouts.isNotEmpty) {
        return const Center(
          child: Text(
            'Nenhum recorte nesta aba',
            key: Key('room_cutout_empty_tab'),
            style: TextStyle(color: IsekaiColors.textMuted),
          ),
        );
      }
      return const Center(
        child: Text('[Importe um recorte para começar]'),
      );
    }
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      itemCount: visible.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, index) {
        final cutout = visible[index];
        return InkWell(
          key: Key('cutout_item_${cutout.id}'),
          onTap: () => onPlace(cutout),
          onLongPress: () => onDeleteCutout(cutout),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 86,
            decoration: BoxDecoration(
              color: IsekaiColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: IsekaiColors.cyan.withValues(alpha: 0.45),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Expanded(
                  child: Image.file(
                    File(cutout.imagePath),
                    width: double.infinity,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    cutout.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}


class _RoomDrawerHandle extends StatefulWidget {
  const _RoomDrawerHandle({
    required this.collapsed,
    required this.count,
    required this.onToggle,
  });

  final bool collapsed;
  final int count;
  final VoidCallback onToggle;

  @override
  State<_RoomDrawerHandle> createState() => _RoomDrawerHandleState();
}

class _RoomDrawerHandleState extends State<_RoomDrawerHandle> {
  double _dragDelta = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('room_cutout_drawer_handle'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onToggle,
      onVerticalDragStart: (_) => _dragDelta = 0,
      onVerticalDragUpdate: (details) => _dragDelta += details.delta.dy,
      onVerticalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if ((_dragDelta > 24 || velocity > 250) && !widget.collapsed) {
          widget.onToggle();
        } else if ((_dragDelta < -24 || velocity < -250) &&
            widget.collapsed) {
          widget.onToggle();
        }
        _dragDelta = 0;
      },
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            const SizedBox(width: 12),
            Icon(
              widget.collapsed
                  ? Icons.keyboard_arrow_up
                  : Icons.keyboard_arrow_down,
              color: IsekaiColors.cyan,
            ),
            const SizedBox(width: 8),
            const Text('Recortes'),
            const Spacer(),
            Text(
              '${widget.count}',
              style: const TextStyle(color: IsekaiColors.textMuted),
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }
}
