import 'dart:typed_data';

import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/pdf/models/contract_pdf_export_result.dart';
import 'package:eventpro/features/contracts/pdf/providers/contract_pdf_detail_actions_controller.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_export_service.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_generator_service.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_share_service.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_file_persistence.dart';
import 'package:eventpro/features/contracts/pdf/utils/contract_pdf_filename.dart';
import 'package:eventpro/features/contracts/providers/contract_pdf_providers.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';
import 'fakes/contracts_repository_test_overrides.dart';
import 'fakes/fake_contract_event_snapshot_repository.dart';
import 'fakes/fake_contract_repository.dart';

/// PDF mínimo válido (assinatura `%PDF`), apenas para tráfego nos serviços.
final _pdfBytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31]);

void main() {
  group('Gate de escrita de filePath (contrato congelado)', () {
    test('draft e generated permitem gravar o caminho do arquivo', () {
      for (final status in [ContractStatus.draft, ContractStatus.generated]) {
        expect(
          ContractPdfFilePersistence.allowsFilePathWrite(
            buildTestContract(status: status),
          ),
          isTrue,
          reason: '$status é editável',
        );
      }
    });

    test('sent/signed/cancelled/expired NUNCA permitem gravar', () {
      for (final status in [
        ContractStatus.sent,
        ContractStatus.signed,
        ContractStatus.cancelled,
        ContractStatus.expired,
      ]) {
        expect(
          ContractPdfFilePersistence.allowsFilePathWrite(
            buildTestContract(status: status),
          ),
          isFalse,
          reason: '$status é documento congelado',
        );
      }
    });
  });

  group('Baixar PDF — imutabilidade do contrato congelado', () {
    test('contrato assinado: baixa o PDF e NÃO grava filePath', () async {
      final repository = FakeContractRepository(
        initialContracts: [
          buildTestContract(
            id: 'c-1',
            contractNumber: 'CTR-2026-0003',
            status: ContractStatus.signed,
            generatedAt: DateTime(2026, 1, 2),
            sentAt: DateTime(2026, 1, 3),
            signedAt: DateTime(2026, 1, 5),
          ),
        ],
      );
      final generator = _RecordingGenerator();
      final exporter = _RecordingExporter(savedPath: '/tmp/novo.pdf');
      final container = await _pumpContainer(
        repository: repository,
        generator: generator,
        exporter: exporter,
      );

      final result = await container
          .read(contractPdfDetailActionsControllerProvider('c-1').notifier)
          .download();

      expect(result.isSuccess, isTrue);
      expect(exporter.calls, 1);

      final after = await repository.findById('c-1');
      expect(
        after!.filePath,
        isNull,
        reason: 'contrato congelado não pode registrar filePath',
      );
      expect(
        after.updatedAt,
        DateTime(2026, 1, 1, 12),
        reason: 'nenhum write pode alterar updatedAt',
      );
    });

    test('contrato gerado: baixa o PDF e persiste filePath', () async {
      final repository = FakeContractRepository(
        initialContracts: [
          buildTestContract(
            id: 'c-1',
            contractNumber: 'CTR-2026-0001',
            status: ContractStatus.generated,
            generatedAt: DateTime(2026, 1, 2),
          ),
        ],
      );
      final exporter = _RecordingExporter(savedPath: '/tmp/contrato.pdf');
      final container = await _pumpContainer(
        repository: repository,
        generator: _RecordingGenerator(),
        exporter: exporter,
      );

      await container
          .read(contractPdfDetailActionsControllerProvider('c-1').notifier)
          .download();

      final after = await repository.findById('c-1');
      expect(after!.filePath, '/tmp/contrato.pdf');
    });

    test(
      'baixar não altera status, assinatura, snapshot nem frozenAt',
      () async {
        final contract = buildTestContract(
          id: 'c-1',
          contractNumber: 'CTR-2026-0003',
          status: ContractStatus.signed,
          generatedAt: DateTime(2026, 1, 2),
          sentAt: DateTime(2026, 1, 3),
          signedAt: DateTime(2026, 1, 5),
        );
        final snapshot = ContractEventSnapshot(
          contractId: 'c-1',
          name: 'Evento Sérgio Tanaka',
          venueName: 'Espaço Prime',
          guestCount: 120,
          frozenAt: DateTime(2026, 1, 2, 9, 30),
        );
        final repository = FakeContractRepository(initialContracts: [contract]);
        final snapshotRepository = FakeContractEventSnapshotRepository(
          initialSnapshots: [snapshot],
        );
        final container = await _pumpContainer(
          repository: repository,
          snapshotRepository: snapshotRepository,
          generator: _RecordingGenerator(),
          exporter: _RecordingExporter(savedPath: '/tmp/x.pdf'),
        );

        await container
            .read(contractPdfDetailActionsControllerProvider('c-1').notifier)
            .download();

        final after = await repository.findById('c-1');
        expect(after!.status, ContractStatus.signed);
        expect(after.signedAt, DateTime(2026, 1, 5));
        expect(after.sentAt, DateTime(2026, 1, 3));
        expect(after.generatedAt, DateTime(2026, 1, 2));
        expect(after.updatedAt, contract.updatedAt);

        final snapshotAfter = await snapshotRepository.findByContractId('c-1');
        expect(
          snapshotAfter,
          snapshot,
          reason: 'a fotografia congelada deve permanecer byte a byte igual',
        );
        expect(snapshotAfter!.frozenAt, DateTime(2026, 1, 2, 9, 30));
      },
    );
  });

  group('Reenviar contrato — mesmo contrato, mesmo documento', () {
    test('usa o mesmo contractId e o mesmo PDF gerado', () async {
      final repository = FakeContractRepository(
        initialContracts: [
          buildTestContract(
            id: 'c-1',
            contractNumber: 'CTR-2026-0003',
            status: ContractStatus.signed,
          ),
        ],
      );
      final generator = _RecordingGenerator();
      final sharer = _RecordingSharer();
      final container = await _pumpContainer(
        repository: repository,
        generator: generator,
        sharer: sharer,
      );

      final shared = await container
          .read(contractPdfDetailActionsControllerProvider('c-1').notifier)
          .resend();

      expect(shared, isTrue);
      expect(
        generator.requestedContractIds,
        ['c-1'],
        reason: 'o MESMO contrato alimenta o documento',
      );
      expect(sharer.calls, hasLength(1));
      expect(sharer.calls.single.bytes, _pdfBytes);
      expect(
        sharer.calls.single.filename,
        ContractPdfFilename.forNumber('CTR-2026-0003'),
      );
      expect(sharer.calls.single.subject, contains('CTR-2026-0003'));
    });

    test('não cria contrato nem grava filePath', () async {
      final repository = FakeContractRepository(
        initialContracts: [
          buildTestContract(
            id: 'c-1',
            contractNumber: 'CTR-2026-0003',
            status: ContractStatus.signed,
          ),
        ],
      );
      final container = await _pumpContainer(
        repository: repository,
        generator: _RecordingGenerator(),
        sharer: _RecordingSharer(),
      );

      await container
          .read(contractPdfDetailActionsControllerProvider('c-1').notifier)
          .resend();

      final contracts = await repository.listAll();
      expect(contracts, hasLength(1), reason: 'nenhum contrato novo');
      expect(contracts.single.id, 'c-1');
      expect(contracts.single.filePath, isNull);
      expect(contracts.single.updatedAt, DateTime(2026, 1, 1, 12));
    });

    test('não cria novo snapshot e preserva frozenAt', () async {
      final snapshot = ContractEventSnapshot(
        contractId: 'c-1',
        name: 'Evento Sérgio Tanaka',
        frozenAt: DateTime(2026, 1, 2, 9, 30),
      );
      final snapshotRepository = FakeContractEventSnapshotRepository(
        initialSnapshots: [snapshot],
      );
      final container = await _pumpContainer(
        repository: FakeContractRepository(
          initialContracts: [
            buildTestContract(
              id: 'c-1',
              contractNumber: 'CTR-2026-0003',
              status: ContractStatus.signed,
            ),
          ],
        ),
        snapshotRepository: snapshotRepository,
        generator: _RecordingGenerator(),
        sharer: _RecordingSharer(),
      );

      await container
          .read(contractPdfDetailActionsControllerProvider('c-1').notifier)
          .resend();

      final after = await snapshotRepository.findByContractId('c-1');
      expect(identical(after, snapshot), isTrue);
      expect(after!.frozenAt, DateTime(2026, 1, 2, 9, 30));
    });

    test('reenviar duas vezes mantém o mesmo contrato e snapshot', () async {
      final repository = FakeContractRepository(
        initialContracts: [
          buildTestContract(
            id: 'c-1',
            contractNumber: 'CTR-2026-0003',
            status: ContractStatus.signed,
          ),
        ],
      );
      final generator = _RecordingGenerator();
      final sharer = _RecordingSharer();
      final container = await _pumpContainer(
        repository: repository,
        generator: generator,
        sharer: sharer,
      );

      final controller = container.read(
        contractPdfDetailActionsControllerProvider('c-1').notifier,
      );
      await controller.resend();
      await controller.resend();

      expect(sharer.calls, hasLength(2), reason: 'reenvio é ilimitado');
      expect(generator.requestedContractIds, ['c-1', 'c-1']);
      expect(await repository.listAll(), hasLength(1));
    });

    test('falha do compartilhamento é reportada sem escrever no banco', () async {
      final repository = FakeContractRepository(
        initialContracts: [
          buildTestContract(
            id: 'c-1',
            contractNumber: 'CTR-2026-0003',
            status: ContractStatus.signed,
          ),
        ],
      );
      final container = await _pumpContainer(
        repository: repository,
        generator: _RecordingGenerator(),
        sharer: _RecordingSharer(result: false),
      );

      final shared = await container
          .read(contractPdfDetailActionsControllerProvider('c-1').notifier)
          .resend();

      expect(shared, isFalse);
      expect(await repository.listAll(), hasLength(1));
    });
  });

  group('Detalhe do contrato — Visualizar PDF em qualquer status', () {
    for (final status in [
      ContractStatus.generated,
      ContractStatus.sent,
      ContractStatus.signed,
    ]) {
      testWidgets('botão Visualizar PDF disponível em ${status.name}', (
        tester,
      ) async {
        await pumpContractsApp(
          tester,
          contracts: [
            buildTestContract(
              id: 'c-1',
              quoteId: 'quote-1',
              contractNumber: 'CTR-2026-0003',
              status: status,
            ),
          ],
          quotes: [buildTestQuote()],
        );

        await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('contract_detail_view_pdf')),
          findsOneWidget,
          reason: 'consulta deve funcionar em $status',
        );
        expect(
          find.byKey(const Key('contract_detail_actions_menu')),
          findsOneWidget,
        );
      });
    }

    testWidgets('menu ⋮ oferece Visualizar, Baixar e Reenviar', (tester) async {
      await pumpContractsApp(
        tester,
        contracts: [
          buildTestContract(
            id: 'c-1',
            quoteId: 'quote-1',
            contractNumber: 'CTR-2026-0003',
            status: ContractStatus.signed,
          ),
        ],
        quotes: [buildTestQuote()],
      );

      await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('contract_detail_actions_menu')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('contract_detail_actions_menu')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('contract_action_view_pdf')), findsOneWidget);
      expect(
        find.byKey(const Key('contract_action_download_pdf')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('contract_action_resend')), findsOneWidget);
    });

    testWidgets('Reenviar contrato compartilha o MESMO documento', (
      tester,
    ) async {
      final generator = _RecordingGenerator();
      final sharer = _RecordingSharer();

      await pumpContractsApp(
        tester,
        contracts: [
          buildTestContract(
            id: 'c-1',
            quoteId: 'quote-1',
            contractNumber: 'CTR-2026-0003',
            status: ContractStatus.signed,
          ),
        ],
        quotes: [buildTestQuote()],
        extraOverrides: [
          contractPdfGeneratorServiceProvider.overrideWithValue(generator),
          contractPdfShareServiceProvider.overrideWithValue(sharer),
        ],
      );

      await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('contract_detail_actions_menu')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('contract_detail_actions_menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('contract_action_resend')));
      await tester.pumpAndSettle();

      expect(sharer.calls, hasLength(1));
      expect(generator.requestedContractIds, ['c-1']);
      expect(
        sharer.calls.single.filename,
        ContractPdfFilename.forNumber('CTR-2026-0003'),
      );
    });
  });
}

// ---------------------------------------------------------------------------
// Infra de teste
// ---------------------------------------------------------------------------

Future<ProviderContainer> _pumpContainer({
  required FakeContractRepository repository,
  required ContractPdfGeneratorService generator,
  ContractPdfExportService? exporter,
  ContractPdfShareService? sharer,
  FakeContractEventSnapshotRepository? snapshotRepository,
}) async {
  final container = ProviderContainer(
    overrides: [
      ...contractsRepositoryOverrides(
        contractRepository: repository,
        eventSnapshotRepository:
            snapshotRepository ?? FakeContractEventSnapshotRepository(),
      ),
      contractPdfGeneratorServiceProvider.overrideWithValue(generator),
      contractPdfExportServiceProvider.overrideWithValue(
        exporter ?? _RecordingExporter(),
      ),
      contractPdfShareServiceProvider.overrideWithValue(
        sharer ?? _RecordingSharer(),
      ),
    ],
  );
  addTearDown(container.dispose);
  await container.read(contractProvider.future);
  return container;
}

class _RecordingGenerator implements ContractPdfGeneratorService {
  final List<String> requestedContractIds = [];

  @override
  Future<ContractPdfGenerationResult> generate(Contract contract) async {
    requestedContractIds.add(contract.id);
    return ContractPdfGenerationResult.success(_pdfBytes);
  }
}

class _RecordingExporter implements ContractPdfExportService {
  _RecordingExporter({this.savedPath});

  final String? savedPath;
  int calls = 0;

  @override
  Future<ContractPdfExportResult> export({
    required Uint8List bytes,
    required String filename,
  }) async {
    calls++;
    return ContractPdfExportResult.success(savedPath);
  }
}

class _ShareCall {
  const _ShareCall({
    required this.bytes,
    required this.filename,
    this.subject,
  });

  final Uint8List bytes;
  final String filename;
  final String? subject;
}

class _RecordingSharer implements ContractPdfShareService {
  _RecordingSharer({this.result = true});

  final bool result;
  final List<_ShareCall> calls = [];

  @override
  Future<bool> share({
    required Uint8List bytes,
    required String filename,
    String? subject,
    String? body,
  }) async {
    calls.add(_ShareCall(bytes: bytes, filename: filename, subject: subject));
    return result;
  }
}
