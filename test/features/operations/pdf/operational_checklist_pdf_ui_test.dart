import 'dart:typed_data';

import 'package:eventpro/features/contracts/pdf/models/contract_pdf_export_result.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_export_service.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/pdf/providers/operational_checklist_pdf_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_operational_lot_repository.dart';
import '../operations_ui_helpers.dart';
import '../providers/operations_provider_overrides.dart';

class _FakeExportServiceSuccess implements ContractPdfExportService {
  @override
  Future<ContractPdfExportResult> export({
    required Uint8List bytes,
    required String filename,
  }) async {
    return ContractPdfExportResult.success('/tmp/checklist.pdf');
  }
}

/// FASE 4 — o botão GERAR CHECKLIST PDF aparece no header da ficha do lote e
/// dispara a geração + exportação sem tocar em plugins de plataforma.
void main() {
  final now = DateTime(2026, 8, 1, 12);

  testWidgets(
    'ficha do lote exibe o botão e dispara a exportação com sucesso',
    (tester) async {
      final lot = OperationalLot(
        id: 'lot-1',
        quoteId: 'quote-1',
        number: 'LOT-2026-0001',
        status: OperationalLotStatus.preparing,
        eventName: 'Festa Corporativa Anual',
        clientName: 'Marcelo PP Produções',
        eventDate: DateTime(2026, 9, 20),
        createdAt: now,
        updatedAt: now,
      );
      final lotRepository = FakeOperationalLotRepository(initialLots: [lot]);

      await pumpOperationsApp(
        tester,
        overrides: [
          ...operationsProviderOverrides(
            lotRepository: lotRepository,
            clock: () => now,
          ),
          operationalChecklistPdfExportServiceProvider.overrideWithValue(
            _FakeExportServiceSuccess(),
          ),
        ],
        initialLocation: '/operations/lots/lot-1',
      );

      // O botão está no header da ficha (local natural de ações do lote).
      expect(
        find.byKey(const Key('operational_lot_pdf_button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('operational_lot_pdf_button')));
      await tester.pumpAndSettle();

      expect(find.text('Checklist PDF salvo com sucesso.'), findsOneWidget);
    },
  );
}
