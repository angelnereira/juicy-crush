// F2 wave 2 · Estado de sesión mínimo (0 paquetes nuevos de estado).
// Regla de oro: un guardado con éxito NUNCA muestra error ni expulsa.
// La BD drift inyectada es la única fuente persistente; los notificadores sólo
// contienen estado efímero y de navegación.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';
import 'data/data.dart';
import 'local_library.dart';

/// Clases de fallo. Nunca se muestra una dirección, puerto, URI ni stack.
enum FailureKind {
  offline,
  timeout,
  auth,
  forbidden,
  missing,
  server,
  parse,
  canceled,
  conflict,
  storage,
  unknown,
}

/// Error tipado. `persisted == true` significa que la operación ya se guardó:
/// la UI debe callar y conservar la pantalla.
class AppFailure implements Exception {
  const AppFailure(
    this.kind,
    this.message, {
    this.cause,
    this.jobId,
    this.persisted = false,
  });

  final FailureKind kind;
  final String message;
  final Object? cause;
  final String? jobId;
  final bool persisted;

  /// La hoja de Métricas mostraba `ClientException with SocketException ...`.
  /// Aquí `toString()` es siempre lenguaje humano.
  @override
  String toString() => message;
}

/// Único traductor de errores de la app (sustituye los dos `_friendlyError`).
class FailureMessages {
  const FailureMessages._();

  static String es(FailureKind kind) => switch (kind) {
        FailureKind.offline =>
          'Sin conexión. Lo que ya guardamos sigue disponible en tu biblioteca.',
        FailureKind.timeout =>
          'Tardó demasiado. Lo que ya guardamos está a salvo; inténtalo de nuevo.',
        FailureKind.auth => 'No tienes acceso a esta biblioteca.',
        FailureKind.forbidden => 'No tienes permiso para hacer ese cambio.',
        FailureKind.missing => 'No encontramos ese dato en tu biblioteca.',
        FailureKind.server =>
          'El servicio no responde ahora. Tus datos locales siguen intactos.',
        FailureKind.parse => 'No pudimos leer esos datos. Inténtalo de nuevo.',
        FailureKind.canceled => 'Operación cancelada.',
        FailureKind.conflict =>
          'Se conserva tu valor manual: el análisis no lo sobrescribió.',
        FailureKind.storage =>
          'No pudimos abrir tu biblioteca local. Puedes seguir usando la app.',
        FailureKind.unknown => 'No se pudo completar la acción. Inténtalo de nuevo.',
      };

  /// Traduce cualquier excepción sin exponer su contenido técnico.
  static String from(Object error) {
    if (error is AppFailure) return error.message;
    return es(FailureKind.unknown);
  }
}

typedef Outcome<T> = ({T? value, AppFailure? failure});

/// `JobView.isTerminal` del sistema de diseño, aplicado al estado crudo que
/// conserva la cola (los modelos de vista son efímeros, el estado es persistente).
/// Cliente que degrada Métricas a la BD local cuando el servidor no responde.
/// Se inyecta desde [AppSettings.api]; ninguna pantalla necesita cambios.
class LocalFallbackApi extends JuicyApi {
  LocalFallbackApi(super.baseUrl, super.token, this.data);

  @override
  Future<Map<String, dynamic>> chartsSync({
    String region = 'PA',
    int since = 0,
  }) async {
    try {
      return await super.chartsSync(region: region, since: since);
    } catch (_) {
      // Sin motor no hay delta: vacío honesto con el cursor intacto, para
      // que el servicio SWR no marque como fresco un vacío inventado por
      // un fallback que ni siquiera intentó la petición real.
      return <String, dynamic>{
        'region': region,
        'since': since,
        'cursor': since,
        'count': 0,
        'snapshots': <dynamic>[],
      };
    }
  }
  @override
  Future<Map<String, dynamic>> createPlaylist(String title) async {
    try {
      return await super.createPlaylist(title);
    } catch (_) {
      final created = await LocalLibrary().createPlaylist(title);
      if (created == null) {
        throw AppFailure(
          FailureKind.missing,
          FailureMessages.es(FailureKind.missing),
        );
      }
      return created;
    }
  }

  @override
  Future<Map<String, dynamic>> removeTrackFromPlaylist(
    String id,
    String trackId,
  ) async {
    try {
      return await super.removeTrackFromPlaylist(id, trackId);
    } catch (_) {
      final removed =
          await LocalLibrary().removeTrackFromPlaylist(id, trackId);
      return <String, dynamic>{
        'ok': true,
        'removed': removed,
        'id': id,
        'track_id': trackId,
      };
    }
  }

  @override
  Future<Map<String, dynamic>> addTrackToPlaylist(
    String id,
    Map<String, dynamic> track,
  ) async {
    try {
      return await super.addTrackToPlaylist(id, track);
    } catch (_) {
      final added = await LocalLibrary().addTrackToPlaylist(id, track);
      return <String, dynamic>{'ok': true, 'added': added, 'id': id};
    }
  }

  @override
  Future<Map<String, dynamic>> reorderPlaylist(
    String id,
    List<String> ids,
  ) async {
    try {
      return await super.reorderPlaylist(id, ids);
    } catch (_) {
      await LocalLibrary().reorderPlaylist(id, ids);
      return <String, dynamic>{'ok': true, 'order': ids};
    }
  }


  final LocalDataApi? data;

  @override
  Future<Map<String, dynamic>> trackMetrics(String id) async {
    try {
      final remote = await super.trackMetrics(id);
      final current = remote['current'];
      if (current is Map && current.isNotEmpty) return remote;
    } catch (_) {
      // Caída a datos locales; el mensaje técnico nunca llega a la UI.
    }
    final local = await _localMetrics(id);
    if (local.isEmpty) {
      throw AppFailure(
        FailureKind.missing,
        FailureMessages.es(FailureKind.missing),
      );
    }
    return <String, dynamic>{
      'id': id,
      'current': local,
      'history': <dynamic>[],
      'source': 'local',
    };
  }

  Future<Map<String, dynamic>> _localMetrics(String id) async {
    final api = data;
    if (api == null) return <String, dynamic>{};
    final query = api.db.select(api.db.fieldEffective)
      ..where((f) => f.trackId.equals(id));
    final rows = await query.get();
    final result = <String, dynamic>{};
    for (final row in rows) {
      final raw = row.valueJson;
      if (raw == null) continue;
      Object? value;
      try {
        value = jsonDecode(raw);
      } catch (_) {
        value = raw;
      }
      result[row.field] = value;
    }
    return result;
  }
}

/// Configuración compartida. La BD se inyecta; no se crea aquí.
class AppSettings extends ChangeNotifier {
  static const _storage = FlutterSecureStorage();

  String baseUrl;
  String token;
  String outDir;
  int jobs;
  bool playlistSubdir;
  bool localFirst;
  bool autoAnalyzeOnDownload;
  int analysisMaxDurationSec;
  double analysisConfidenceMin;
  int spectrogramResolution;
  bool autoFetchArtwork;
  bool loaded = false;

  final LocalDataApi? data;

  JuicyApi? _api;

  AppSettings({
    this.baseUrl = 'http://127.0.0.1:18080',
    this.token = '',
    this.localFirst = true,
    this.outDir = '/mixes',
    this.jobs = 6,
    this.playlistSubdir = true,
    this.autoAnalyzeOnDownload = true,
    this.analysisMaxDurationSec = 360,
    this.analysisConfidenceMin = 0.35,
    this.spectrogramResolution = 256,
    this.autoFetchArtwork = true,
    this.data,
  });

  static const _baseOverride = String.fromEnvironment('JUICY_BASE');
  static const _tokenOverride = String.fromEnvironment('JUICY_TOKEN');

  /// Un único cliente por configuración, con fallback local de Métricas.
  JuicyApi get api => _api ??= LocalFallbackApi(baseUrl, token, data);

  bool get hasServer => baseUrl.trim().isNotEmpty;

  Future<void> load() async {
    final base = await _storage.read(key: 'base_url');
    final tok = await _storage.read(key: 'token');
    final out = await _storage.read(key: 'out_dir');
    final j = await _storage.read(key: 'jobs');
    final sub = await _storage.read(key: 'playlist_subdir');
    final local = await _storage.read(key: 'local_first');
    final analyze = await _storage.read(key: 'auto_analyze');
    final maxDur = await _storage.read(key: 'analysis_max_duration');
    final minConf = await _storage.read(key: 'analysis_min_confidence');
    final specRes = await _storage.read(key: 'spectrogram_resolution');
    final art = await _storage.read(key: 'auto_fetch_artwork');

    localFirst = local == null ? true : local != 'false';
    baseUrl = _baseOverride.isNotEmpty ? _baseOverride : (base ?? baseUrl);
    token = _tokenOverride.isNotEmpty ? _tokenOverride : (tok ?? token);
    outDir = out ?? outDir;
    if (j != null) jobs = int.tryParse(j) ?? jobs;
    if (sub != null) playlistSubdir = sub == 'true';
    if (analyze != null) autoAnalyzeOnDownload = analyze != 'false';
    if (maxDur != null) analysisMaxDurationSec = int.tryParse(maxDur) ?? analysisMaxDurationSec;
    if (minConf != null) analysisConfidenceMin = double.tryParse(minConf) ?? analysisConfidenceMin;
    if (specRes != null) spectrogramResolution = int.tryParse(specRes) ?? spectrogramResolution;
    if (art != null) autoFetchArtwork = art != 'false';
    loaded = true;
    if (_baseOverride.isNotEmpty || _tokenOverride.isNotEmpty) {
      await save();
    }
    _api = null;
    notifyListeners();
  }

  Future<void> save() async {
    await _storage.write(key: 'base_url', value: baseUrl.trim());
    await _storage.write(key: 'token', value: token.trim());
    await _storage.write(key: 'out_dir', value: outDir.trim());
    await _storage.write(key: 'jobs', value: jobs.toString());
    await _storage.write(key: 'playlist_subdir', value: playlistSubdir.toString());
    await _storage.write(key: 'local_first', value: localFirst.toString());
    await _storage.write(key: 'auto_analyze', value: autoAnalyzeOnDownload.toString());
    await _storage.write(key: 'analysis_max_duration', value: analysisMaxDurationSec.toString());
    await _storage.write(key: 'analysis_min_confidence', value: analysisConfidenceMin.toString());
    await _storage.write(key: 'spectrogram_resolution', value: spectrogramResolution.toString());
    await _storage.write(key: 'auto_fetch_artwork', value: autoFetchArtwork.toString());
    _api = null;
    notifyListeners();
  }

  void update({
    String? base,
    String? tokenValue,
    String? out,
    int? jobCount,
    bool? subdir,
    bool? autoAnalyze,
    int? maxDuration,
    double? minConfidence,
    int? spectrogramResolutionValue,
    bool? fetchArtwork,
  }) {
    if (base != null) baseUrl = base;
    if (tokenValue != null) token = tokenValue;
    if (out != null) outDir = out;
    if (jobCount != null) jobs = jobCount;
    if (subdir != null) playlistSubdir = subdir;
    if (autoAnalyze != null) autoAnalyzeOnDownload = autoAnalyze;
    if (maxDuration != null) analysisMaxDurationSec = maxDuration;
    if (minConfidence != null) analysisConfidenceMin = minConfidence;
    if (spectrogramResolutionValue != null) spectrogramResolution = spectrogramResolutionValue;
    if (fetchArtwork != null) autoFetchArtwork = fetchArtwork;
    _api = null;
    notifyListeners();
  }
}

