class Track {
  final int index;
  final String id;
  final String title;
  final String url;
  final String? channel;
  final int? durationSecs;

  Track({
    required this.index,
    required this.id,
    required this.title,
    required this.url,
    this.channel,
    this.durationSecs,
  });

  factory Track.fromJson(Map<String, dynamic> json) => Track(
        index: json['index'] is int ? json['index'] : 0,
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? 'Sin título',
        url: json['url']?.toString() ?? '',
        channel: json['channel']?.toString(),
        durationSecs: json['duration_secs'] is int ? json['duration_secs'] : null,
      );

  String get duration {
    final s = durationSecs;
    if (s == null) return '--:--';
    final m = s ~/ 60;
    final sec = s % 60;
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }
}

class TrackList {
  final String? title;
  final String kind;
  final List<Track> tracks;

  TrackList({this.title, required this.kind, required this.tracks});

  factory TrackList.fromJson(Map<String, dynamic> json) => TrackList(
        title: json['title']?.toString(),
        kind: json['kind']?.toString() ?? 'unknown',
        tracks: (json['tracks'] as List? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(Track.fromJson)
            .toList(),
      );
}

class ProgressLine {
  final String status;
  final String title;
  final int index;
  final int total;
  final String? message;

  ProgressLine({
    required this.status,
    required this.title,
    required this.index,
    required this.total,
    this.message,
  });

  factory ProgressLine.fromEvent(Map<String, dynamic> event) => ProgressLine(
        status: event['event']?.toString() ?? event['status']?.toString() ?? '',
        title: event['title']?.toString() ?? '',
        index: event['index'] is int ? event['index'] : 0,
        total: event['total'] is int ? event['total'] : 0,
        message: event['message']?.toString(),
      );

  String get icon => switch (status) {
        'ok' => '✓',
        'failed' => '✗',
        'skipped' => '–',
        'retrying' => '↻',
        _ => '•',
      };
}

class RemoteFile {
  final String path;
  final int size;

  RemoteFile({required this.path, required this.size});

  String get sizeLabel {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(0)} KB';
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
