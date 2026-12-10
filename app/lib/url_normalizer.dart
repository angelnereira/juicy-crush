// C01 (patrón R): normalizador puro de URLs de entrada.
//
// No hace red, no ejecuta JS, no mantiene estado. Es una función pura sobre
// `Uri`; lo que no puede afirmarse se rechaza con razón en vez de inventarse.
library;

/// Tipo de fuente reconocida por la forma de la URL.
enum NormalizedKind { video, playlist, short, unknown }

/// Resultado tipado o rechazo con razón legible, sin datos de red.
class NormalizedResult {
  const NormalizedResult._({
    this.id,
    this.kind = NormalizedKind.unknown,
    this.rawUrl = '',
    this.reason,
  });

  factory NormalizedResult.ok({
    required String id,
    required NormalizedKind kind,
    required String rawUrl,
  }) => NormalizedResult._(id: id, kind: kind, rawUrl: rawUrl);

  factory NormalizedResult.reject(String reason) =>
      NormalizedResult._(reason: reason);

  final String? id;
  final NormalizedKind kind;
  final String rawUrl;
  final String? reason;

  bool get isRejected => reason != null;
  bool get isAccepted => !isRejected;
}

/// Normaliza las 3 formas reconocidas (`/watch?v=`, `/playlist?list=`,
/// `/shorts/<id>`), más `youtu.be/<id>` y URLs con `&list=`.
class UrlNormalizer {
  const UrlNormalizer();

  static const Set<String> _hosts = <String>{
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'youtu.be',
  };

  static const int _maxIdLength = 64;

  NormalizedResult normalize(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return NormalizedResult.reject('URL vacía');
    }
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) {
      return NormalizedResult.reject('URL inválida');
    }
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') {
      return NormalizedResult.reject('Esquema no admitido: $scheme');
    }
    final host = uri.host.toLowerCase();
    if (!_hosts.contains(host)) {
      return NormalizedResult.reject('Dominio no admitido');
    }

    if (host == 'youtu.be') {
      final id = _cleanSegment(
        uri.pathSegments.where((s) => s.isNotEmpty).firstOrNull,
      );
      if (id == null) {
        return NormalizedResult.reject('Falta el identificador');
      }
      return NormalizedResult.ok(
        id: id,
        kind: NormalizedKind.video,
        rawUrl: trimmed,
      );
    }

    final path = uri.path;
    final listId = _cleanParam(uri.queryParameters['list']);
    if (path == '/playlist' || path.endsWith('/playlist')) {
      if (listId == null) {
        return NormalizedResult.reject('Falta el identificador de playlist');
      }
      return NormalizedResult.ok(
        id: listId,
        kind: NormalizedKind.playlist,
        rawUrl: trimmed,
      );
    }

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isNotEmpty && segments.first == 'shorts') {
      if (segments.length < 2) {
        return NormalizedResult.reject('Falta el identificador de short');
      }
      final id = _cleanSegment(segments[1]);
      if (id == null) {
        return NormalizedResult.reject('Identificador de short inválido');
      }
      return NormalizedResult.ok(
        id: id,
        kind: NormalizedKind.short,
        rawUrl: trimmed,
      );
    }

    if (path == '/watch' || path.endsWith('/watch')) {
      final videoId = _cleanParam(uri.queryParameters['v']);
      if (videoId != null) {
        return NormalizedResult.ok(
          id: videoId,
          kind: NormalizedKind.video,
          rawUrl: trimmed,
        );
      }
      if (listId != null) {
        return NormalizedResult.ok(
          id: listId,
          kind: NormalizedKind.playlist,
          rawUrl: trimmed,
        );
      }
      return NormalizedResult.reject('Falta v y list');
    }

    if (listId != null) {
      return NormalizedResult.ok(
        id: listId,
        kind: NormalizedKind.playlist,
        rawUrl: trimmed,
      );
    }
    return NormalizedResult.reject('Forma de URL no reconocida');
  }

  static String? _cleanParam(String? value) {
    if (value == null) return null;
    return _cleanSegment(value);
  }

  static String? _cleanSegment(String? value) {
    if (value == null) return null;
    final id = value.trim();
    if (id.isEmpty || id.length > _maxIdLength) return null;
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) return null;
    return id;
  }
}
