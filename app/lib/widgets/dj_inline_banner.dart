// Banner inline: conserva el contenido (nunca sustituye la pantalla) y tiene
// un único liveRegion. warning/error usan `accent.alert`; 0 navegación aquí.
import 'package:flutter/material.dart';

import '../design/design.dart';

class InlineBanner extends StatelessWidget {
  const InlineBanner({
    super.key,
    required this.kind,
    required this.message,
    this.actions = const <BannerAction>[],
    this.dismissible = false,
    this.onDismiss,
    this.child,
  });

  final BannerKind kind;
  final String message;
  final List<BannerAction> actions;
  final bool dismissible;
  final VoidCallback? onDismiss;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final t = context.juicy;
    final color = switch (kind) {
      BannerKind.info => t.colors.onSurfaceVariant,
      BannerKind.success => t.colors.primary,
      BannerKind.warning || BannerKind.error => t.colors.accentAlert,
    };
    final icon = switch (kind) {
      BannerKind.info => Icons.info_outline,
      BannerKind.success => Icons.check_circle_outline,
      BannerKind.warning => Icons.warning_amber_outlined,
      BannerKind.error => Icons.error_outline,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          container: true,
          label: '${kind.name}: $message',
          child: Container(
            padding: EdgeInsets.all(t.metrics.s1),
            decoration: BoxDecoration(
              color: t.colors.surfaceContainerLow,
              borderRadius: t.metrics.cardRadius,
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: t.metrics.progressH,
                  height: t.metrics.touchMin,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: t.metrics.chipRadius,
                  ),
                ),
                SizedBox(width: t.metrics.s1),
                Icon(icon, size: t.metrics.icon, color: color),
                SizedBox(width: t.metrics.s1),
                Expanded(
                  child: Text(
                    message,
                    style: t.type.body.copyWith(color: t.colors.onSurface),
                  ),
                ),
                for (final action in actions)
                  TextButton(
                    onPressed: action.onPressed,
                    child: Text(action.label),
                  ),
                if (dismissible)
                  IconButton(
                    key: const ValueKey('banner-dismiss'),
                    tooltip: 'Cerrar aviso',
                    icon: Icon(Icons.close, size: t.metrics.icon),
                    onPressed: onDismiss,
                  ),
              ],
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}
