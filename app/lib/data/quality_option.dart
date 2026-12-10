// B-4 (C04/C08) · Contrato tipado de opciones de calidad del catálogo propio.
//
// FR-002 / ADR-00Y: el catálogo es local, opcional y `unknown` por defecto.
// No hay tabla `itag` → resolución/bitrate/codec, no se inventan valores y
// ninguna opción procede de `adaptiveFormats` ni de servicios de terceros
// (`docs/auditoria-v0.1/ADAPTACION_FLUTTER.md` §0.2, §2 B-4/B-9).
library;

/// Procedencia del catálogo del que se declararon las opciones.
///
/// `unknown` = no hay catálogo verificable; es el único estado honesto cuando
/// falta la procedencia (`TrackProvenance.authorization_ref`).
enum QualityCatalog { unknown, local }

/// Una opción declarada por el catálogo local. Todos los campos son opcionales:
/// lo ausente permanece ausente, nunca se rellena con valores por defecto.
class QualityOption {
  const QualityOption({
    this.id,
    this.mimeType,
    this.bitrate,
    this.qualityLabel,
    this.origin,
    this.catalog = QualityCatalog.unknown,
  });

  /// Identificador opaco del catálogo local. No codifica calidad ni codec.
  final String? id;
  final String? mimeType;
  final int? bitrate;
  final String? qualityLabel;
  final String? origin;
  final QualityCatalog catalog;

  /// Opción sin datos: catálogo `unknown`, 0 valores inventados.
  static const unknown = QualityOption();

  bool get isUnknown => catalog == QualityCatalog.unknown;

  /// Etiqueta declarada (o el id opaco); `null` cuando no hay nada declarado.
  String? get label {
    final declared = qualityLabel?.trim();
    if (declared != null && declared.isNotEmpty) return declared;
    final opaque = id?.trim();
    if (opaque != null && opaque.isNotEmpty) return opaque;
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is QualityOption &&
      other.id == id &&
      other.mimeType == mimeType &&
      other.bitrate == bitrate &&
      other.qualityLabel == qualityLabel &&
      other.origin == origin &&
      other.catalog == catalog;

  @override
  int get hashCode =>
      Object.hash(id, mimeType, bitrate, qualityLabel, origin, catalog);
}

/// Política versionada, pura y determinista para listar calidades (C08).
///
/// `deniedIds`/`deniedOrigins` son la denylist: la ausencia de autorización o
/// de catálogo producen lista vacía, sin excepciones ni valores fabricados.
class QualityPolicy {
  const QualityPolicy({
    this.catalog = QualityCatalog.unknown,
    this.deniedIds = const <String>{},
    this.deniedOrigins = const <String>{},
  });

  /// Versión del criterio de ordenación/filtrado (no de los valores: `[unknown]`).
  static const version = 1;

  final QualityCatalog catalog;

  /// Ids y orígenes explícitamente excluidos por el humano.
  final Set<String> deniedIds;
  final Set<String> deniedOrigins;

  /// Fuente autorizada sólo con `TrackProvenance.authorization_ref` no vacío.
  bool isAuthorized(String? authorizationRef) =>
      (authorizationRef ?? '').trim().isNotEmpty;

  bool isDenied(QualityOption option) {
    final id = option.id?.trim() ?? '';
    final origin = option.origin?.trim() ?? '';
    return id.isEmpty ||
        deniedIds.contains(id) ||
        (origin.isNotEmpty && deniedOrigins.contains(origin));
  }

  /// `QualityLister`: sin catálogo, sin autorización o sin opciones ⇒ [].
  /// El resultado no depende del orden de entrada.
  List<QualityOption> list(
    Iterable<QualityOption> candidates, {
    String? authorizationRef,
  }) {
    if (catalog == QualityCatalog.unknown || !isAuthorized(authorizationRef)) {
      return const <QualityOption>[];
    }
    final byId = <String, QualityOption>{};
    for (final option in candidates) {
      if (option.catalog != catalog || isDenied(option)) continue;
      final id = option.id!.trim();
      final current = byId[id];
      // Ante ids repetidos, se conserva la opción que gana el orden canónico:
      // el resultado nunca depende de cuál llegó primero.
      if (current == null || _compare(option, current) < 0) byId[id] = option;
    }
    final result = byId.values.toList()..sort(_compare);
    return List<QualityOption>.unmodifiable(result);
  }

  /// Orden determinista sobre SÓLO campos declarados: bitrate descendente
  /// (ausente al final), etiqueta, mime e id (ausentes al final), origen.
  static int _compare(QualityOption a, QualityOption b) {
    final bitrate = _descending(a.bitrate, b.bitrate);
    if (bitrate != 0) return bitrate;
    for (final value in <int>[
      _text(a.qualityLabel, b.qualityLabel),
      _text(a.mimeType, b.mimeType),
      _text(a.id, b.id),
      _text(a.origin, b.origin),
    ]) {
      if (value != 0) return value;
    }
    return 0;
  }

  static int _descending(int? a, int? b) {
    if (a == b) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return b.compareTo(a);
  }

  static int _text(String? a, String? b) {
    final left = a?.trim() ?? '';
    final right = b?.trim() ?? '';
    if (left.isEmpty && right.isEmpty) return 0;
    if (left.isEmpty) return 1;
    if (right.isEmpty) return -1;
    return left.compareTo(right);
  }
}

/// Puerto explícito de listado (B-4): delega siempre en la política versionada.
class QualityLister {
  const QualityLister(this.policy);

  final QualityPolicy policy;

  List<QualityOption> list(
    Iterable<QualityOption> candidates, {
    String? authorizationRef,
  }) =>
      policy.list(candidates, authorizationRef: authorizationRef);
}
