import 'dart:typed_data';

import 'package:eventpro/features/contracts/models/contract.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/pdf/models/contract_pdf_export_result.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_export_service.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_generator_service.dart';
import 'package:eventpro/features/contracts/pdf/services/contract_pdf_share_service.dart';
import 'package:eventpro/features/contracts/providers/contract_pdf_providers.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contracts_test_helpers.dart';

/// PDF mínimo (assinatura `%PDF`), suficiente para o pipeline de exportação.
final _pdfBytes = Uint8List.fromList([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31]);

/// Abre o detalhe do contrato e entra na visualização do PDF.
///
/// NÃO usa `pumpAndSettle` no preview: o indicador de carregamento anima
/// continuamente e o `PdfPreview` nunca atinge o repouso — o padrão do projeto
/// é aguardar por uma das chaves de estado.
Future<void> _openPreview(WidgetTester tester, String contractId) async {
  await tester.tap(find.byKey(Key('contract_list_item_$contractId')));
  await tester.pumpAndSettle();

  await tester.ensureVisible(find.byKey(const Key('contract_detail_view_pdf')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('contract_detail_view_pdf')));
  await _waitForPreviewReady(tester);
}

Future<void> _waitForPreviewReady(WidgetTester tester) async {
  const terminalKeys = [
    'contract_pdf_preview',
    'contract_pdf_preview_error',
    'contract_pdf_preview_missing_snapshot',
    'contract_pdf_preview_not_found',
  ];
  for (var attempt = 0; attempt < 120; attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    for (final key in terminalKeys) {
      if (find.byKey(Key(key)).evaluate().isNotEmpty) return;
    }
  }
  fail('a visualização do PDF não atingiu um estado terminal');
}

/// Avança frames sem exigir repouso (há animações contínuas na tela).
Future<void> _pumpFrames(WidgetTester tester, {int frames = 20}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

void main() {
  group('ContractPdfPreviewScreen — ações por estado do contrato', () {
    testWidgets(
      'contrato assinado: Visualizar PDF abre o documento congelado com Baixar '
      'e Reenviar (sem Gerar PDF final)',
      (tester) async {
        await pumpContractsApp(
          tester,
          contracts: [
            buildTestContract(
              id: 'c-1',
              quoteId: 'quote-1',
              contractNumber: 'CTR-2026-0003',
              status: ContractStatus.signed,
              generatedAt: DateTime(2026, 1, 2),
              sentAt: DateTime(2026, 1, 3),
              signedAt: DateTime(2026, 1, 5),
            ),
          ],
          quotes: [buildTestQuote()],
          extraOverrides: [
            contractPdfGeneratorServiceProvider.overrideWithValue(
              _FakeGenerator(),
            ),
          ],
        );

        await _openPreview(tester, 'c-1');

        expect(
          find.byKey(const Key('contract_pdf_preview')),
          findsOneWidget,
          reason: 'o PDF congelado é renderizado em memória',
        );
        expect(
          find.byKey(const Key('contract_pdf_preview_download')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('contract_pdf_resend')), findsOneWidget);
        expect(
          find.byKey(const Key('contract_pdf_generate_final')),
          findsNothing,
          reason: 'documento congelado não regenera',
        );
      },
    );

    testWidgets('contrato gerado: mantém Voltar e ajustar + Gerar PDF final', (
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
        quotes: [buildTestQuote()],
        extraOverrides: [
          contractPdfGeneratorServiceProvider.overrideWithValue(
            _FakeGenerator(),
          ),
        ],
      );

      await _openPreview(tester, 'c-1');

      expect(
        find.byKey(const Key('contract_pdf_generate_final')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('contract_pdf_preview_back_editor')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('contract_pdf_resend')),
        findsNothing,
        reason: 'reenvio é a ação do contrato congelado',
      );
    });

    testWidgets('baixar PDF de contrato congelado NÃO grava filePath', (
      tester,
    ) async {
      final container = await pumpContractsApp(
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
          contractPdfGeneratorServiceProvider.overrideWithValue(
            _FakeGenerator(),
          ),
          contractPdfExportServiceProvider.overrideWithValue(
            _FakeExporter('/tmp/baixado.pdf'),
          ),
        ],
      );

      await _openPreview(tester, 'c-1');
      await tester.tap(find.byKey(const Key('contract_pdf_preview_download')));
      await _pumpFrames(tester);

      final contract = container
          .read(contractProvider)
          .value!
          .firstWhere((item) => item.id == 'c-1');
      expect(
        contract.filePath,
        isNull,
        reason: 'contrato congelado é documento histórico: nenhum write',
      );
      expect(contract.status, ContractStatus.signed);
    });

    testWidgets('baixar PDF de contrato gerado persiste filePath', (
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
        quotes: [buildTestQuote()],
        extraOverrides: [
          contractPdfGeneratorServiceProvider.overrideWithValue(
            _FakeGenerator(),
          ),
          contractPdfExportServiceProvider.overrideWithValue(
            _FakeExporter('/tmp/contrato_gerado.pdf'),
          ),
        ],
      );

      await _openPreview(tester, 'c-1');
      await tester.tap(find.byKey(const Key('contract_pdf_generate_final')));
      await _pumpFrames(tester);

      final contract = container
          .read(contractProvider)
          .value!
          .firstWhere((item) => item.id == 'c-1');
      expect(contract.filePath, '/tmp/contrato_gerado.pdf');
    });

    testWidgets('Reenviar contrato compartilha pelo mecanismo nativo', (
      tester,
    ) async {
      final sharer = _FakeSharer();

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
          contractPdfGeneratorServiceProvider.overrideWithValue(
            _FakeGenerator(),
          ),
          contractPdfShareServiceProvider.overrideWithValue(sharer),
        ],
      );

      await _openPreview(tester, 'c-1');
      await tester.tap(find.byKey(const Key('contract_pdf_resend')));
      await _pumpFrames(tester);

      expect(sharer.calls, hasLength(1));
      expect(sharer.calls.single.filename, 'contrato_CTR-2026-0003.pdf');
      expect(sharer.calls.single.subject, contains('CTR-2026-0003'));
    });
  });
}

class _FakeGenerator implements ContractPdfGeneratorService {
  @override
  Future<ContractPdfGenerationResult> generate(Contract contract) async {
    return ContractPdfGenerationResult.success(_pdfBytes);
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

class _FakeSharer implements ContractPdfShareService {
  final List<_ShareCall> calls = [];

  @override
  Future<bool> share({
    required Uint8List bytes,
    required String filename,
    String? subject,
    String? body,
  }) async {
    calls.add(_ShareCall(bytes: bytes, filename: filename, subject: subject));
    return true;
  }
}
