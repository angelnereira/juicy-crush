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
  static Future<bool?>? _permissionRequest;

  static bool get isReady => _ready;

  /// Inicializa el plugin SIN pedir permiso de notificacion (puerta D7,
  /// D-UX-03): el permiso se solicita contextualmente en la primera
  /// descarga/importacion, nunca en frio al arrancar. En iOS los defaults
  /// pedirian alert/sound/badge al inicializar, asi que van en false.
  static Future<void> init() async {
    if (_ready) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (_) {},
      );
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Permiso pedido una sola vez, desde una accion del usuario (descargar o
  /// importar). Su fallo nunca bloquea la inicializacion ni la descarga.
  static Future<bool> _ensurePermission() async {
    _permissionRequest ??= _requestPermission();
    return await _permissionRequest ?? true;
  }

  static Future<bool?> _requestPermission() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        return await android.requestNotificationsPermission();
      }
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, sound: true, badge: true);
    } catch (_) {
      return null;
    }
  }

  /// Progreso indeterminado si `percent` es null; si no, 0..100.
  static Future<void> showProgress({
    required String title,
    String? body,
    int? percent,
  }) async {
    if (!_ready) await init();
    if (!_ready) return;
    if (!await _ensurePermission()) return;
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
            // El titulo de la pista no debe leerse en pantalla de bloqueo.
            visibility: NotificationVisibility.private,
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


  /// Notificación final, no persistente: el usuario sabe si terminó o falló.
  static Future<void> showDone({
    required bool ok,
    String? body,
  }) async {
    if (!_ready) await init();
    if (!_ready) return;
    if (!await _ensurePermission()) return;
    try {
      await _plugin.show(
        id: _id,
        title: ok ? 'Canción lista' : 'No se pudo preparar',
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'juicy_downloads',
            'Descargas',
            channelDescription: 'Progreso de descargas e importaciones',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: false,
            autoCancel: true,
            visibility: NotificationVisibility.private,
          ),
        ),
      );
    } catch (_) {}
  }

  static Future<void> close() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (_) {}
  }
}
