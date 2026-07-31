import 'package:eventpro/features/assistant/domain/play_quote_summary/resolve_quote_public_number.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('resolveQuotePublicNumber', () {
    test('canonical alone', () {
      expect(
        resolveQuotePublicNumber('Mostre um resumo do orçamento ORC-2026-0001'),
        'ORC-2026-0001',
      );
    });

    test('lowercase canonical', () {
      expect(
        resolveQuotePublicNumber('mostre o orçamento orc-2026-0001'),
        'ORC-2026-0001',
      );
    });

    test('spoken spaced with orçamento', () {
      expect(
        resolveQuotePublicNumber('Mostre o orçamento 2026 0001'),
        'ORC-2026-0001',
      );
    });

    test('spoken spaced with orcamento ascii', () {
      expect(
        resolveQuotePublicNumber('ver orcamento 2026 0042'),
        'ORC-2026-0042',
      );
    });

    test('spoken spaced with orc prefix', () {
      expect(resolveQuotePublicNumber('ORC 2026 0001'), 'ORC-2026-0001');
      expect(resolveQuotePublicNumber('orc 2026 0001'), 'ORC-2026-0001');
    });

    test('canonical and spoken same value dedupe', () {
      expect(
        resolveQuotePublicNumber(
          'Compare ORC-2026-0001 com orçamento 2026 0001',
        ),
        'ORC-2026-0001',
      );
    });

    test('two spoken same value dedupe', () {
      expect(
        resolveQuotePublicNumber('orcamento 2026 0001 e ORC 2026 0001'),
        'ORC-2026-0001',
      );
    });

    test('two distinct canonicals → null', () {
      expect(
        resolveQuotePublicNumber('ORC-2026-0001 e ORC-2026-0002'),
        isNull,
      );
    });

    test('two distinct spoken → null', () {
      expect(
        resolveQuotePublicNumber('orçamento 2026 0001 e orçamento 2026 0002'),
        isNull,
      );
    });

    test('canonical + different spoken → null', () {
      expect(
        resolveQuotePublicNumber('ORC-2026-0001 e orçamento 2026 0002'),
        isNull,
      );
    });

    test(
      'orçamento 2026 0001 e 2026 0002 → null (orphan second pair)',
      () {
        expect(
          resolveQuotePublicNumber('orçamento 2026 0001 e 2026 0002'),
          isNull,
        );
      },
    );

    test('bare year-seq without ORC prefix → null', () {
      expect(resolveQuotePublicNumber('texto 2026 0001'), isNull);
      expect(resolveQuotePublicNumber('2026 0001'), isNull);
    });

    test('invalid / exceeded spoken → null', () {
      expect(resolveQuotePublicNumber('ORC 2026 0001 9'), isNull);
      expect(resolveQuotePublicNumber('ORC 2026 00019'), isNull);
      expect(resolveQuotePublicNumber('ORC 2026 00012'), isNull);
      expect(resolveQuotePublicNumber('ORC 2026 0001ABC'), isNull);
      expect(resolveQuotePublicNumber('ORC 2026 0001-9'), isNull);
      expect(resolveQuotePublicNumber('orçamento 26 0001'), isNull);
      expect(resolveQuotePublicNumber('orçamento 2026 001'), isNull);
    });

    test('spoken with sentence punctuation remains valid', () {
      expect(resolveQuotePublicNumber('ORC 2026 0001?'), 'ORC-2026-0001');
      expect(resolveQuotePublicNumber('ORC 2026 0001.'), 'ORC-2026-0001');
      expect(
        resolveQuotePublicNumber('ORC 2026 0001, confirme'),
        'ORC-2026-0001',
      );
    });

    test('invalid hyphenated ORC → null', () {
      expect(resolveQuotePublicNumber('Mostre o orçamento ORC-26-1'), isNull);
      expect(resolveQuotePublicNumber('ORC-2026-00012'), isNull);
      expect(resolveQuotePublicNumber('ORC-2026-001'), isNull);
    });

    test('valid candidate plus invalid sibling → null', () {
      expect(
        resolveQuotePublicNumber('ORC-2026-0001 e ORC-26-1'),
        isNull,
      );
      expect(
        resolveQuotePublicNumber('orçamento 2026 0001 e ORC 2026 0001 9'),
        isNull,
      );
    });

    test('empty / no candidate → null', () {
      expect(resolveQuotePublicNumber(''), isNull);
      expect(resolveQuotePublicNumber('Bom dia'), isNull);
      expect(resolveQuotePublicNumber('Liste os orçamentos'), isNull);
    });

    test('returns only ORC-YYYY-NNNN shape', () {
      final value = resolveQuotePublicNumber('orçamento 2026 0001');
      expect(value, matches(RegExp(r'^ORC-\d{4}-\d{4}$')));
    });
  });

  group('hasRejectedOrAmbiguousQuotePublicNumber', () {
    test('true for invalid ORC attempt', () {
      expect(
        hasRejectedOrAmbiguousQuotePublicNumber('ORC-26-1'),
        isTrue,
      );
    });

    test('true for multiple distinct', () {
      expect(
        hasRejectedOrAmbiguousQuotePublicNumber(
          'ORC-2026-0001 e ORC-2026-0002',
        ),
        isTrue,
      );
    });

    test('true for orphan second pair', () {
      expect(
        hasRejectedOrAmbiguousQuotePublicNumber(
          'orçamento 2026 0001 e 2026 0002',
        ),
        isTrue,
      );
    });

    test('false for single valid', () {
      expect(
        hasRejectedOrAmbiguousQuotePublicNumber('ORC-2026-0001'),
        isFalse,
      );
      expect(
        hasRejectedOrAmbiguousQuotePublicNumber('orçamento 2026 0001'),
        isFalse,
      );
    });

    test('false when no ORC structure', () {
      expect(
        hasRejectedOrAmbiguousQuotePublicNumber('Bom dia'),
        isFalse,
      );
    });
  });
}
