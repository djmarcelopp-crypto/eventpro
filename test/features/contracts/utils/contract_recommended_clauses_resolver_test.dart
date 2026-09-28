import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/models/contract_template.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/models/contract_template_clause.dart';
import 'package:eventpro/features/contracts/utils/contract_recommended_clauses_resolver.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_contract_clause_library_repository.dart';
import '../fakes/fake_contract_template_repository.dart';

void main() {
  final now = DateTime(2026, 7, 17, 12);

  group('ContractRecommendedClausesResolver', () {
    late FakeContractTemplateRepository templateRepository;
    late FakeContractClauseLibraryRepository libraryRepository;
    late ContractRecommendedClausesResolver resolver;

    Quote buildQuote({String? eventType}) {
      return Quote(
        id: 'quote-1',
        number: 'ORC-2026-0001',
        status: QuoteStatus.approved,
        clientSnapshot: const QuoteClientSnapshot(
          sourceClientId: 'c1',
          type: QuoteClientType.individual,
          displayName: 'Cliente',
        ),
        eventSnapshot: QuoteEventSnapshot(name: 'Evento', type: eventType),
        items: const [],
        subtotalCents: 0,
        discountCents: 0,
        freightCents: 0,
        totalCents: 0,
        statusHistory: [
          QuoteStatusHistoryEntry(
            previousStatus: null,
            newStatus: QuoteStatus.approved,
            changedAt: now,
          ),
        ],
        createdAt: now,
        updatedAt: now,
        approvedAt: now,
      );
    }

    Contract buildContract({String? templateId, String? quoteId = 'quote-1'}) {
      return Contract(
        id: 'ctr-1',
        quoteId: quoteId!,
        templateId: templateId,
        contractNumber: 'CTR-2026-0001',
        status: ContractStatus.draft,
        createdAt: now,
        updatedAt: now,
      );
    }

    ContractClauseLibraryItem libraryItem(
      String id,
      String title,
      int position, {
      ContractClauseApplicability applicability =
          ContractClauseApplicability.todos,
      bool active = true,
    }) {
      return ContractClauseLibraryItem(
        id: id,
        title: title,
        content: 'Conteúdo de $title.',
        applicability: applicability,
        active: active,
        position: position,
        createdAt: now,
        updatedAt: now,
      );
    }

    ContractTemplateClause refClause(
      String templateId,
      String libraryId,
      int position,
    ) {
      return ContractTemplateClause(
        templateId: templateId,
        libraryClauseId: libraryId,
        position: position,
        isMandatory: true,
        createdAt: now,
        updatedAt: now,
      );
    }

    setUp(() {
      templateRepository = FakeContractTemplateRepository();
      libraryRepository = FakeContractClauseLibraryRepository();
      resolver = ContractRecommendedClausesResolver(
        templateRepository: templateRepository,
        libraryRepository: libraryRepository,
      );
    });

    test('respeita a composição do modelo quando templateId existe', () async {
      await libraryRepository.insert(libraryItem('lib-1', 'Objeto', 1));
      await libraryRepository.insert(libraryItem('lib-2', 'Valor', 2));
      await libraryRepository.insert(libraryItem('lib-3', 'Foro', 3));
      await templateRepository.insert(
        ContractTemplate(
          id: 'tpl-1',
          name: 'Casamento',
          category: ContractTemplateCategory.casamento,
          active: true,
          clauses: [
            refClause('tpl-1', 'lib-3', 1),
            refClause('tpl-1', 'lib-1', 2),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final sources = await resolver.resolve(
        contract: buildContract(templateId: 'tpl-1'),
        quote: buildQuote(eventType: 'Casamento'),
      );

      expect(sources.map((s) => s.libraryId).toList(), ['lib-3', 'lib-1']);
      expect(sources.first.title, 'Foro');
    });

    test('sem modelo usa o modelo ATIVO da categoria do evento', () async {
      await libraryRepository.insert(libraryItem('lib-1', 'Objeto', 1));
      await libraryRepository.insert(libraryItem('lib-2', 'Valor', 2));
      await templateRepository.insert(
        ContractTemplate(
          id: 'tpl-casamento',
          name: 'Casamento',
          category: ContractTemplateCategory.casamento,
          active: true,
          clauses: [refClause('tpl-casamento', 'lib-2', 1)],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final sources = await resolver.resolve(
        contract: buildContract(),
        quote: buildQuote(eventType: 'Casamento'),
      );

      expect(sources.single.libraryId, 'lib-2');
    });

    test(
      'sem modelo e sem template da categoria usa biblioteca Todos',
      () async {
        await libraryRepository.insert(libraryItem('lib-1', 'Objeto', 1));
        await libraryRepository.insert(libraryItem('lib-2', 'Valor', 2));
        await libraryRepository.insert(
          libraryItem(
            'lib-3',
            'Fotografia',
            3,
            applicability: ContractClauseApplicability.casamento,
          ),
        );
        await libraryRepository.insert(
          libraryItem('lib-4', 'Inativa', 4, active: false),
        );

        final sources = await resolver.resolve(
          contract: buildContract(),
          quote: buildQuote(eventType: 'sem categoria conhecida'),
        );

        // Somente ativas com aplicabilidade "Todos".
        expect(sources.map((s) => s.libraryId).toList(), ['lib-1', 'lib-2']);
      },
    );

    test('sem modelo usa biblioteca Todos + da categoria, em ordem', () async {
      await libraryRepository.insert(libraryItem('lib-1', 'Objeto', 1));
      await libraryRepository.insert(
        libraryItem(
          'lib-2',
          'Imagem',
          2,
          applicability: ContractClauseApplicability.casamento,
        ),
      );

      final sources = await resolver.resolve(
        contract: buildContract(),
        quote: buildQuote(eventType: 'Casamento'),
      );

      expect(sources.map((s) => s.libraryId).toList(), ['lib-1', 'lib-2']);
    });

    test('categoryForEventType mapeia textos livres com flexibilidade', () {
      expect(
        ContractRecommendedClausesResolver.categoryForEventType(
          'Cerimônia de Casamento',
        ),
        ContractTemplateCategory.casamento,
      );
      expect(
        ContractRecommendedClausesResolver.categoryForEventType('15 anos'),
        ContractTemplateCategory.quinzeAnos,
      );
      expect(
        ContractRecommendedClausesResolver.categoryForEventType(
          'Evento corporativo',
        ),
        ContractTemplateCategory.corporativo,
      );
      expect(
        ContractRecommendedClausesResolver.categoryForEventType(
          'Show de música',
        ),
        ContractTemplateCategory.show,
      );
      expect(
        ContractRecommendedClausesResolver.categoryForEventType('Formatura'),
        ContractTemplateCategory.formatura,
      );
      expect(
        ContractRecommendedClausesResolver.categoryForEventType('Aniversário'),
        ContractTemplateCategory.geral,
      );
      expect(
        ContractRecommendedClausesResolver.categoryForEventType(null),
        ContractTemplateCategory.geral,
      );
    });
  });
}
