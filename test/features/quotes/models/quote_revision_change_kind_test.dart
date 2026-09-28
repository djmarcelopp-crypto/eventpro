import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/quotes/models/quote_revision_change.dart';

void main() {
  group('QuoteRevisionChangeKind', () {
    test('event_data_changed é o storageName do novo kind', () {
      expect(
        QuoteRevisionChangeKind.eventDataChanged.storageName,
        'event_data_changed',
      );
    });

    test('todos os kinds fazem round-trip por storageName', () {
      for (final kind in QuoteRevisionChangeKind.values) {
        expect(
          QuoteRevisionChangeKind.fromStorageName(kind.storageName),
          kind,
          reason: '${kind.name} precisa sobreviver à persistência',
        );
      }
    });

    test('storageNames são únicos', () {
      final names = QuoteRevisionChangeKind.values
          .map((kind) => kind.storageName)
          .toList();
      expect(names.toSet(), hasLength(names.length));
    });

    test('kind desconhecido continua caindo em other, sem quebrar a leitura',
        () {
      expect(
        QuoteRevisionChangeKind.fromStorageName('kind_de_versao_futura'),
        QuoteRevisionChangeKind.other,
      );
    });
  });
}
