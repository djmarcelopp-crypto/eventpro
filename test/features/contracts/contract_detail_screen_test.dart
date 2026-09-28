import 'dart:typed_data';

import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/pdf/models/contract_pdf_export_result.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_export_service.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_generator_service.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_opener_service.dart';
import 'package:eventpro/features/contracts/providers/contract_pdf_providers.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

Quote _buildQuoteWithEvent({
  DateTime? eventDate,
  String? venue,
  String? address,
  String number = 'ORC-2026-0016',
  int totalCents = 890000,
}) {
  final now = DateTime(2026, 7, 13, 10);
  return Quote(
    id: 'quote-1',
    number: number,
    status: QuoteStatus.approved,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.company,
      displayName: 'Marcelo PP Produções',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Festa Corporativa',
      date: eventDate,
      venueName: venue,
      addressSummary: address,
    ),
    items: const [],
    subtotalCents: 0,
    discountCents: 0,
    freightCents: 0,
    totalCents: totalCents,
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

void main() {
  testWidgets('detail shows origin, local and premium summary', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
      quotes: [
        _buildQuoteWithEvent(
          eventDate: DateTime(2026, 9, 20),
          venue: 'Espaço Prime',
        ),
      ],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    expect(find.text('Gerado do ORC-2026-0016'), findsOneWidget);
    expect(find.text('Espaço Prime'), findsOneWidget);
    expect(find.text('CLIENTE'), findsOneWidget);
    expect(find.text('Marcelo PP Produções'), findsOneWidget);
    expect(find.text('EVENTO'), findsOneWidget);
    expect(find.text('Festa Corporativa'), findsOneWidget);
    expect(find.text('LOCAL'), findsOneWidget);
    expect(find.text('ORÇAMENTO'), findsOneWidget);
    expect(find.text('VALOR'), findsOneWidget);
    expect(find.text('R\$ 8.900,00'), findsWidgets);
  });

  testWidgets('detail keeps clauses card read-only with single edit action', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    expect(find.text('CLÁUSULAS DO CONTRATO'), findsOneWidget);
    expect(
      find.text('Este contrato ainda não possui cláusulas'),
      findsOneWidget,
    );
    // O card de cláusulas é apenas visualização: sem botão de edição interno.
    expect(find.byKey(const Key('contract_detail_edit_button')), findsNothing);
    // Existe exatamente uma ação principal "Editar contrato" no detalhe.
    expect(find.byKey(const Key('contract_detail_edit')), findsOneWidget);
    expect(find.text('Editar contrato'), findsOneWidget);
  });

  testWidgets('signed contract shows frozen notice and no edit affordance', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.signed,
          generatedAt: DateTime(2026, 1, 2),
          sentAt: DateTime(2026, 1, 3),
          signedAt: DateTime(2026, 1, 5),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    // Banner superior + aviso no card de cláusulas indicam o congelamento.
    expect(
      find.byKey(const Key('contract_detail_frozen_banner')),
      findsOneWidget,
    );
    expect(find.text('DOCUMENTO CONGELADO'), findsWidgets);
    expect(
      find.text('Alterações futuras somente por aditivo ou revisão.'),
      findsWidgets,
    );
    expect(find.byKey(const Key('contract_detail_edit')), findsNothing);
    expect(find.byKey(const Key('contract_detail_generate_pdf')), findsNothing);
    expect(find.byKey(const Key('contract_detail_mark_sent')), findsNothing);
  });

  testWidgets('signed contract hides Gerar PDF and shows Visualizar PDF when '
      'file exists', (tester) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.signed,
          filePath: '/tmp/contrato_ctr_2026_0001.pdf',
          generatedAt: DateTime(2026, 1, 2),
          sentAt: DateTime(2026, 1, 3),
          signedAt: DateTime(2026, 1, 5),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    // Documento congelado: não é possível gerar uma nova versão.
    expect(find.byKey(const Key('contract_detail_generate_pdf')), findsNothing);
    expect(find.byKey(const Key('contract_detail_view_pdf')), findsOneWidget);
  });

  testWidgets('draft contract with saved filePath offers Visualizar PDF', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          filePath: '/tmp/contrato_ctr_2026_0001.pdf',
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('contract_detail_generate_pdf')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('contract_detail_view_pdf')), findsOneWidget);
  });

  testWidgets('Gerar PDF persiste filePath e abre o documento salvo', (
    tester,
  ) async {
    final opener = _FakePdfOpener();
    final container = await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
          generatedAt: DateTime(2026, 1, 2),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
      extraOverrides: [
        contractPdfGeneratorServiceProvider.overrideWithValue(_FakeGenerator()),
        contractPdfExportServiceProvider.overrideWithValue(
          _FakeExporter('/tmp/contrato_ctr_2026_0001.pdf'),
        ),
        contractPdfOpenerServiceProvider.overrideWithValue(opener),
      ],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('contract_detail_generate_pdf')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract_detail_generate_pdf')));
    await tester.pumpAndSettle();

    // O arquivo salvo foi aberto no visualizador padrão.
    expect(opener.openedPaths, ['/tmp/contrato_ctr_2026_0001.pdf']);
    // O filePath real foi persistido no contrato (provider).
    final updated = container
        .read(contractProvider)
        .value!
        .firstWhere((contract) => contract.id == 'c-1');
    expect(updated.filePath, '/tmp/contrato_ctr_2026_0001.pdf');
    // Agora a tela passa a oferecer "Visualizar PDF".
    expect(find.byKey(const Key('contract_detail_view_pdf')), findsOneWidget);
  });

  testWidgets('deletable contracts (draft/generated/cancelled) show Excluir '
      'botão', (tester) async {
    for (final status in [
      ContractStatus.draft,
      ContractStatus.generated,
      ContractStatus.cancelled,
    ]) {
      await pumpContractsApp(
        tester,
        contracts: [
          buildTestContract(
            id: 'c-${status.name}',
            quoteId: 'quote-1',
            contractNumber: 'CTR-2026-${status.name}',
            status: status,
          ),
        ],
        quotes: [_buildQuoteWithEvent()],
      );

      await tester.tap(find.byKey(Key('contract_list_item_c-${status.name}')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('contract_detail_delete')),
        findsOneWidget,
        reason: 'esperado botão Excluir para $status',
      );
    }
  });

  testWidgets('protected contracts (sent/signed/expired) hide Excluir botão', (
    tester,
  ) async {
    for (final status in [
      ContractStatus.sent,
      ContractStatus.signed,
      ContractStatus.expired,
    ]) {
      await pumpContractsApp(
        tester,
        contracts: [
          buildTestContract(
            id: 'c-${status.name}',
            quoteId: 'quote-1',
            contractNumber: 'CTR-2026-${status.name}',
            status: status,
          ),
        ],
        quotes: [_buildQuoteWithEvent()],
      );

      await tester.tap(find.byKey(Key('contract_list_item_c-${status.name}')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('contract_detail_delete')),
        findsNothing,
        reason: 'esperado NENHUM botão Excluir para $status',
      );
    }
  });

  testWidgets('deleting a contract removes it and returns to the list', (
    tester,
  ) async {
    final container = await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.cancelled,
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    // Parte do fluxo real: lista global -> detalhe.
    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('contract_detail_delete')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('contract_detail_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract_detail_delete')));
    await tester.pumpAndSettle();

    // Confirma o diálogo de exclusão.
    expect(find.byKey(const Key('contract_delete_confirm')), findsOneWidget);
    await tester.tap(find.byKey(const Key('contract_delete_confirm')));
    await tester.pumpAndSettle();

    // Voltou para a lista global, que reflete a exclusão.
    expect(find.byKey(const Key('contract_detail_card')), findsNothing);
    expect(container.read(contractProvider).value, isEmpty);
    expect(find.byKey(const Key('contract_list_item_c-1')), findsNothing);
  });

  testWidgets('cancelar o diálogo de exclusão mantém o contrato', (
    tester,
  ) async {
    final container = await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.generated,
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('contract_detail_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract_detail_delete')));
    await tester.pumpAndSettle();

    // Clica em "Voltar" (fecha sem excluir).
    await tester.tap(find.widgetWithText(TextButton, 'Voltar'));
    await tester.pumpAndSettle();

    expect(container.read(contractProvider).value, hasLength(1));
    expect(find.byKey(const Key('contract_detail_card')), findsOneWidget);
  });

  testWidgets('botão "Marcar como assinado" aparece apenas em sent', (
    tester,
  ) async {
    await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.sent,
          generatedAt: DateTime(2026, 1, 2),
          sentAt: DateTime(2026, 1, 3),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('contract_detail_mark_signed')),
      findsOneWidget,
    );
    expect(find.text('Marcar como assinado'), findsOneWidget);
  });

  testWidgets('botão "Marcar como assinado" não aparece nos demais estados', (
    tester,
  ) async {
    for (final status in [
      ContractStatus.draft,
      ContractStatus.generated,
      ContractStatus.signed,
      ContractStatus.cancelled,
      ContractStatus.expired,
    ]) {
      await pumpContractsApp(
        tester,
        contracts: [
          buildTestContract(
            id: 'c-${status.name}',
            quoteId: 'quote-1',
            contractNumber: 'CTR-2026-${status.name}',
            status: status,
          ),
        ],
        quotes: [_buildQuoteWithEvent()],
      );

      await tester.tap(find.byKey(Key('contract_list_item_c-${status.name}')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('contract_detail_mark_signed')),
        findsNothing,
        reason: 'esperado NENHUM botão de assinatura para $status',
      );
    }
  });

  testWidgets('cancelar o diálogo de assinatura mantém o contrato em sent', (
    tester,
  ) async {
    final container = await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.sent,
          generatedAt: DateTime(2026, 1, 2),
          sentAt: DateTime(2026, 1, 3),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('contract_detail_mark_signed')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract_detail_mark_signed')));
    await tester.pumpAndSettle();

    // O diálogo explica o congelamento e a natureza terminal da ação.
    expect(find.text('Confirmar assinatura'), findsOneWidget);
    expect(
      find.textContaining('documento será congelado'),
      findsOneWidget,
    );

    // "Voltar" fecha sem assinar.
    await tester.tap(find.widgetWithText(TextButton, 'Voltar'));
    await tester.pumpAndSettle();

    final contract = container
        .read(contractProvider)
        .value!
        .firstWhere((item) => item.id == 'c-1');
    expect(contract.status, ContractStatus.sent);
    expect(contract.signedAt, isNull);
    expect(
      find.byKey(const Key('contract_detail_mark_signed')),
      findsOneWidget,
    );
  });

  testWidgets('confirmar assinatura marca como assinado e congela o documento', (
    tester,
  ) async {
    final container = await pumpContractsApp(
      tester,
      contracts: [
        buildTestContract(
          id: 'c-1',
          quoteId: 'quote-1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.sent,
          generatedAt: DateTime(2026, 1, 2),
          sentAt: DateTime(2026, 1, 3),
        ),
      ],
      quotes: [_buildQuoteWithEvent()],
    );

    await tester.tap(find.byKey(const Key('contract_list_item_c-1')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('contract_detail_mark_signed')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('contract_detail_mark_signed')));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Confirmar assinatura'));
    await tester.pumpAndSettle();

    // Contrato persistido como assinado, com signedAt preenchido.
    final contract = container
        .read(contractProvider)
        .value!
        .firstWhere((item) => item.id == 'c-1');
    expect(contract.status, ContractStatus.signed);
    expect(contract.signedAt, isNotNull);

    // UI atualizada: documento congelado, sem ação de assinatura e sem
    // cancelamento (signed é terminal).
    expect(find.byKey(const Key('contract_detail_frozen_banner')), findsOneWidget);
    expect(find.byKey(const Key('contract_detail_mark_signed')), findsNothing);
    expect(find.byKey(const Key('contract_detail_cancel')), findsNothing);
  });
}

class _FakeGenerator implements ContractPdfGeneratorService {
  @override
  Future<ContractPdfGenerationResult> generate(Contract contract) async {
    return ContractPdfGenerationResult.success(
      Uint8List.fromList([0x25, 0x50, 0x44, 0x46]),
    );
  }
}

class _FakeExporter implements ContractPdfExportService {
  _FakeExporter(this.savedPath);

  final String? savedPath;

  @override
  Future<ContractPdfExportResult> export({
    required Uint8List bytes,
    required String filename,
  }) async {
    return ContractPdfExportResult.success(savedPath);
  }
}

class _FakePdfOpener implements ContractPdfOpenerService {
  final List<String> openedPaths = [];

  @override
  Future<bool> open(String filePath) async {
    openedPaths.add(filePath);
    return true;
  }
}
