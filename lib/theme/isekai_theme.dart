import 'package:material_ui/material_ui.dart';

final RouteObserver<PageRoute<dynamic>> isekaiRouteObserver =
    RouteObserver<PageRoute<dynamic>>();

/// Paleta isekai: azul-noite profundo, dourado como destaque e texto claro suave.
abstract final class IsekaiColors {
  static const background = Color(0xFF0A1020);
  static const surface = Color(0xFF121A2E);
  static const surfaceHigh = Color(0xFF1A2440);
  static const gold = Color(0xFFD8B65A);
  static const goldSoft = Color(0xFFE8D49A);
  static const cyan = Color(0xFF38D9F5);
  static const cyanDim = Color(0x4038D9F5);
  static const text = Color(0xFFEDE7D8);
  static const textMuted = Color(0xFFA9B0C3);
  static const danger = Color(0xFF9E3B4B);
}

/// Paleta do molde (ambiente construído): faces distinguíveis entre si,
/// chão quente escuro, teto frio claro e dourado nos destaques.
abstract final class IsekaiMoldColors {
  static const wallFront = Color(0xFF4A6B7C);
  static const wallRight = Color(0xFF5A5378);
  static const wallBack = Color(0xFF354C5C);
  static const wallLeft = Color(0xFF6A5E6E);
  static const floor = Color(0xFF4A382B);
  static const ceiling = Color(0xFF8E9AAE);

  static const columnLight = Color(0xFF8C97A8);
  static const columnDark = Color(0xFF6E7A8C);
  static const columnEdge = Color(0xCCD8B65A);

  static const planBackground = Color(0xFF16203A);
  static const planGrid = Color(0x3DD8B65A);
  static const planBorder = Color(0xFFD8B65A);
  static const planColumn = Color(0xFF6E7A8C);
  static const planSelected = Color(0xFFD8B65A);
  static const planObserver = Color(0xFFE8D49A);

  static const gridMinorStrength = 0.14;
  static const gridMajorStrength = 0.24;
  static const gridEdgeStrength = 0.40;
}

/// Fonte serifada do sistema, usada em títulos e nomes de cartões.
const String isekaiSerif = 'serif';

ThemeData buildIsekaiTheme() {
  const scheme = ColorScheme.dark(
    primary: IsekaiColors.gold,
    onPrimary: IsekaiColors.background,
    secondary: IsekaiColors.goldSoft,
    onSecondary: IsekaiColors.background,
    surface: IsekaiColors.surface,
    onSurface: IsekaiColors.text,
    error: IsekaiColors.danger,
    onError: IsekaiColors.text,
  );

  final goldBorder = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(10),
    side: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.6)),
  );

  return ThemeData.dark(useMaterial3: true).copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: IsekaiColors.background,
    canvasColor: IsekaiColors.background,
    iconTheme: const IconThemeData(color: IsekaiColors.goldSoft),
    dividerColor: IsekaiColors.gold.withValues(alpha: 0.25),
    appBarTheme: const AppBarThemeData(
      backgroundColor: IsekaiColors.background,
      foregroundColor: IsekaiColors.gold,
      elevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: IsekaiColors.gold),
      actionsIconTheme: IconThemeData(color: IsekaiColors.gold),
      titleTextStyle: TextStyle(
        fontFamily: isekaiSerif,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.5,
        color: IsekaiColors.text,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: IsekaiColors.surfaceHigh,
      titleTextStyle: const TextStyle(
        fontFamily: isekaiSerif,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: IsekaiColors.goldSoft,
      ),
      contentTextStyle: const TextStyle(
        color: IsekaiColors.text,
        fontSize: 14.5,
        height: 1.35,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.5)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: IsekaiColors.surfaceHigh,
      contentTextStyle: const TextStyle(
        color: IsekaiColors.text,
        fontSize: 14,
        letterSpacing: 0.3,
      ),
      behavior: SnackBarBehavior.floating,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.65)),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: IsekaiColors.gold,
      foregroundColor: IsekaiColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: IsekaiColors.goldSoft),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: IsekaiColors.goldSoft),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: IsekaiColors.gold,
        foregroundColor: IsekaiColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      labelStyle: const TextStyle(color: IsekaiColors.textMuted),
      floatingLabelStyle: const TextStyle(color: IsekaiColors.goldSoft),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: IsekaiColors.gold.withValues(alpha: 0.3),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: IsekaiColors.gold),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: IsekaiColors.surfaceHigh,
      textStyle: const TextStyle(color: IsekaiColors.text, fontSize: 14),
      shape: goldBorder,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: IsekaiColors.gold,
      thumbColor: IsekaiColors.goldSoft,
      inactiveTrackColor: IsekaiColors.gold.withValues(alpha: 0.2),
      overlayColor: IsekaiColors.gold.withValues(alpha: 0.15),
      valueIndicatorColor: IsekaiColors.surfaceHigh,
      valueIndicatorTextStyle: const TextStyle(color: IsekaiColors.goldSoft),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: IsekaiColors.surface,
      selectedColor: IsekaiColors.gold,
      disabledColor: IsekaiColors.surface,
      side: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.4)),
      labelStyle: const TextStyle(color: IsekaiColors.goldSoft),
      secondaryLabelStyle: const TextStyle(
        color: IsekaiColors.background,
        fontWeight: FontWeight.w600,
      ),
      checkmarkColor: IsekaiColors.background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
  );
}

/// Aviso do sistema no formato `[ mensagem ]`, com borda dourada.
void showIsekaiMessage(BuildContext context, String message) {
  final route = ModalRoute.of(context);
  final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  final controller = messenger.showSnackBar(
    SnackBar(
      content: Text('[$message]'),
      backgroundColor: IsekaiColors.surfaceHigh,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: IsekaiColors.gold.withValues(alpha: 0.65)),
      ),
    ),
  );
  if (route is! PageRoute<dynamic>) return;
  var closed = false;
  late final _SnackRouteDismiss dismiss;
  dismiss = _SnackRouteDismiss(route, () {
    if (!closed) {
      messenger.hideCurrentSnackBar(reason: SnackBarClosedReason.dismiss);
    }
  });
  controller.closed.whenComplete(() {
    closed = true;
    dismiss.dispose();
  });
}

class _SnackRouteDismiss with RouteAware {
  _SnackRouteDismiss(this.route, this.onLeave) {
    isekaiRouteObserver.subscribe(this, route);
  }

  final PageRoute<dynamic> route;
  final VoidCallback onLeave;

  void dispose() {
    isekaiRouteObserver.unsubscribe(this);
  }

  @override
  void didPushNext() {
    onLeave();
  }

  @override
  void didPop() {
    onLeave();
  }
}

/// Cartão de lugar estilo janela de status: borda dourada fina, nome em serifa,
/// linha de detalhe e chevron.
class IsekaiPlaceCard extends StatelessWidget {
  const IsekaiPlaceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
    required this.onLongPress,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: IsekaiColors.surface,
            borderRadius: radius,
            border: Border.all(
              color: IsekaiColors.gold.withValues(alpha: 0.45),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              IsekaiIconFrame(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: isekaiSerif,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                        color: IsekaiColors.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        letterSpacing: 0.2,
                        color: IsekaiColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                size: 22,
                color: IsekaiColors.gold.withValues(alpha: 0.85),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ícone dentro de uma moldura dourada, usado nos cartões e opções.
class IsekaiIconFrame extends StatelessWidget {
  const IsekaiIconFrame({
    super.key,
    required this.icon,
    this.size = 40,
    this.iconSize = 22,
  });

  final IconData icon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        border: Border.all(
          color: IsekaiColors.gold.withValues(alpha: 0.7),
        ),
        borderRadius: BorderRadius.circular(8),
        color: IsekaiColors.background.withValues(alpha: 0.35),
      ),
      child: Icon(icon, color: IsekaiColors.gold, size: iconSize),
    );
  }
}

/// Opção da folha "Novo lugar".
class IsekaiOptionTile extends StatelessWidget {
  const IsekaiOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(10);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: IsekaiColors.surface,
            borderRadius: radius,
            border: Border.all(
              color: IsekaiColors.gold.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              IsekaiIconFrame(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: isekaiSerif,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: IsekaiColors.goldSoft,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.25,
                        color: IsekaiColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                color: IsekaiColors.gold,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
