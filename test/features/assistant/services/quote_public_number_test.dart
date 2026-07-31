import 'package:eventpro/features/assistant/domain/play_quote_summary/quote_public_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('extractQuotePublicNumber', () {
    test('extracts uppercase ORC-AAAA-NNNN', () {
      expect(
        extractQuotePublicNumber('Mostre um resumo do orçamento ORC-2026-0001'),
        'ORC-2026-0001',
      );
    });

    test('normalizes lowercase match', () {
      expect(extractQuotePublicNumber('ver orc-2026-0042'), 'ORC-2026-0042');
    });

    test('rejects partial / adjacent alphanumeric matches', () {
      expect(extractQuotePublicNumber('ORC-2026-00012'), isNull);
      expect(extractQuotePublicNumber('XORC-2026-0001'), isNull);
      expect(extractQuotePublicNumber('ORC-2026-0001ABC'), isNull);
      expect(extractQuotePublicNumber('orçamento sem número'), isNull);
      expect(extractQuotePublicNumber('ORC-26-0001'), isNull);
      expect(extractQuotePublicNumber('ORC-2026-001'), isNull);
    });

    test('isCanonicalQuotePublicNumber is exact', () {
      expect(isCanonicalQuotePublicNumber('ORC-2026-0001'), isTrue);
      expect(isCanonicalQuotePublicNumber(' orc-2026-0001 '), isTrue);
      expect(isCanonicalQuotePublicNumber('ORC-2026-00012'), isFalse);
      expect(isCanonicalQuotePublicNumber('prefix ORC-2026-0001'), isFalse);
    });

    test('collectCanonicalQuotePublicNumbers gathers all matches', () {
      expect(
        collectCanonicalQuotePublicNumbers(
          'ORC-2026-0001 e orc-2026-0002 e XORC-2026-0003',
        ),
        ['ORC-2026-0001', 'ORC-2026-0002'],
      );
      expect(collectCanonicalQuotePublicNumbers('sem número'), isEmpty);
    });

    test('collectCanonicalQuotePublicNumberMatches shares extract grammar', () {
      final matches = collectCanonicalQuotePublicNumberMatches(
        'prefix ORC-2026-0001 mid orc-2026-0002',
      );
      expect(matches, hasLength(2));
      expect(matches.map((m) => m.value).toList(), [
        'ORC-2026-0001',
        'ORC-2026-0002',
      ]);
      expect(
        matches.map((m) => m.value).toList(),
        collectCanonicalQuotePublicNumbers(
          'prefix ORC-2026-0001 mid orc-2026-0002',
        ),
      );
      expect(matches.first.start, lessThan(matches.first.end));
    });
  });
}
