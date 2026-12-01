import 'package:youtube_explode_dart/youtube_explode_dart.dart';

void main() async {
  final yt = YoutubeExplode();
  try {
    final list = await yt.search.search('dancehall mix');
    final results = list.take(3).toList();
    for (final v in results) {
      print('VIDEO ${v.id} | ${v.title} | ${v.duration}');
    }
    if (results.isNotEmpty) {
      final manifest = await yt.videos.streamsClient.getManifest(results.first.id);
      final audio = manifest.audioOnly.withHighestBitrate();
      print('AUDIO ${audio.container.name} ${audio.bitrate} ${audio.size}');
    }
  } catch (e) {
    print('ERROR $e');
  } finally {
    yt.close();
  }
}
