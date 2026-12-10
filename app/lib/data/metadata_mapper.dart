// C11 (patrón R): modelo de información y mapeo explícito, sin inventar valores.
//
// El productor remoto de `viewCount` se declara `unknown`: las cifras se toman
// del payload que aporta el llamador (biblioteca local / fixture), nunca se
// atribuyen a un servicio de terceros.
library;

class Unmapped {
  const Unmapped(this.field, [this.reason = 'campo ausente']);

  final String field;
  final String reason;

  @override
  String toString() => 'Unmapped($field: $reason)';
}

class MetadataModel {
  const MetadataModel({
    this.title,
    this.channel,
    this.viewCount,
    this.durationMs,
    this.thumbnail,
    this.lyrics,
  });

  final String? title;
  final String? channel;
  final int? viewCount;
  final int? durationMs;
  final String? thumbnail;
  final String? lyrics;

  /// El productor de métricas permanece declarado como desconocido.
  static const String viewCountProducer = 'unknown(producer)';
}

class MetadataMapper {
  const MetadataMapper();

  Object map(Map<String, dynamic> payload) {
    final title = _text(payload['title']);
    if (title == null) return const Unmapped('title');
    final channel = _text(payload['channel'] ?? payload['artist']);
    if (channel == null) return const Unmapped('channel');
    final views = _int(payload['view_count'] ?? payload['viewCount']);
    if (views == null) {
      return const Unmapped('viewCount', 'productor desconocido');
    }
    return MetadataModel(
      title: title,
      channel: channel,
      viewCount: views,
      durationMs: _int(payload['duration_ms'] ?? payload['duration_secs']),
      thumbnail: _text(payload['thumbnail'] ?? payload['artwork']),
      lyrics: _text(payload['lyrics']),
    );
  }

  static String? _text(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static int? _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value == null) return null;
    return int.tryParse(value.toString().trim());
  }
}
