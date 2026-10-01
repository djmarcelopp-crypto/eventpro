import 'package:eventpro/features/assistant/domain/play_contract_summary/play_contract_summary.dart';
import 'package:eventpro/features/assistant/models/assistant_module_data_source.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/contracts/assistant/contracts_play_contract_summary_adapter.dart';
import 'package:eventpro/features/contracts/data/repositories/contract_repository.dart';
import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_contract_repository.dart';

void main() {
  group('ContractsPlayContractSummaryAdapter', () {
    final now = DateTime.utc(2026, 7, 30, 12);
    late FakeContractRepository repository;
    late ContractsPlayContractSummaryAdapter adapter;

    AssistantCapabilities caps({bool execute = true}) =>
        AssistantCapabilities(canExecuteStructuredContractRead: execute);

    Contract build({
      String id = 'c-1',
      String number = 'CTR-2026-0001',
      String quoteId = 'q-1',
      ContractStatus status = ContractStatus.signed,
      DateTime? signedAt,
      DateTime? expiresAt,
    }) {
      return Contract(
        id: id,
        quoteId: quoteId,
        contractNumber: number,
        status: status,
        createdAt: DateTime.utc(2026, 1, 10),
        updatedAt: DateTime.utc(2026, 1, 11),
        signedAt: signedAt ?? DateTime.utc(2026, 2, 20),
        expiresAt: expiresAt ?? DateTime.utc(2026, 12, 31),
        filePath: '/private/var/$id.pdf',
      );
    }

    void wire({String? quoteNumber = 'ORC-2026-0012'}) {
      adapter = ContractsPlayContractSummaryAdapter(
        repository: repository,
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
        quoteNumberResolver: (_) async => quoteNumber,
      );
    }

    setUp(() {
      repository = FakeContractRepository(initialContracts: [build()]);
      wire();
    });

    test('capability desligada não consulta nada', () async {
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'CTR-2026-0001',
        capabilities: caps(execute: false),
      );

      expect(result, isA<PlayContractSummaryCapabilityDisabled>());
    });

    test('número fora do padrão é recusado antes de tocar o ERP', () async {
      for (final raw in const ['CTR-26-1', 'ORC-2026-0001', 'contrato']) {
        final result = await adapter.lookupByPublicNumber(
          publicNumber: raw,
          capabilities: caps(),
        );
        expect(result, isA<PlayContractSummaryInvalidNumber>(), reason: raw);
      }
    });

    test('contrato inexistente devolve notFound', () async {
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'CTR-2026-9999',
        capabilities: caps(),
      );

      expect(result, isA<PlayContractSummaryNotFound>());
      expect(
        (result as PlayContractSummaryNotFound).publicNumber,
        'CTR-2026-9999',
      );
    });

    test('found projeta só campos allowlistados', () async {
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'ctr-2026-0001',
        capabilities: caps(),
      );

      expect(result, isA<PlayContractSummaryFound>());
      final projection = (result as PlayContractSummaryFound).projection;
      expect(projection.publicNumber, 'CTR-2026-0001');
      expect(projection.statusLabelPt, 'Assinado');
      expect(projection.quoteNumber, 'ORC-2026-0012');
      expect(projection.createdAt, DateTime(2026, 1, 10));
      expect(projection.signedAt, DateTime(2026, 2, 20));
      expect(projection.expiresAt, DateTime(2026, 12, 31));
    });

    test('nem o id interno nem o filePath chegam à projeção', () async {
      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'CTR-2026-0001',
        capabilities: caps(),
      );

      final projection = (result as PlayContractSummaryFound).projection;
      expect(projection.toString(), isNot(contains('c-1')));
      expect(projection.toString(), isNot(contains('/private/var')));
      expect(
        {
          'n': projection.publicNumber,
          'q': projection.quoteNumber,
        }.toString(),
        isNot(contains('q-1')),
      );
    });

    test('quoteNumber não canônico é descartado, sem derrubar o resumo', () async {
      wire(quoteNumber: 'q-1-interno');

      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'CTR-2026-0001',
        capabilities: caps(),
      );

      expect(result, isA<PlayContractSummaryFound>());
      expect(
        (result as PlayContractSummaryFound).projection.quoteNumber,
        isNull,
      );
    });

    test('dois contratos com o mesmo número geram conflito de integridade', () async {
      repository = FakeContractRepository(
        initialContracts: [
          build(id: 'c-1'),
          build(id: 'c-2'),
        ],
      );
      wire();

      final result = await adapter.lookupByPublicNumber(
        publicNumber: 'CTR-2026-0001',
        capabilities: caps(),
      );

      expect(result, isA<PlayContractSummaryDataIntegrityConflict>());
    });

    test('status é traduzido para o rótulo pt-BR do contrato', () async {
      for (final entry in const {
        ContractStatus.draft: 'Rascunho',
        ContractStatus.generated: 'Gerado',
        ContractStatus.sent: 'Enviado',
        ContractStatus.signed: 'Assinado',
        ContractStatus.cancelled: 'Cancelado',
        ContractStatus.expired: 'Expirado',
      }.entries) {
        repository = FakeContractRepository(
          initialContracts: [build(status: entry.key)],
        );
        wire();

        final result = await adapter.lookupByPublicNumber(
          publicNumber: 'CTR-2026-0001',
          capabilities: caps(),
        );

        expect(
          (result as PlayContractSummaryFound).projection.statusLabelPt,
          entry.value,
          reason: entry.key.name,
        );
      }
    });

    test('CP-4 é somente leitura: nunca escreve no repositório', () async {
      final inner = FakeContractRepository(initialContracts: [build()]);
      final spy = _WriteOnlySpyRepository(inner);

      adapter = ContractsPlayContractSummaryAdapter(
        repository: spy,
        clock: () => now,
        dataSource: AssistantModuleDataSource.test,
      );

      final ok = await adapter.lookupByPublicNumber(
        publicNumber: 'CTR-2026-0001',
        capabilities: caps(),
      );
      final missing = await adapter.lookupByPublicNumber(
        publicNumber: 'CTR-2026-9999',
        capabilities: caps(),
      );

      expect(ok, isA<PlayContractSummaryFound>());
      expect(missing, isA<PlayContractSummaryNotFound>());
      expect(spy.writes, isEmpty);
    });
  });
}

/// Registra (e recusa) qualquer escrita — prova viva do read-only.
class _WriteOnlySpyRepository implements ContractRepository {
  _WriteOnlySpyRepository(this._inner);

  final ContractRepository _inner;
  final List<String> writes = [];

  @override
  Future<List<Contract>> listAll() => _inner.listAll();

  @override
  Future<Contract?> findById(String id) => _inner.findById(id);

  @override
  Future<List<Contract>> listByQuoteId(String quoteId) =>
      _inner.listByQuoteId(quoteId);

  @override
  Future<void> insert(Contract contract) async {
    writes.add('insert');
    throw StateError('CP-4 não pode criar contratos');
  }

  @override
  Future<void> update(Contract contract) async {
    writes.add('update');
    throw StateError('CP-4 não pode alterar contratos');
  }

  @override
  Future<void> delete(String id) async {
    writes.add('delete');
    throw StateError('CP-4 não pode excluir contratos');
  }
}
