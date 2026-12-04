// F2 wave 1 · utilidades de tests (sin secretos, sin archivos del usuario).
library;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:juicy_crush_app/data/db/database.dart';

LocalDatabase makeDb() => LocalDatabase(NativeDatabase.memory());

Future<void> insertTrack(
  LocalDatabase db,
  String trackId, {
  String title = 'Track',
  String? channel,
  int? durationMs,
}) async {
  await db.into(db.tracks).insert(
        TracksCompanion.insert(
          trackId: trackId,
          title: title,
          channel: Value(channel),
          durationMs: Value(durationMs),
          createdAt: 1,
          updatedAt: 1,
        ),
      );
}

Future<void> insertSource(
  LocalDatabase db,
  String trackId, {
  String kind = 'youtube',
  String? nativeId,
  String? pathRel,
}) async {
  final native = nativeId ?? trackId;
  await db.into(db.sourceRef).insert(
        SourceRefCompanion.insert(
          sourceId: 'src:$kind:$native',
          trackId: trackId,
          kind: kind,
          nativeId: native,
          pathRel: Value(pathRel),
          observedAt: 1,
        ),
      );
}

String stateFixture() => '''
{
  "playlists": [
    {
      "id": "pl1",
      "url": "https://www.youtube.com/playlist?list=pl1",
      "title": "Café Vertigo",
      "updated_at": 100,
      "tracks": [
        {
          "id": "t1",
          "title": "Café Vertigo",
          "url": "https://www.youtube.com/watch?v=vid1",
          "channel": "Canal Uno",
          "duration_secs": 180,
          "bpm": 126.0,
          "musical_key": "Am",
          "notes": "nota manual",
          "auto_tags": ["chill"]
        },
        {
          "id": "t2",
          "title": "Otra canción",
          "url": "https://www.youtube.com/watch?v=vid2",
          "channel": "Canal Dos",
          "duration_secs": 200,
          "bpm": 120.0
        }
      ]
    }
  ]
}
''';

String prefsFixture() => '''
{
  "playlists": [
    {
      "id": "local1",
      "title": "Local",
      "tracks": [
        {"id": "t3", "title": "MP3 local", "url": "file://music/t3.mp3"}
      ]
    }
  ]
}
''';
