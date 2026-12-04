import 'package:flutter_test/flutter_test.dart';
import 'package:juicy_crush_app/local_audio.dart';

void main() {
  const duration = Duration(seconds: 200);

  group('anclas sobre duración decodificada', () {
    test('outro arranca 8 s antes y el intro termina 4 s después', () {
      final outro = TransitionAnchors.outroStart(const Duration(seconds: 120));
      final intro = TransitionAnchors.introEnd(const Duration(seconds: 10));
      expect(outro, const Duration(seconds: 112));
      expect(intro, const Duration(seconds: 14));
    });

    test('un intro/outro corto se clamping a cero', () {
      expect(
        TransitionAnchors.outroStart(const Duration(seconds: 3)),
        Duration.zero,
      );
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.outro,
          duration: const Duration(seconds: 2),
        ),
        Duration.zero,
      );
    });

    test('30 % y 60 % caen en la posición correcta', () {
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.pct30,
          duration: duration,
        ),
        const Duration(seconds: 60),
      );
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.pct60,
          duration: duration,
        ),
        const Duration(seconds: 120),
      );
    });

    test('los saltos nunca salen de [0, duración]', () {
      expect(
        TransitionAnchors.fraction(duration, 1.5),
        duration,
      );
      expect(
        TransitionAnchors.fraction(duration, -0.2),
        Duration.zero,
      );
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.intro,
          duration: const Duration(seconds: 5),
          intro: const Duration(seconds: 90),
        ),
        const Duration(seconds: 5),
      );
    });

    test('cues A–D usan el slot correcto y desconocido es cero', () {
      final cues = <Duration>[
        const Duration(seconds: 12),
        const Duration(seconds: 45),
        const Duration(seconds: 90),
        const Duration(seconds: 150),
      ];
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.cueA,
          duration: duration,
          cues: cues,
        ),
        const Duration(seconds: 12),
      );
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.cueD,
          duration: duration,
          cues: cues,
        ),
        const Duration(seconds: 150),
      );
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.cueC,
          duration: duration,
          cues: const <Duration>[],
        ),
        Duration.zero,
      );
    });

    test('outro por defecto usa el último cue', () {
      expect(
        TransitionAnchors.resolve(
          kind: AnchorKind.outro,
          duration: duration,
          cues: const [
            Duration(seconds: 10),
            Duration(seconds: 170),
          ],
        ),
        const Duration(seconds: 170),
      );
    });
  });

  group('normalización de nombres', () {
    test('ignora mayúsculas, acentos y puntuación', () {
      expect(normalizeAudioTitle('  ÁÉÍ-ÓÚ ñame!  '), 'aei ou name');
      expect(normalizeAudioTitle('Mi_Canción (Remix)'), 'mi cancion remix');
    });

    test('el nombre de caché es seguro y estable', () {
      expect(juicyAudioFileName('a/b:c'), 'a_b_c.mp3');
      expect(juicyAudioFileName('abc-123'), 'abc-123.mp3');
    });
  });
}
