import 'dart:io';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

void main() async {
  final yt = YoutubeExplode();
  try {
    final manifest = await yt.videos.streamsClient.getManifest('CoaeRQCfK2Q');
    final audio = manifest.audioOnly.withHighestBitrate();
    final out = '/tmp/local-test.${audio.container.name}';
    final file = File(out);
    final sink = file.openWrite();
    await yt.videos.streamsClient.get(audio).pipe(sink);
    print('OK ${file.path} ${file.lengthSync()} bytes');
  } catch (e) {
    print('ERROR $e');
  } finally { yt.close(); }
}
