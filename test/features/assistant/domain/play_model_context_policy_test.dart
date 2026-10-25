/// C5.3 / OMO-1 — allowlist de contexto do modelo.
///
/// A policy é a fonte única do que pode chegar ao LLM. OMO-1 ampliou o módulo
/// `quote` com o detalhamento monetário e os itens com preço: sem isso o modelo
/// só via o total final e concluía que os itens deveriam somá-lo, o que impedia
/// reproduzir um orçamento com desconto. Nenhum dado pessoal entrou junto.
library;

import 'package:eventpro/features/assistant/domain/play_model_context/play_model_context_policy.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OMO-1 allowlist de orçamento', () {
    final quote = PlayModelContextPolicy.attributesFor(PlayModule.quote);

    test('expõe a composição do total', () {
      expect(
        quote,
        containsAll(<String>[
          'subtotalCents',
          'subtotalBRL',
          'discountCents',
          'discountBRL',
          'freightCents',
          'freightBRL',
          'itemsSubtotalCents',
          'totalCents',
        ]),
      );
    });

    test('expõe os itens com preço', () {
      expect(
        quote,
        containsAll(<String>[
          'itemsCount',
          'itemsSummary',
          'itemsTruncated',
        ]),
      );
    });

    test('não reabre nenhum dado pessoal', () {
      const pii = <String>{
        'document',
        'documentDigits',
        'phone',
        'phoneDigits',
        'whatsApp',
        'whatsAppDigits',
        'email',
        'localAddress',
        'internalAddress',
        'notes',
        'internalNotes',
      };
      expect(quote.intersection(pii), isEmpty);
    });

    test('não vaza identificadores internos', () {
      expect(quote, isNot(contains('id')));
      expect(quote, isNot(contains('catalogItemId')));
    });
  });
}
