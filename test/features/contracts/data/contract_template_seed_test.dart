import 'package:eventpro/features/contracts/data/contract_clause_library_seed.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';
import 'package:eventpro/features/contracts/models/contract_template_category.dart';
import 'package:eventpro/features/contracts/utils/contract_template_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_contract_clause_library_repository.dart';
import '../fakes/fake_contract_repository.dart';
import '../fakes/fake_contract_template_repository.dart';

void main() {
  group('ContractTemplateSeed', () {
    late FakeContractTemplateRepository templateRepository;
    late FakeContractRepository contractRepository;
    late FakeContractClauseLibraryRepository libraryRepository;
    late ContractTemplateService service;
    final now = DateTime(2026, 7, 17, 12);

    setUp(() {
      templateRepository = FakeContractTemplateRepository();
      contractRepository = FakeContractRepository();
      libraryRepository = FakeContractClauseLibraryRepository(
        initialItems: [
          for (final seed in ContractClauseLibrarySeed.items)
            ContractClauseLibraryItem(
              id: seed.id,
              title: seed.title,
              summary: seed.summary,
              content: seed.content,
              applicability: seed.applicability,
              active: true,
              position: seed.position,
              createdAt: now,
              updatedAt: now,
            ),
        ],
      );
      service = ContractTemplateService(
        templateRepository: templateRepository,
        contractRepository: contractRepository,
        libraryRepository: libraryRepository,
        clock: () => now,
      );
    });

    test('seed creates exactly the 6 official models', () async {
      await service.seedIfMissing();

      final templates = await templateRepository.listAll();
      expect(templates, hasLength(6));

      final names = templates.map((t) => t.name).toSet();
      expect(
        names,
        containsAll([
          'Prestação de Serviços — Geral',
          'Casamento',
          'Aniversário / 15 Anos',
          'Evento Corporativo',
          'Show / Produção de Evento',
          'Formatura',
        ]),
      );
    });

    test('seed is idempotent and never duplicates on repeated calls', () async {
      await service.seedIfMissing();
      await service.seedIfMissing();
      await service.seedIfMissing();

      expect(await templateRepository.listAll(), hasLength(6));
    });

    test('seed honors official sort order and category', () async {
      await service.seedIfMissing();

      final templates = [...await templateRepository.listAll()]
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      expect(templates.map((t) => t.name).toList(), [
        'Prestação de Serviços — Geral',
        'Casamento',
        'Aniversário / 15 Anos',
        'Evento Corporativo',
        'Show / Produção de Evento',
        'Formatura',
      ]);
      expect(templates[0].category, ContractTemplateCategory.geral);
      expect(templates[1].category, ContractTemplateCategory.casamento);
      expect(templates[2].category, ContractTemplateCategory.quinzeAnos);
      expect(templates[3].category, ContractTemplateCategory.corporativo);
      expect(templates[4].category, ContractTemplateCategory.show);
      expect(templates[5].category, ContractTemplateCategory.formatura);
    });

    test('seed composition resolves only existing library clauses', () async {
      await service.seedIfMissing();

      final templates = await templateRepository.listAll();
      final library = await libraryRepository.listAll();
      final libraryIds = {for (final item in library) item.id};

      for (final template in templates) {
        expect(template.clauses, isNotEmpty);
        expect(
          template.clauses.map((c) => c.libraryClauseId).toSet().length,
          template.clauses.length,
          reason: '${template.name} não deve repetir cláusula',
        );
        for (final clause in template.clauses) {
          expect(libraryIds, contains(clause.libraryClauseId));
          expect(clause.position, greaterThanOrEqualTo(1));
        }
        // Posições contíguas começando em 1.
        final positions = template.clauses.map((c) => c.position).toList()
          ..sort();
        expect(positions, [
          for (var i = 1; i <= template.clauses.length; i++) i,
        ]);
      }
    });

    test('seed marks only USO DE IMAGEM (cláusula 14) as optional', () async {
      await service.seedIfMissing();

      final templates = await templateRepository.listAll();
      for (final template in templates) {
        for (final clause in template.clauses) {
          final optional = clause.libraryClauseId == 'seed-clause-14';
          expect(
            clause.isMandatory,
            isNot(optional),
            reason:
                '${template.name}: cláusula ${clause.libraryClauseId} '
                'deveria ser ${optional ? 'opcional' : 'obrigatória'}',
          );
        }
      }

      // Cláusula 14 presente apenas em Casamento, 15 Anos e Formatura.
      final casamento = templates.firstWhere(
        (t) => t.category == ContractTemplateCategory.casamento,
      );
      expect(
        casamento.clauses
            .firstWhere((c) => c.libraryClauseId == 'seed-clause-14')
            .isMandatory,
        isFalse,
      );
    });

    test(
      'seedIfMissing realigns clause 14 to optional in existing templates',
      () async {
        await service.seedIfMissing();

        // Simula um modelo antigo com cláusula 14 obrigatória.
        final casamento = await templateRepository.findById(
          'seed-template-casamento',
        );
        final before = casamento!.clauses.firstWhere(
          (c) => c.libraryClauseId == 'seed-clause-14',
        );
        expect(before.isMandatory, isFalse);

        final reverted = casamento.copyWith(
          clauses: [
            for (final clause in casamento.clauses)
              clause.libraryClauseId == 'seed-clause-14'
                  ? clause.copyWith(isMandatory: true)
                  : clause,
          ],
        );
        await templateRepository.update(reverted);

        await service.seedIfMissing();

        final after = (await templateRepository.findById(
          'seed-template-casamento',
        ))!.clauses.firstWhere((c) => c.libraryClauseId == 'seed-clause-14');
        expect(after.isMandatory, isFalse);
      },
    );

    test(
      'seed defines composition/order and never duplicates clause text',
      () async {
        await service.seedIfMissing();

        final templates = await templateRepository.listAll();
        final library = await libraryRepository.listAll();
        final byId = {for (final item in library) item.id: item};

        // O modelo NÃO carrega texto — apenas referências à biblioteca.
        for (final template in templates) {
          for (final clause in template.clauses) {
            expect(byId[clause.libraryClauseId], isNotNull);
          }
        }

        // Geral segue a composição oficial (14 cláusulas, sem Montagem/Imagem).
        final geral = templates.firstWhere(
          (t) => t.category == ContractTemplateCategory.geral,
        );
        expect(geral.clauses, hasLength(14));
        expect(
          geral.clauses.map((c) => byId[c.libraryClauseId]!.title).toList(),
          [
            'OBJETO DO CONTRATO',
            'SERVIÇOS CONTRATADOS',
            'VALOR E CONDIÇÕES DE PAGAMENTO',
            'PRAZO E VALIDADE',
            'RESPONSABILIDADES DA CONTRATADA',
            'RESPONSABILIDADES DO CONTRATANTE',
            'ALTERAÇÕES NO EVENTO',
            'CANCELAMENTO E RESCISÃO',
            'ATRASOS OU INADIMPLÊNCIA',
            'DANOS A EQUIPAMENTOS',
            'INFRAESTRUTURA E ACESSO AO LOCAL',
            'FORÇA MAIOR',
            'DISPOSIÇÕES GERAIS',
            'FORO',
          ],
        );
      },
    );

    test('seed never creates templates when library has no clauses', () async {
      libraryRepository = FakeContractClauseLibraryRepository();
      service = ContractTemplateService(
        templateRepository: templateRepository,
        contractRepository: contractRepository,
        libraryRepository: libraryRepository,
        clock: () => now,
      );

      await service.seedIfMissing();

      final templates = await templateRepository.listAll();
      expect(templates, hasLength(6));
      for (final template in templates) {
        expect(template.clauses, isEmpty);
      }
    });

    test('seeded templates can be listed through repository ordered', () async {
      await service.seedIfMissing();

      final ordered = await templateRepository.listAll();
      for (var i = 1; i < ordered.length; i++) {
        expect(ordered[i - 1].sortOrder <= ordered[i].sortOrder, isTrue);
      }
    });
  });
}
