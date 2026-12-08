// FR-002 · Procedencia y derechos de la copia local (lote 4).
//
// Regla: "unknown" sin licencia NO autoriza nada. Esta tabla es un registro,
// no un permiso: la política de adquisición en Rust sigue siendo
// deny-by-default (src/acquisition.rs).
library;

import 'package:drift/drift.dart';

import 'db/database.dart';

class TrackProvenanceInfo {
  const TrackProvenanceInfo({
    required this.trackId,
    this.originKind = 'unknown',
    this.license,
    this.authorizationRef,
    this.acquiredAt,
  });

  final String trackId;
  final String originKind;
  final String? license;
  final String? authorizationRef;
  final int? acquiredAt;

  /// Verdadero sólo cuando hay una declaración explícita de origen y licencia.
  bool get isDeclared =>
      originKind.isNotEmpty &&
      originKind != 'unknown' &&
      (license != null && license!.trim().isNotEmpty);

  static const unknown = TrackProvenanceInfo(trackId: '', originKind: 'unknown');
}

class TrackProvenanceApi {
  const TrackProvenanceApi(this.db);

  final LocalDatabase db;

  Future<void> put(
    String trackId, {
    required String originKind,
    String? license,
    String? authorizationRef,
    int? acquiredAt,
  }) async {
    await db.into(db.trackProvenance).insert(
          TrackProvenanceCompanion.insert(
            trackId: trackId,
            originKind: originKind,
            license: Value(license),
            authorizationRef: Value(authorizationRef),
            acquiredAt: Value(acquiredAt),
          ),
          mode: InsertMode.insertOrReplace,
        );
  }

  Future<TrackProvenanceInfo> read(String trackId) async {
    final row = await (db.select(db.trackProvenance)
          ..where((p) => p.trackId.equals(trackId)))
        .getSingleOrNull();
    if (row == null) {
      return TrackProvenanceInfo(trackId: trackId);
    }
    return TrackProvenanceInfo(
      trackId: row.trackId,
      originKind: row.originKind,
      license: row.license,
      authorizationRef: row.authorizationRef,
      acquiredAt: row.acquiredAt,
    );
  }
}
