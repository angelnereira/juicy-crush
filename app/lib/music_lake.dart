// Music Lake (ADR-00W): UNA sola carpeta para todos los audios autorizados.
//
// Las playlists guardan **referencias ordenadas por Track ID**, nunca copias
// físicas del audio: el manifiesto/índice es portable y el audio vive aquí una
// sola vez. El hash SHA-256 del contenido identifica la copia canónica, así que
// dos pistas con el mismo contenido apuntan al MISMO archivo del lake.
//
// Este archivo sólo describe el diseño de rutas y referencias: no descarga,
// copia ni elimina audio (ADR-00Y retiró la descarga de audio desde YouTube).
library;

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Referencia lógica que usan las playlists para «invocar» una pista del lake.
///
/// Contiene un ID, una ruta relativa portable y, opcionalmente, el hash del
/// contenido. NO contiene audio ni crea ningún archivo: es la dirección de la
/// copia canónica, no la copia.
class MusicLakeReference {
  const MusicLakeReference({
    required this.trackId,
    required this.pathRel,
    this.sha256,
  });

  /// Identificador de la pista; clave usada por `playlist_track`.
  final String trackId;

  /// Ruta relativa portable, siempre `MusicLake/<nombre canónico>`.
  final String pathRel;

  /// SHA-256 del contenido, cuando se conoce; base de la deduplicación.
  final String? sha256;

  String get fileName => pathRel.split('/').last;

  MusicLakeReference copyWith({String? pathRel, String? sha256}) =>
      MusicLakeReference(
        trackId: trackId,
        pathRel: pathRel ?? this.pathRel,
        sha256: sha256 ?? this.sha256,
      );

  @override
  String toString() => 'MusicLakeReference($trackId -> $pathRel)';
}

/// Carpeta común `MusicLake` bajo el directorio de documentos de la app.
///
/// Resolución portable: `documentsPath` se obtiene con `path_provider` y las
/// rutas se componen con `Uri.directory(...).resolve(...)` (separadores del
/// sistema), mientras que `path_rel` se guarda siempre con `/` para que el
/// manifiesto sea portable entre plataformas.
class MusicLake {
  MusicLake({required this.documentsPath});

  /// Nombre único de la carpeta común (ADR-00W §17).
  static const String folderName = 'MusicLake';

  /// Longitud máxima del título en el nombre canónico (misma regla que el
  /// `canonicalAudioFileName` heredado, para no cambiar nombres existentes).
  static const int maxTitleLength = 90;

  /// Resuelve el lake de forma portable desde el directorio de documentos.
  static Future<MusicLake> resolve() async {
    final dir = await getApplicationDocumentsDirectory();
    return MusicLake(documentsPath: dir.path);
  }

  /// Directorio de documentos inyectable (tests sin plugins).
  final String documentsPath;

  /// Ruta relativa de la carpeta: una sola ruta, sin subcarpetas por playlist.
  String get directoryRel => folderName;

  /// Ruta absoluta portable de la carpeta común.
  String get directoryPath => Uri.directory(documentsPath)
      .resolve('$folderName/')
      .toFilePath();

  /// Crea la carpeta si falta; nunca toca archivos de audio.
  Future<Directory> ensureDirectory() async {
    final dir = Directory(directoryPath);
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Nombre canónico y estable: depende del ID y del título, nunca de la
  /// posición en una playlist (reordenar no renombra ni duplica archivos).
  /// Regla pura y portable: no necesita resolver el directorio.
  static String canonicalFileName(
    String trackId,
    String title, [
    String ext = 'mp3',
  ]) {
    final id = _safe(trackId, fallback: 'unknown');
    final cleanTitle = _safe(title, fallback: id);
    final trimmed = cleanTitle.length > maxTitleLength
        ? cleanTitle.substring(0, maxTitleLength)
        : cleanTitle;
    return '$id - $trimmed.${_extension(ext)}';
  }

  /// `path_rel` canónico y portable, tal como se guarda en
  /// `downloaded_file.path_rel` y `source_ref.path_rel`.
  String pathRelFor(
    String trackId, {
    String? title,
    String ext = 'mp3',
  }) =>
      '$folderName/${canonicalFileName(trackId, title ?? trackId, ext)}';

  /// Ruta absoluta portable del archivo canónico (para verificar existencia).
  String pathFor(
    String trackId, {
    String? title,
    String ext = 'mp3',
  }) =>
      pathForRel(pathRelFor(trackId, title: title, ext: ext));

  /// Resuelve un `path_rel` del lake a ruta absoluta; rechaza rutas de fuera.
  String pathForRel(String pathRel) {
    if (!isLakePath(pathRel)) {
      throw ArgumentError.value(pathRel, 'pathRel', 'Ruta fuera del MusicLake');
    }
    return Uri.directory(documentsPath).resolve(pathRel).toFilePath();
  }

  /// Referencia lógica por ID: lo que una playlist guarda (nunca una copia).
  MusicLakeReference reference(
    String trackId, {
    String? title,
    String ext = 'mp3',
    String? sha256,
  }) =>
      MusicLakeReference(
        trackId: trackId,
        pathRel: pathRelFor(trackId, title: title, ext: ext),
        sha256: sha256,
      );

  /// Sólo se acepta la ruta plana `MusicLake/<archivo>`: una sola carpeta.
  bool isLakePath(String pathRel) {
    final parts = pathRel
        .replaceAll('\\', '/')
        .split('/')
        .where((p) => p.isNotEmpty)
        .toList();
    return parts.length == 2 &&
        parts.first == folderName &&
        parts.last != '.' &&
        parts.last != '..';
  }

  /// Existencia real del archivo canónico (no una señal inventada).
  bool exists(String pathRel) =>
      isLakePath(pathRel) && File(pathForRel(pathRel)).existsSync();

  /// Deduplicación por contenido: `hash -> única referencia canónica`.
  /// Un hash repetido se colapsa en la primera referencia; sin hash no se
  /// puede afirmar igualdad de contenido y la referencia se ignora aquí.
  Map<String, MusicLakeReference> dedupeByHash(
    Iterable<MusicLakeReference> references,
  ) {
    final canonical = <String, MusicLakeReference>{};
    for (final ref in references) {
      final hash = ref.sha256?.trim();
      if (hash == null || hash.isEmpty) continue;
      canonical.putIfAbsent(hash, () => ref);
    }
    return canonical;
  }

  /// Consulta: cuántas referencias comparten [sha256]. `1` = una sola copia.
  int hashCount(Iterable<MusicLakeReference> references, String sha256) =>
      references.where((r) => r.sha256?.trim() == sha256.trim()).length;

  /// Consulta: la única referencia canónica de [sha256], si existe.
  MusicLakeReference? canonicalForHash(
    Iterable<MusicLakeReference> references,
    String sha256,
  ) =>
      dedupeByHash(references)[sha256.trim()];

  static String _safe(String value, {required String fallback}) {
    final clean = value
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    return clean.isEmpty ? fallback : clean;
  }

  static String _extension(String ext) {
    final clean = ext
        .replaceAll(RegExp(r'^\.+'), '')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '_')
        .trim();
    return clean.isEmpty ? 'mp3' : clean;
  }
}
