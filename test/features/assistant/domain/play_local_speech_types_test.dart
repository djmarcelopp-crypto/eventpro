import 'dart:async';

import 'package:eventpro/features/assistant/domain/play_local_speech/play_local_speech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlayLocalSpeech types', () {
    test('sanitize strips controls, collapses space, truncates scalars', () {
      final dirty = 'Olá\u0000\u0007  mundo\n\tPLAY';
      final cleaned = sanitizeSpeechText(dirty);
      expect(cleaned.text, 'Olá mundo PLAY');
      expect(cleaned.truncated, isFalse);

      final long = List.filled(
        PlayLocalSpeechLimits.maxFinalScalars + 50,
        'á',
      ).join();
      final truncated = sanitizeSpeechText(long);
      expect(
        truncated.text.runes.length,
        PlayLocalSpeechLimits.maxFinalScalars,
      );
      expect(truncated.truncated, isTrue);
    });

    test('composer anchor digest is stable; expanded uses extent', () {
      const text = 'abc def';
      final a = PlayLocalSpeechComposerAnchor.capture(
        sessionId: 's1',
        text: text,
        baseOffset: 0,
        extentOffset: 3,
      );
      expect(a.hasExpandedSelection, isTrue);
      expect(a.extentOffset, 3);
      expect(a.textDigest, PlayLocalSpeechComposerAnchor.digestOf(text));

      final collapsed = PlayLocalSpeechComposerAnchor.capture(
        sessionId: 's1',
        text: text,
        baseOffset: 4,
        extentOffset: 4,
      );
      expect(collapsed.hasExpandedSelection, isFalse);
      expect(collapsed.cursorOffset, 4);
    });

    test('resolveSpeechInsertionOffset keeps cursor when unchanged', () {
      const text = 'hello world';
      final anchor = PlayLocalSpeechComposerAnchor.capture(
        sessionId: 's1',
        text: text,
        baseOffset: 5,
        extentOffset: 5,
      );
      expect(
        resolveSpeechInsertionOffset(
          anchor: anchor,
          currentText: text,
          currentCursor: 5,
        ),
        5,
      );
    });

    test(
      'resolveSpeechInsertionOffset follows live cursor when text changed',
      () {
        final anchor = PlayLocalSpeechComposerAnchor.capture(
          sessionId: 's1',
          text: 'old',
          baseOffset: 1,
          extentOffset: 1,
        );
        expect(
          resolveSpeechInsertionOffset(
            anchor: anchor,
            currentText: 'brand new text',
            currentCursor: 6,
          ),
          6,
        );
      },
    );

    test('expanded selection inserts at extent without replacing', () {
      const text = 'aaaa bbbb';
      final anchor = PlayLocalSpeechComposerAnchor.capture(
        sessionId: 's1',
        text: text,
        baseOffset: 0,
        extentOffset: 4,
      );
      final offset = resolveSpeechInsertionOffset(
        anchor: anchor,
        currentText: text,
        currentCursor: 0,
      );
      expect(offset, 4);
      final next = applySpeechInsertion(
        original: text,
        offset: offset,
        insert: 'X',
      );
      expect(next.text, 'aaaa X bbbb');
      expect(next.caretOffset, 'aaaa X'.length);
    });

    test('applySpeechInsertion never wipes existing text', () {
      final next = applySpeechInsertion(
        original: 'prefix suffix',
        offset: 7,
        insert: 'MID',
      );
      expect(next.text, 'prefix MID suffix');
      expect(next.text.contains('prefix'), isTrue);
      expect(next.text.contains('suffix'), isTrue);
    });

    test('applySpeechInsertion returns caret including join spaces', () {
      final mid = applySpeechInsertion(
        original: 'ab cd',
        offset: 2,
        insert: 'XY',
      );
      expect(mid.text, 'ab XY cd');
      expect(mid.caretOffset, 'ab XY'.length);

      final end = applySpeechInsertion(
        original: 'hello',
        offset: 5,
        insert: 'world',
      );
      expect(end.text, 'hello world');
      expect(end.caretOffset, 'hello world'.length);

      final alreadySpaced = applySpeechInsertion(
        original: 'hello ',
        offset: 6,
        insert: 'there',
      );
      expect(alreadySpaced.text, 'hello there');
      expect(alreadySpaced.caretOffset, 'hello there'.length);
    });

    test('event terminal classification', () {
      expect(
        const PlayLocalSpeechEvent(
          sessionId: 's',
          type: PlayLocalSpeechEventType.partial,
        ).isTerminal,
        isFalse,
      );
      expect(
        const PlayLocalSpeechEvent(
          sessionId: 's',
          type: PlayLocalSpeechEventType.finalResult,
          text: 'ok',
        ).isTerminal,
        isTrue,
      );
    });

    test('unsupported port is fail-closed', () async {
      final port = UnsupportedPlayLocalSpeechPort();
      expect(port.isPlatformSupported, isFalse);
      final probe = await port.probe();
      expect(probe.supported, isFalse);
      expect(probe.supportsOnDeviceRecognition, isFalse);
      expect(
        () => port.start(sessionId: 'x'),
        throwsA(isA<PlayLocalSpeechUnsupportedPlatformException>()),
      );
      await port.disposeSession();
    });

    test('sanitize and apply never print transcript', () {
      final lines = <String>[];
      runZoned(
        () {
          sanitizeSpeechText('segredo confidencial\u0000');
          applySpeechInsertion(
            original: 'a',
            offset: 1,
            insert: 'transcript secreta',
          );
        },
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => lines.add(line),
        ),
      );
      expect(lines, isEmpty);
    });
  });
}
