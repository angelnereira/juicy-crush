// F2 wave 2 · exportación portable de toda la biblioteca.
// JSON abierto + M3U8 vainilla: sin cifrado, sin bloqueo propietario, sin red,
// sin cutover y sin escribir `index.sqlite3`. Los archivos de destino sólo se
// sobrescriben tras backup atómico y verificación SHA-256.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';

import 'analysis_feed.dart';
import 'api.dart';
import 'assertions.dart' show applyAssertionInTx;
import 'db/database.dart';
import 'models.dart';
import 'search.dart' as search;

/// Formato abierto y versionado. `lock: none` = sin bloqueo propietario.
const String kLibraryExportFormat = 'juicy-crush-library-v1';

class ExportOptions {
  const ExportOptions({
    this.includeSidecars = false,
    this.includeProvenance = false,
    this.includeConfidence = true,
  });

  /// Incluye fragmentos `analysis-contract/v1` reconstruidos de la BD.
  final bool includeSidecars;
  /// Incluye TODAS las aserciones (incluidas las superscriptadas).
  final bool includeProvenance;
  /// Si es `false` se omite `confidence` (el importador aplica 0.5 por campo
  /// no manual). `origin` SIEMPRE se exporta: es la garantía de manual-wins.
  final bool includeConfidence;
}

class LibraryExport {
  const LibraryExport({
    required this.payload,
    required this.json,
    required this.m3u8,
    required this.sha256,
    required this.trackCount,
    required this.warnings,
  });

  final Map<String, Object?> payload;
  final String json;
  final String m3u8;
  final String sha256;
  final int trackCount;
  final List<String> warnings;

  bool get degraded => warnings.isNotEmpty;
}

class BackupResult {
  const BackupResult({
    required this.path,
    required this.sha256,
    required this.replaced,
  });

  final String path;
  final String sha256;
  final bool replaced;
}

class ExportManifest {
  const ExportManifest({
    required this.files,
    required this.sha256,
    required this.tracks,
    required this.degraded,
    required this.backups,
    required this.exportedAt,
  });

  final List<String> files;
  final String sha256;
  final int tracks;
  final bool degraded;
  final List<String> backups;
  final int exportedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'format': kLibraryExportFormat,
        'files': files,
        'sha256': sha256,
        'tracks': tracks,
        'degraded': degraded,
        'backups': backups,
        'exported_at': exportedAt,
      };
}

class SidecarImportInfo {
  const SidecarImportInfo({
    required this.appliedFields,
    required this.appliedPeaks,
    required this.skipped,
    required this.manualWins,
  });

  final int appliedFields;
  final int appliedPeaks;
  final int skipped;
  final int manualWins;
}

class ImportReport {
  const ImportReport({
    required this.sha256,
    required this.tracks,
    required this.appliedFields,
    required this.skippedFields,
    required this.duplicatedTracks,
    required this.warnings,
    required this.sidecars,
    required this.mode,
  });

  final String sha256;
  final int tracks;
  final int appliedFields;
  final int skippedFields;
  final int duplicatedTracks;
  final List<String> warnings;
  final SidecarImportInfo sidecars;
  /// Siempre `'shadow'`; la importación nunca activa cutover.
  final String mode;
  bool get degraded => warnings.isNotEmpty;
}

class ExportIntegrityException implements Exception {
  const ExportIntegrityException(this.message);

  final String message;

  @override
  String toString() => 'ExportIntegrityException: $message';
}

///Extensiones de exportación/importación sobre la fachada wave 1.
extension LibraryExportApi on LocalDataApi {
  Future<LibraryExport> buildLibraryExport({
    ExportOptions options = const ExportOptions(),
  }) =>
      buildLibraryExportFrom(db, options: options);

  /// Escribe `<baseName>.json` y `<baseName>.m3u8` con backup atómico.
  Future<ExportManifest> writeLibraryExport({
    required String directory,
    String baseName = 'library',
    ExportOptions options = const ExportOptions(),
    void Function(File temporary)? onBeforeCommit,
  }) =>
      writeLibraryExportFiles(
        db,
        directory: directory,
        baseName: baseName,
        options: options,
        onBeforeCommit: onBeforeCommit,
      );

  /// Verifica SHA-256 antes de tocar la BD. Nunca borra nada.
  Future<ImportReport> importLibrary(String jsonText) =>
      importLibraryInto(db, jsonText);
}

Future<LibraryExport> buildLibraryExportFrom(
  LocalDatabase db, {
  ExportOptions options = const ExportOptions(),
}) async {
  final tracks = await db.select(db.tracks).get();
  final sources = await db.select(db.sourceRef).get();
  final effective = await db.select(db.fieldEffective).get();
  final assertions = await db.select(db.fieldAssertion).get();
  final tags = await db.select(db.tags).get();
  final trackTags = await db.select(db.trackTag).get();
  final markers = await db.select(db.markers).get();
  final playlists = await db.select(db.playlists).get();
  final playlistTracks = await db.select(db.playlistTrack).get();
  final folders = await db.select(db.folders).get();
  final sets = await db.select(db.sets).get();
  final setTracks = await db.select(db.setTracks).get();
  final downloads = await db.select(db.downloadedFile).get();
  final covers = await db.select(db.coverCache).get();

  final assertionById = {for (final a in assertions) a.assertionId: a};
  final warnings = <String>[];

  final playlistJson = <Object?>[];
  for (final p in playlists) {
    final entries = playlistTracks
        .where((e) => e.playlistId == p.playlistId)
        .toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    playlistJson.add(<String, Object?>{
      'playlist_id': p.playlistId,
      'title': p.title,
      'kind': p.kind,
      'source_url': _sanitizeUrl(p.sourceUrl),
      'created_at': p.createdAt,
      'updated_at': p.updatedAt,
      'tracks': [
        for (final e in entries)
          <String, Object?>{
            'track_id': e.trackId,
            'position': e.position,
            'original_position': e.originalPosition,
          },
      ],
    });
  }

  final folderJson = <Object?>[
    for (final f in folders)
      <String, Object?>{
        'path_rel': f.pathRel,
        'name': f.name,
        'parent_path_rel': f.parentId == null
            ? null
            : folders.where((x) => x.id == f.parentId).map((x) => x.pathRel).firstOrNull,
        'sort_order': f.sortOrder,
      },
  ];

  final trackJson = <Object?>[];
  for (final t in tracks) {
    final mySources = sources.where((s) => s.trackId == t.trackId).toList();
    final myEffective = effective.where((e) => e.trackId == t.trackId).toList();
    final myTags = trackTags.where((x) => x.trackId == t.trackId).toList();
    final myMarkers = markers.where((m) => m.trackId == t.trackId).toList();
    final download = downloads
        .where((d) => d.trackId == t.trackId)
        .cast<DownloadedFileData?>()
        .firstOrNull;
    final cover = covers
        .where((c) => c.trackId == t.trackId)
        .cast<CoverCacheData?>()
        .firstOrNull;
    final folder = folders.where((f) => f.id == t.folderId).firstOrNull;

    final fields = <String, Object?>{};
    for (final e in myEffective) {
      final field = <String, Object?>{
        'value': _decode(e.valueJson),
        'origin': e.origin,
        'assertion_id': e.assertionId,
        'observed_at': e.assertionId == null
            ? 0
            : assertionById[e.assertionId]?.observedAt ?? 0,
      };
      if (options.includeConfidence) field['confidence'] = e.confidence;
      fields[e.field] = field;
    }

    final track = <String, Object?>{
      'track_id': t.trackId,
      'title': t.title,
      'channel': t.channel,
      'duration_ms': t.durationMs,
      'published_at': t.publishedAt,
      'folder_path_rel': folder?.pathRel,
      'sources': [
        for (final s in mySources)
          <String, Object?>{
            'kind': s.kind,
            'native_id': s.nativeId,
            'url': _sanitizeUrl(s.url),
            'path_rel': _safeRelativePath(s.pathRel),
            'sha256': s.sha256,
            'channel': s.channel,
            'duration_ms': s.durationMs,
            'priority': s.priority,
            'is_canonical': s.isCanonical,
            'is_current': s.isCurrent,
            'observed_at': s.observedAt,
          },
      ],
      'fields': fields,
      'tags': [
        for (final x in myTags)
          tags.where((tag) => tag.tagId == x.tagId).map((tag) => tag.label).firstOrNull,
      ].whereType<String>().toList(),
      'markers': [
        for (final m in myMarkers)
          <String, Object?>{
            'marker_id': m.markerId,
            'slot': m.slot,
            'position_ms': m.positionMs,
            'label': m.label,
            'hot_cue': m.hotCue,
            'origin': m.origin,
            'confidence': m.confidence,
            'peaks_ref': m.peaksRef,
          },
      ],
      'downloaded': download == null
          ? null
          : <String, Object?>{
              'path_rel': _safeRelativePath(download.pathRel),
              'sha256': download.sha256,
              'size': download.size,
              'kind': download.kind,
              'status': download.status,
              'validated_at': download.validatedAt,
            },
      'cover': cover == null
          ? null
          : <String, Object?>{
              'path_rel': _safeRelativePath(cover.pathRel),
              'sha256': cover.sha256,
              'source': cover.source,
              'mime': cover.mime,
              'width': cover.width,
              'height': cover.height,
              'dominant_color': cover.dominantColor,
            },
    };
    if (options.includeProvenance) {
      track['provenance'] = [
        for (final a in assertions.where((a) => a.trackId == t.trackId))
          <String, Object?>{
            'assertion_id': a.assertionId,
            'field': a.field,
            'origin': a.origin,
            'confidence': a.confidence,
            'observed_at': a.observedAt,
            'superseded': a.superseded,
          },
      ];
    }
    trackJson.add(track);
  }

  final payload = <String, Object?>{
    'format': kLibraryExportFormat,
    'schema_version': 1,
    'license': 'portable-open-format',
    'lock': 'none',
    'exported_at': DateTime.now().millisecondsSinceEpoch,
    'source_mode': 'shadow',
    'options': <String, Object?>{
      'include_sidecars': options.includeSidecars,
      'include_provenance': options.includeProvenance,
      'include_confidence': options.includeConfidence,
    },
    'folders': folderJson,
    'playlists': playlistJson,
    'tracks': trackJson,
    'sets': [
      for (final s in sets)
        <String, Object?>{
          'set_id': s.setId,
          'name': s.name,
          'notes': s.notes,
          'target_duration_ms': s.targetDurationMs,
          'created_at': s.createdAt,
          'updated_at': s.updatedAt,
          'export_path_rel': _safeRelativePath(s.exportPathRel),
          'entries': [
            for (final e in setTracks.where((e) => e.setId == s.setId))
              <String, Object?>{
                'track_id': e.trackId,
                'position': e.position,
                'entry_ms': e.entryMs,
                'exit_ms': e.exitMs,
                'delta_bpm': e.deltaBpm,
                'camelot_from': e.camelotFrom,
                'camelot_to': e.camelotTo,
                'compatibility': e.compatibility,
                'energy_from': e.energyFrom,
                'energy_to': e.energyTo,
                'transition_note': e.transitionNote,
              },
          ],
        },
    ],
  };

  if (options.includeSidecars) {
    final feed = await readAnalysisFeed(
        db, tracks.map((t) => t.trackId).toList());
    payload['sidecars'] = <String, Object?>{
      for (final a in feed.tracks)
        if (a.waveformIsReal)
          '${a.trackId}.analysis.json': <String, Object?>{
            'contract': 'analysis-contract/v1',
            'track_id': a.trackId,
            'fields': <String, Object?>{
              'waveform': <String, Object?>{
                'value': <String, Object?>{
                  'peaks': a.peaks,
                  'buckets': a.peaks.length,
                },
                'confidence': a.waveformConfidence,
                'origin': a.waveformOrigin,
              },
            },
          },
    };
  }

  final payloadJson = jsonEncode(payload);
  final digest = sha256.convert(utf8.encode(payloadJson)).toString();
  final complete = <String, Object?>{
    ...payload,
    'integrity': <String, Object?>{
      'algorithm': 'sha256',
      'sha256': digest,
      'payload_bytes': utf8.encode(payloadJson).length,
    },
  };
  final jsonText = jsonEncode(complete);

  final m3u = _buildM3u(tracks, downloadByTrack: {
    for (final d in downloads) d.trackId: d,
  }, sourceByTrack: {
    for (final s in sources) s.trackId: s,
  }, warnings: warnings);

  return LibraryExport(
    payload: complete,
    json: jsonText,
    m3u8: m3u,
    sha256: digest,
    trackCount: tracks.length,
    warnings: warnings,
  );
}

String _buildM3u(
  List<Track> tracks, {
  required Map<String, DownloadedFileData> downloadByTrack,
  required Map<String, SourceRefData> sourceByTrack,
  required List<String> warnings,
}) {
  final out = <String>['#EXTM3U', '#PLAYLIST:Biblioteca juicy-crush'];
  final sorted = [...tracks]..sort((a, b) => a.title.compareTo(b.title));
  for (final t in sorted) {
    final download = downloadByTrack[t.trackId];
    final source = sourceByTrack[t.trackId];
    final path = _safeRelativePath(download?.pathRel) ??
        _safeRelativePath(source?.pathRel);
    if (path == null) {
      warnings.add('m3u: ruta no portable para ${t.trackId}');
      continue;
    }
    final seconds = t.durationMs == null ? 0 : t.durationMs! ~/ 1000;
    out.add('#EXTINF:$seconds,${t.title.replaceAll('\n', ' ')}');
    out.add(path);
  }
  return '${out.join('\r\n')}\r\n';
}

Future<ExportManifest> writeLibraryExportFiles(
  LocalDatabase db, {
  required String directory,
  required String baseName,
  ExportOptions options = const ExportOptions(),
  void Function(File temporary)? onBeforeCommit,
}) async {
  if (baseName.contains('/') ||
      baseName.contains('\\') ||
      baseName.endsWith('.sqlite3')) {
    throw ArgumentError.value(baseName, 'baseName', 'nombre de archivo inválido');
  }
  final export = await buildLibraryExportFrom(db, options: options);
  final jsonName = '$baseName.json';
  final m3uName = '$baseName.m3u8';
  final jsonBackup = await writeTextAtomically(
    directory: directory,
    fileName: jsonName,
    content: export.json,
    onBeforeCommit: onBeforeCommit,
  );
  final m3uBackup = await writeTextAtomically(
    directory: directory,
    fileName: m3uName,
    content: export.m3u8,
  );
  return ExportManifest(
    files: [jsonName, m3uName],
    sha256: export.sha256,
    tracks: export.trackCount,
    degraded: export.degraded,
    backups: [
      if (jsonBackup.replaced) jsonBackup.path,
      if (m3uBackup.replaced) m3uBackup.path,
    ],
    exportedAt: DateTime.now().millisecondsSinceEpoch,
  );
}

/// Escritura atómica: temporal → verificación SHA-256 → backup del original
/// → `rename`. Nunca sobrescribe un archivo del usuario sin copia de seguridad.
Future<BackupResult> writeTextAtomically({
  required String directory,
  required String fileName,
  required String content,
  String backupSuffix = '.juicy-bak',
  void Function(File temporary)? onBeforeCommit,
}) async {
  final dir = Directory(directory);
  if (!await dir.exists()) await dir.create(recursive: true);
  final target = File(_joinPath(directory, fileName));
  final temp = File('${target.path}.juicy-write');
  final expected = sha256.convert(utf8.encode(content)).toString();

  try {
    if (await temp.exists()) await temp.delete();
    await temp.writeAsString(content, flush: true);
    if (onBeforeCommit != null) onBeforeCommit(temp);
    final actual = sha256
        .convert(utf8.encode(await temp.readAsString()))
        .toString();
    if (actual != expected) {
      throw StateError('atomic_write_hash_mismatch: $fileName');
    }

    String? backupPath;
    String? backupSha;
    if (await target.exists()) {
      final original = await target.readAsBytes();
      backupSha = sha256.convert(original).toString();
      backupPath = '${target.path}$backupSuffix';
      final backup = File(backupPath);
      await backup.writeAsBytes(original, flush: true);
      final verified = sha256.convert(await backup.readAsBytes()).toString();
      if (verified != backupSha) {
        throw StateError('backup_hash_mismatch: $fileName');
      }
    }
    await temp.rename(target.path);
    return BackupResult(
      path: backupPath ?? '',
      sha256: backupSha ?? '',
      replaced: backupPath != null,
    );
  } catch (_) {
    if (await temp.exists()) {
      try {
        await temp.delete();
      } on FileSystemException {
        // El temporal puede haber desaparecido; el original queda intacto.
      }
    }
    rethrow;
  }
}

Future<ImportReport> importLibraryInto(
  LocalDatabase db,
  String jsonText,
) async {
  Object? decoded;
  try {
    decoded = jsonDecode(jsonText);
  } on FormatException {
    throw const ExportIntegrityException('JSON no válido');
  }
  if (decoded is! Map<String, dynamic>) {
    throw const ExportIntegrityException('El export debe ser un objeto JSON');
  }
  if (decoded['format'] != kLibraryExportFormat) {
    throw const ExportIntegrityException('formato desconocido: no se borra nada');
  }
  final integrity = decoded['integrity'];
  if (integrity is! Map<String, dynamic> ||
      integrity['algorithm'] != 'sha256' ||
      integrity['sha256'] is! String) {
    throw const ExportIntegrityException('falta manifiesto SHA-256');
  }
  final unsigned = Map<String, Object?>.from(decoded)..remove('integrity');
  final actual = sha256.convert(utf8.encode(jsonEncode(unsigned))).toString();
  if (actual != integrity['sha256']) {
    throw ExportIntegrityException('hash no coincide: $actual');
  }
  if (decoded['schema_version'] != 1) {
    throw const ExportIntegrityException('schema_version no soportada');
  }
  // La promoción de `decoded` no cruza el cierre de la transacción: se fija
  // aquí una referencia no anulable para todo el cuerpo importado.
  final payload = Map<String, dynamic>.from(decoded);

  return db.transaction(() async {
    final warnings = <String>[];
    final sync = await (db.select(db.deviceSyncState)
          ..where((s) => s.id.equals(1)))
        .getSingleOrNull();
    if (sync != null && sync.mode != 'shadow') {
      warnings.add('device_sync_state.mode=${sync.mode}: revisar antes de activar');
    }

    final folderByPath = <String, int>{};
    final folderRows = (payload['folders'] as List? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList()
      ..sort((a, b) => '${a['path_rel']}'.length.compareTo('${b['path_rel']}'.length));
    for (final f in folderRows) {
      final path = _safeRelativePath(f['path_rel'] as String?);
      if (path == null) {
        warnings.add('folder: ruta no portable ignorada');
        continue;
      }
      await db.into(db.folders).insert(
            FoldersCompanion.insert(
              name: '${f['name'] ?? path.split('/').last}',
              pathRel: path,
              createdAt: _asInt(f['created_at'], fallback: 1),
              updatedAt: _asInt(f['updated_at'], fallback: 1),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      final row = await (db.select(db.folders)
            ..where((x) => x.pathRel.equals(path)))
          .getSingleOrNull();
      if (row != null) folderByPath[path] = row.id;
    }

    var duplicatedTracks = 0;
    var appliedFields = 0;
    var skippedFields = 0;
    final trackRows = (payload['tracks'] as List? ?? const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .toList();
    for (final t in trackRows) {
      final trackId = '${t['track_id'] ?? ''}';
      if (trackId.isEmpty) continue;
      final exists = await (db.select(db.tracks)
            ..where((x) => x.trackId.equals(trackId)))
          .getSingleOrNull();
      if (exists != null) duplicatedTracks++;
      final now = DateTime.now().millisecondsSinceEpoch;
      await db.into(db.tracks).insert(
            TracksCompanion.insert(
              trackId: trackId,
              title: '${t['title'] ?? ''}',
              channel: Value(t['channel'] as String?),
              durationMs: Value(_asIntOrNull(t['duration_ms'])),
              publishedAt: Value(t['published_at'] as String?),
              folderId: Value(folderByPath[t['folder_path_rel']]),
              createdAt: _asInt(t['created_at'], fallback: now),
              updatedAt: _asInt(t['updated_at'], fallback: now),
            ),
            mode: InsertMode.insertOrIgnore,
          );

      for (final rawSource in (t['sources'] as List? ?? const <dynamic>[])) {
        if (rawSource is! Map<String, dynamic>) continue;
        final kind = '${rawSource['kind'] ?? ''}';
        final nativeId = '${rawSource['native_id'] ?? ''}';
        if (kind.isEmpty || nativeId.isEmpty) continue;
        final sourceId = sha256.convert(utf8.encode('$kind|$nativeId')).toString();
        await db.into(db.sourceRef).insert(
              SourceRefCompanion.insert(
                sourceId: sourceId,
                trackId: trackId,
                kind: kind,
                nativeId: nativeId,
                url: Value(_sanitizeUrl(rawSource['url'] as String?)),
                pathRel: Value(_safeRelativePath(rawSource['path_rel'] as String?)),
                sha256: Value(rawSource['sha256'] as String?),
                channel: Value(rawSource['channel'] as String?),
                durationMs: Value(_asIntOrNull(rawSource['duration_ms'])),
                observedAt: _asInt(rawSource['observed_at'], fallback: 0),
                priority: Value(_asInt(rawSource['priority'], fallback: 5)),
                isCanonical: Value(_asInt(rawSource['is_canonical'], fallback: 0)),
                isCurrent: Value(_asInt(rawSource['is_current'], fallback: 0)),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      final fields = t['fields'];
      if (fields is Map<String, dynamic>) {
        for (final entry in fields.entries) {
          if (entry.value is! Map<String, dynamic>) {
            skippedFields++;
            continue;
          }
          final field = entry.value as Map<String, dynamic>;
          final origin = '${field['origin'] ?? 'analysis'}';
          final confidence = (field['confidence'] as num?)?.toDouble() ??
              (origin == 'user' || origin == 'source_canonical' ? 1.0 : 0.5);
          final observedAt = _asInt(field['observed_at'], fallback: 0);
          final assertionId = field['assertion_id'] as String?;
          try {
            final outcome = await applyAssertionInTx(
              db,
              AssertionInput(
                trackId: trackId,
                field: entry.key,
                value: field['value'],
                origin: origin,
                confidence: confidence,
                observedAt: observedAt,
                assertionId: assertionId,
              ),
            );
            outcome.applied ? appliedFields++ : skippedFields++;
          } on ArgumentError {
            skippedFields++;
            warnings.add('campo desconocido ignorado: ${entry.key}');
          }
        }
      }

      for (final label in (t['tags'] as List? ?? const <dynamic>[])) {
        final tagId = sha256.convert(utf8.encode('user|$label')).toString();
        await db.into(db.tags).insert(
              TagsCompanion.insert(tagId: tagId, namespace: 'user', label: '$label'),
              mode: InsertMode.insertOrIgnore,
            );
        await db.into(db.trackTag).insert(
              TrackTagCompanion.insert(
                trackId: trackId,
                tagId: tagId,
                createdAt: now,
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      for (final rawMarker in (t['markers'] as List? ?? const <dynamic>[])) {
        if (rawMarker is! Map<String, dynamic>) continue;
        final markerId = '${rawMarker['marker_id'] ?? ''}';
        if (markerId.isEmpty) continue;
        await db.into(db.markers).insert(
              MarkersCompanion.insert(
                markerId: markerId,
                trackId: trackId,
                slot: Value(_asIntOrNull(rawMarker['slot'])),
                positionMs: _asInt(rawMarker['position_ms'], fallback: 0),
                label: Value(rawMarker['label'] as String?),
                hotCue: Value(_asInt(rawMarker['hot_cue'], fallback: 0)),
                origin: Value(rawMarker['origin'] as String?),
                confidence: Value((rawMarker['confidence'] as num?)?.toDouble()),
                peaksRef: Value(rawMarker['peaks_ref'] as String?),
                createdAt: _asInt(rawMarker['created_at'], fallback: 0),
                updatedAt: _asInt(rawMarker['updated_at'], fallback: 0),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }

      final downloaded = t['downloaded'];
      if (downloaded is Map<String, dynamic>) {
        final path = _safeRelativePath(downloaded['path_rel'] as String?);
        if (path != null) {
          await db.into(db.downloadedFile).insert(
                DownloadedFileCompanion.insert(
                  trackId: trackId,
                  pathRel: path,
                  sha256: Value(downloaded['sha256'] as String?),
                  size: _asInt(downloaded['size'], fallback: 0),
                  kind: Value('${downloaded['kind'] ?? 'mp3'}'),
                  status: Value('${downloaded['status'] ?? 'absent'}'),
                  validatedAt: Value(_asIntOrNull(downloaded['validated_at'])),
                ),
                mode: InsertMode.insertOrReplace,
              );
        }
      }

      final cover = t['cover'];
      if (cover is Map<String, dynamic>) {
        final path = _safeRelativePath(cover['path_rel'] as String?);
        final sha = cover['sha256'] as String?;
        if (path != null && sha != null && sha.length == 64) {
          await db.into(db.coverCache).insert(
                CoverCacheCompanion.insert(
                  trackId: trackId,
                  pathRel: path,
                  sha256: sha,
                  source: '${cover['source'] ?? 'file'}',
                  mime: Value(cover['mime'] as String?),
                  width: Value(_asIntOrNull(cover['width'])),
                  height: Value(_asIntOrNull(cover['height'])),
                  dominantColor: Value(_asIntOrNull(cover['dominant_color'])),
                  observedAt: _asInt(cover['observed_at'], fallback: 0),
                ),
                mode: InsertMode.insertOrReplace,
              );
        }
      }
    }

    for (final rawPlaylist in (payload['playlists'] as List? ?? const <dynamic>[])) {
      if (rawPlaylist is! Map<String, dynamic>) continue;
      final id = '${rawPlaylist['playlist_id'] ?? ''}';
      if (id.isEmpty) continue;
      await db.into(db.playlists).insert(
            PlaylistsCompanion.insert(
              playlistId: id,
              title: '${rawPlaylist['title'] ?? ''}',
              kind: Value('${rawPlaylist['kind'] ?? 'imported'}'),
              sourceUrl: Value(_sanitizeUrl(rawPlaylist['source_url'] as String?)),
              createdAt: _asInt(rawPlaylist['created_at'], fallback: 0),
              updatedAt: _asInt(rawPlaylist['updated_at'], fallback: 0),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      for (final rawEntry in (rawPlaylist['tracks'] as List? ?? const <dynamic>[])) {
        if (rawEntry is! Map<String, dynamic>) continue;
        final trackId = '${rawEntry['track_id'] ?? ''}';
        if (trackId.isEmpty) continue;
        await db.into(db.playlistTrack).insert(
              PlaylistTrackCompanion.insert(
                playlistId: id,
                trackId: trackId,
                position: _asInt(rawEntry['position'], fallback: 0),
                originalPosition:
                    _asInt(rawEntry['original_position'], fallback: 0),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }

    for (final rawSet in (payload['sets'] as List? ?? const <dynamic>[])) {
      if (rawSet is! Map<String, dynamic>) continue;
      final id = '${rawSet['set_id'] ?? ''}';
      if (id.isEmpty) continue;
      await db.into(db.sets).insert(
            SetsCompanion.insert(
              setId: id,
              name: '${rawSet['name'] ?? ''}',
              notes: Value(rawSet['notes'] as String?),
              targetDurationMs: Value(_asIntOrNull(rawSet['target_duration_ms'])),
              createdAt: _asInt(rawSet['created_at'], fallback: 0),
              updatedAt: _asInt(rawSet['updated_at'], fallback: 0),
              exportPathRel: Value(_safeRelativePath(rawSet['export_path_rel'] as String?)),
            ),
            mode: InsertMode.insertOrIgnore,
          );
      for (final rawEntry in (rawSet['entries'] as List? ?? const <dynamic>[])) {
        if (rawEntry is! Map<String, dynamic>) continue;
        final trackId = '${rawEntry['track_id'] ?? ''}';
        if (trackId.isEmpty) continue;
        await db.into(db.setTracks).insert(
              SetTracksCompanion.insert(
                setId: id,
                trackId: trackId,
                position: _asInt(rawEntry['position'], fallback: 0),
                entryMs: Value(_asInt(rawEntry['entry_ms'], fallback: 0)),
                exitMs: Value(_asIntOrNull(rawEntry['exit_ms'])),
                deltaBpm: Value((rawEntry['delta_bpm'] as num?)?.toDouble()),
                camelotFrom: Value(rawEntry['camelot_from'] as String?),
                camelotTo: Value(rawEntry['camelot_to'] as String?),
                compatibility:
                    Value((rawEntry['compatibility'] as num?)?.toDouble()),
                energyFrom: Value((rawEntry['energy_from'] as num?)?.toDouble()),
                energyTo: Value((rawEntry['energy_to'] as num?)?.toDouble()),
                transitionNote: Value(rawEntry['transition_note'] as String?),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    }

    final sidecars = <String, String>{};
    final rawSidecars = payload['sidecars'];
    if (rawSidecars is Map<String, dynamic>) {
      rawSidecars.forEach((key, value) {
        if (value is Map<String, dynamic>) sidecars[key] = jsonEncode(value);
      });
    }
    // Ambos caminos se normalizan a SidecarImportInfo: el resultado del
    // ingestor es SidecarImportResult y no debe filtrarse como `Object`.
    final SidecarImportResult ingested = sidecars.isEmpty
        ? const SidecarImportResult(
            appliedFields: 0, appliedPeaks: 0, skipped: 0, manualWins: 0)
        : await ingestSidecarsInto(db, sidecars);
    final sidecarResult = SidecarImportInfo(
      appliedFields: ingested.appliedFields,
      appliedPeaks: ingested.appliedPeaks,
      skipped: ingested.skipped,
      manualWins: ingested.manualWins,
    );

    await search.reindexFts(db);
    await search.refreshCompleteness(db);

    return ImportReport(
      sha256: actual,
      tracks: trackRows.length,
      appliedFields: appliedFields,
      skippedFields: skippedFields,
      duplicatedTracks: duplicatedTracks,
      warnings: warnings,
      sidecars: sidecarResult,
      mode: 'shadow',
    );
  });
}

Object? _decode(String? raw) {
  if (raw == null) return null;
  try {
    return jsonDecode(raw);
  } on FormatException {
    return raw;
  }
}

String? _sanitizeUrl(Object? raw) {
  if (raw == null) return null;
  final text = '$raw';
  final uri = Uri.tryParse(text);
  if (uri == null) return null;
  // Nunca exportar query/fragment: pueden contener tokens o credenciales.
  return uri.replace(query: '', fragment: '').toString();
}

/// Acepta sólo rutas relativas. Rechaza absolutas, `..`, esquemas y secretos
/// en query/fragment. Devuelve `null` para que el llamador pueda marcar `degraded`.
String? _safeRelativePath(Object? raw) {
  if (raw == null) return null;
  var path = '$raw'.replaceAll('\\', '/');
  if (path.isEmpty || path.startsWith('/') || path.startsWith('~')) return null;
  if (RegExp(r'^[A-Za-z]:').hasMatch(path)) return null;
  if (path.contains('?') || path.contains('#')) return null;
  if (Uri.tryParse(path)?.hasScheme == true) return null;
  final parts = path.split('/');
  if (parts.any((p) => p == '..')) return null;
  return parts.where((p) => p.isNotEmpty && p != '.').join('/');
}

String _joinPath(String directory, String fileName) {
  if (fileName.contains('/') || fileName.contains('\\')) {
    throw ArgumentError.value(fileName, 'fileName', 'debe ser un nombre simple');
  }
  final base = directory.endsWith('/') ? directory : '$directory/';
  return '$base$fileName';
}

int _asInt(Object? value, {required int fallback}) =>
    (value is num ? value.toInt() : int.tryParse('$value')) ?? fallback;

int? _asIntOrNull(Object? value) =>
    value is num ? value.toInt() : int.tryParse('$value');
