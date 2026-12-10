// Notificaciones del sistema para descargas/importaciones en curso.
//
// Complementa la notificación multimedia de `audio_service`: aquélla dice
// qué suena; ésta enseña el progreso mientras una canción entra a la
// biblioteca o se bufa a un temporal. Todo es best-effort: si el plugin no
// está listo (tests, escritorio sin sesión), no-op silencioso.
library;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

abstract final class DownloadNotifications {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const int _id = 4101;
  static bool _ready = false;

  static bool get isReady => _ready;

  static Future<void> init() async {
    if (_ready) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: (_) {},
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Progreso indeterminado si `percent` es null; si no, 0..100.
  static Future<void> showProgress({
    required String title,
    String? body,
    int? percent,
  }) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: _id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'juicy_downloads',
            'Descargas',
            channelDescription: 'Progreso de descargas e importaciones',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showProgress: percent != null,
            progress: (percent ?? 0).clamp(0, 100),
            maxProgress: 100,
          ),
        ),
      );
    } catch (_) {
      // La notificación es accesoria: nunca debe romper la descarga.
    }
  }

  static Future<void> close() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (_) {}
  }
}
