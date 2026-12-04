// F2 wave 1 · tipos públicos de la API de datos. Los agentes 7 y 10 consumen
// estas clases en wave 2; ningún tipo expone secretos ni rutas absolutas.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Campos que aceptan aserciones (whitelist del contrato §4).
const Set<String> kAssertionFields = {
  'title',
  'artist',
  'bpm',
  'musical_key',
  'genre',
  'notes',
  'tags',
  'cue_points',
  'energy',
  'color',
  'cover',
};

const Set<String> kAssertionOrigins = {
  'user',
  'source_canonical',
  'analysis',
  'id3',
  'youtube',
  'heuristic',
};

/// Dominio usuario: el análisis nunca sustituye estos campos (§4.6).
const Set<String> kUserDomainFields = {'notes', 'cue_points'};

/// Prioridad de precedencia: menor gana. `analysis` con confianza < 0.8 se
/// degrada a 4 (`low_confidence_demoted`).
int originPriority(String origin, double confidence) {
  switch (origin) {
    case 'user':
      return 0;
    case 'source_canonical':
      return 1;
    case 'analysis':
      return confidence >= 0.8 ? 2 : 4;
    case 'id3':
      return 3;
    case 'youtube':
      return 4;
    case 'heuristic':
      return 5;
    default:
      return 99;
  }
}

/// factor de completitud por origen y confianza (docs/f1/04 §8).
double completenessFactor(String origin, double confidence) {
  switch (origin) {
    case 'user':
    case 'source_canonical':
      return 1.0;
    case 'analysis':
    case 'id3':
    case 'youtube':
      return confidence;
    case 'heuristic':
      return confidence * 0.5;
    default:
      return 0.0;
  }
}

///，`null` como valor = limpiar el campo.
class AssertionInput {
  AssertionInput({
    required this.trackId,
    required this.field,
    required this.value,
    required this.origin,
    this.confidence = 1.0,
    required this.observedAt,
    this.deviceId,
    this.baseVersion,
    String? assertionId,
  }) : assertionId = assertionId ?? _deterministicId(
          trackId,
          field,
          origin,
          observedAt,
          value,
          deviceId,
        );

  final String trackId;
  final String field;
  final Object? value;
  final String origin;
  final double confidence;
  final int observedAt;
  /// Seudónimo local, nunca dato personal.
  final String? deviceId;
  final int? baseVersion;
  /// Hash determinista para idempotencia de reintentos de jobs.
  final String assertionId;

  String get valueJson => jsonEncode(value);

  static String _deterministicId(
    String trackId,
    String field,
    String origin,
    int observedAt,
    Object? value,
    String? deviceId,
  ) {
    final bytes = utf8.encode(
      '$trackId|$field|$origin|$observedAt|${jsonEncode(value)}|$deviceId',
    );
    return sha256.convert(bytes).toString();
  }

  @override
  String toString() =>
      'AssertionInput($trackId,$field,$origin,$confidence,$assertionId)';
}

class AssertionOutcome {
  const AssertionOutcome({
    required this.assertionId,
    required this.applied,
    this.reason,
    this.suggestion,
    this.previous,
  });

  final String assertionId;
  /// `false` = duplicado o perdedor; la aserción queda en auditoría.
  final bool applied;
  /// `manual_wins`, `higher_priority`, `low_confidence_demoted`,
  /// `version_mismatch` o `duplicate`.
  final String? reason;
  /// `{value, origin, confidence}` cuando la UI debe ofrecer «Aplicar».
  final Map<String, Object?>? suggestion;
  final EffectiveSnapshot? previous;
}

/// Estado vigente antes de una escritura (para la inversión del lote).
class EffectiveSnapshot {
  const EffectiveSnapshot({
    this.assertionId,
    this.valueJson,
    this.origin,
    this.confidence,
  });

  final String? assertionId;
  final String? valueJson;
  final String? origin;
  final double? confidence;
}

class BatchOutcome {
  const BatchOutcome({
    required this.batchId,
    required this.applied,
    required this.skipped,
    required this.undoable,
    this.errors = const <String>[],
  });

  final String batchId;
  final int applied;
  final int skipped;
  final bool undoable;
  final List<String> errors;
}

class UndoOutcome {
  const UndoOutcome({
    required this.batchId,
    required this.restored,
    this.blockedReason,
  });

  final String batchId;
  final int restored;
  final String? blockedReason;
  bool get ok => blockedReason == null;
}

/// Fuentes de sólo lectura del seed. El llamador NUNCA debe pasar el espejo
/// `index.sqlite3` del motor: esta API no lo abre ni lo escribe.
class SeedSources {
  SeedSources({
    required this.stateJson,
    this.prefsLibraryJson,
    this.sidecars = const <String, String>{},
    this.localFiles = const <String, LocalFileInfo>{},
    this.stateJsonPath,
    this.engineDbPath,
  });

  final String stateJson;
  /// Contenido de `juicy_local_library_v1` (puede ser `null`).
  final String? prefsLibraryJson;
  /// `path_rel -> JSON` de `*.info.json` / `*.analysis.json`.
  final Map<String, String> sidecars;
  /// `path_rel ->` hash/tamaño verificados (D-F1-15).
  final Map<String, LocalFileInfo> localFiles;
  final String? stateJsonPath;
  final String? engineDbPath;
}

class LocalFileInfo {
  const LocalFileInfo({
    required this.sha256,
    required this.size,
    this.kind = 'mp3',
    this.status = 'present',
  });

  final String sha256;
  final int size;
  final String kind;
  final String status;
}

class SeedReport {
  const SeedReport({
    required this.counts,
    required this.stateJsonSha256,
    required this.prefsSha256,
    required this.seedMapSize,
    required this.duplicates,
    required this.mode,
  });

  final Map<String, int> counts;
  final String stateJsonSha256;
  final String? prefsSha256;
  final int seedMapSize;
  final int duplicates;
  /// Siempre `'shadow'` sin aprobación humana.
  final String mode;
}

class SearchHit {
  const SearchHit({
    required this.trackId,
    required this.title,
    this.channel,
    required this.score,
    required this.index,
  });

  final String trackId;
  final String title;
  final String? channel;
  final double score;
  /// `unicode61` o `trigram`.
  final String index;
  String get source => 'local';
  DateTime? get fetchedAt => null;
}

class CompletenessRow {
  const CompletenessRow({
    required this.trackId,
    required this.score,
    required this.missingRequired,
    required this.isIncomplete,
    required this.computedAt,
  });

  final String trackId;
  final double score;
  final bool missingRequired;
  final bool isIncomplete;
  final int computedAt;
}

/// Archivo local durable para `ready` / `source.localMissing` (D-F1-15).
class DownloadedInput {
  const DownloadedInput({
    required this.trackId,
    required this.pathRel,
    required this.sha256,
    required this.size,
    this.kind = 'mp3',
    this.status = 'present',
    this.validatedAt,
  });

  final String trackId;
  final String pathRel;
  final String sha256;
  final int size;
  final String kind;
  final String status;
  final int? validatedAt;
}
