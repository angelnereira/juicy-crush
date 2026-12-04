import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_audio.dart';

class MemoryPersistence implements AudioPersistence {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  group('instantánea de reanudación', () {
    test('IDA y vuelta JSON conserva posición, cola y preferencias', () {
      final original = AudioResumeSnapshot(
        trackId: 't-42',
        positionMs: 91234,
        queueIds: const ['t-42', 't-43'],
        repeat: AudioRepeatMode.all,
        shuffle: true,
        speed: 1.25,
        volume: 0.4,
      );
      final restored = AudioResumeSnapshot.fromJson(original.toJson());
      expect(restored.trackId, 't-42');
      expect(restored.positionMs, 91234);
      expect(restored.queueIds, ['t-42', 't-43']);
      expect(restored.repeat, AudioRepeatMode.all);
      expect(restored.shuffle, isTrue);
      expect(restored.speed, 1.25);
      expect(restored.volume, 0.4);
    });

    test('ausencia de datos cae en valores seguros, sin autoplay', () {
      final restored = AudioResumeSnapshot.fromJson(<String, dynamic>{});
      expect(restored.trackId, isNull);
      expect(restored.positionMs, 0);
      expect(restored.queueIds, isEmpty);
      expect(restored.repeat, AudioRepeatMode.off);
      expect(restored.shuffle, isFalse);
      expect(restored.speed, 1.0);
      expect(restored.volume, 1.0);
    });

    test('la persistencia inyectada guarda y lee sin plataforma', () async {
      final store = MemoryPersistence();
      final snapshot = AudioResumeSnapshot(
        trackId: 't-1',
        positionMs: 1500,
        queueIds: const ['t-1'],
      );
      await store.write('juicy_audio_resume_v1', jsonEncode(snapshot.toJson()));
      final raw = await store.read('juicy_audio_resume_v1');
      expect(raw, isNotNull);
      final decoded = AudioResumeSnapshot.fromJson(
        jsonDecode(raw!) as Map<String, dynamic>,
      );
      expect(decoded.trackId, 't-1');
      expect(decoded.positionMs, 1500);
    });
  });
}
