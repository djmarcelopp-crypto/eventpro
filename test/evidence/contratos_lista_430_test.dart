// HARNESS DE EVIDÊNCIA — LISTA DE CONTRATOS EM 430×932.
//
// A tela de Contratos não aparece preenchida no harness geral (o banco em
// memória começa sem contratos), então o cartão da lista precisava de uma
// prévia própria: é ele que carrega número, estado, cliente, evento, valor e
// origem em 430 pt.
//
// Rodar (e regravar as prévias):
//   flutter test test/evidence/contratos_lista_430_test.dart --update-goldens
import 'dart:io';

import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/contracts/contracts_test_helpers.dart';

Quote _quote({
  required String id,
  required String number,
  required String client,
  required String event,
  required int totalCents,
  DateTime? date,
}) {
  final now = DateTime(2026, 10, 12, 9);
  return Quote(
    id: id,
    number: number,
    status: QuoteStatus.approved,
    clientSnapshot: QuoteClientSnapshot(
      sourceClientId: 'client-$id',
      type: QuoteClientType.individual,
      displayName: client,
      phone: '(11) 98765-4321',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: event,
      date: date ?? DateTime(2026, 11, 21),
      guestCount: 180,
    ),
    items: const [],
    subtotalCents: totalCents,
    discountCents: 0,
    freightCents: 0,
    totalCents: totalCents,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.draft,
        changedAt: now,
      ),
    ],
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  setUpAll(() async {
    // A família padrão do ambiente de teste é ~2× mais larga que a do
    // aparelho; sem a Inter a medição acusa cortes que não existem.
    for (final family in const ['Inter', 'FlutterTest', 'Roboto']) {
      final loader = FontLoader(family)
        ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
        ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'));
      await loader.load();
    }
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final file = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
      );
      if (file.existsSync()) {
        final icons = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
        await icons.load();
      }
    }
  });

  testWidgets('lista de contratos em 430x932', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final quotes = [
      _quote(
        id: 'q1',
        number: 'ORC-2026-0016',
        client: 'Mariana Albuquerque de Vasconcelos',
        event: 'Casamento Mariana e Rafael',
        totalCents: 8900000,
      ),
      _quote(
        id: 'q2',
        number: 'ORC-2026-0019',
        client: 'Bufê Estrela do Sul',
        event: 'Confraternização de fim de ano',
        totalCents: 1250000,
      ),
      _quote(
        id: 'q3',
        number: 'ORC-2026-0021',
        client: 'Rafael Nogueira',
        event: 'Aniversário de 15 anos',
        totalCents: 4300000,
      ),
      _quote(
        id: 'q4',
        number: 'ORC-2026-0024',
        client: 'Construtora Horizonte',
        event: 'Lançamento de empreendimento',
        totalCents: 2150000,
      ),
    ];

    await pumpContractsApp(
      tester,
      quotes: quotes,
      contracts: [
        buildTestContract(
          id: 'c1',
          quoteId: 'q1',
          contractNumber: 'CTR-2026-0001',
          status: ContractStatus.sent,
          generatedAt: DateTime(2026, 10, 10),
          sentAt: DateTime(2026, 10, 11),
        ),
        buildTestContract(
          id: 'c2',
          quoteId: 'q2',
          contractNumber: 'CTR-2026-0002',
          status: ContractStatus.signed,
          generatedAt: DateTime(2026, 9, 28),
          sentAt: DateTime(2026, 9, 29),
          signedAt: DateTime(2026, 10, 2),
        ),
        buildTestContract(
          id: 'c3',
          quoteId: 'q3',
          contractNumber: 'CTR-2026-0003',
          status: ContractStatus.draft,
          generatedAt: DateTime(2026, 10, 14),
        ),
        buildTestContract(
          id: 'c4',
          quoteId: 'q4',
          contractNumber: 'CTR-2026-0004',
          status: ContractStatus.cancelled,
          generatedAt: DateTime(2026, 10, 15),
        ),
      ],
    );
    await tester.pumpAndSettle();
    // `pumpContractsApp` monta o app na janela padrão de teste (1280×900); a
    // superfície é redimensionada DEPOIS, e a árvore repinta no tamanho do
    // iPhone de projeto da referência.
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();
    debugPrint(
      'VIEW app=${tester.getSize(find.byType(MaterialApp))} '
      'back=${find.byKey(const Key('contracts_back_button')).evaluate().length}',
    );
    if (find.byKey(const Key('contracts_back_button')).evaluate().isNotEmpty) {
      debugPrint(
        'BACK rect=${tester.getRect(find.byKey(const Key('contracts_back_button')))}',
      );
    }

    // Nenhum texto pode sair cortado ou fora da tela em 430 pt.
    var cuts = 0;
    for (final element in find.byType(RichText).evaluate()) {
      final paragraph = element.renderObject! as RenderParagraph;
      if (!paragraph.hasSize) continue;
      final text = paragraph.text.toPlainText();
      if (text.trim().isEmpty) continue;
      final box = paragraph.size;
      if (paragraph.didExceedMaxLines) {
        cuts++;
        debugPrint('CORTE[contratos_lista] "$text" largura=${box.width}');
      }
    }
    debugPrint('CORTES[contratos_lista] = $cuts');
    expect(cuts, 0);

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('shots_secundarias/12_contratos_lista_430x932.png'),
    );
  });
}
