// HARNESS DE EVIDÊNCIA — AÇÕES DO DETALHE DO CONTRATO EM 430×932.
//
// A captura do iPhone mostrou as três ações ("Editar contrato",
// "Pré-visualizar PDF", "Gerar PDF") dividindo a largura em três e quebrando
// palavra por palavra. Este harness repete o cenário na MESMA tela do aparelho
// (430×932, tema escuro real do app) e mede o que importa:
//
//   • cada rótulo em UMA linha (sem quebra);
//   • cada rótulo inteiro dentro do próprio botão;
//   • os três botões presentes, com "Gerar PDF" ainda preenchido.
//
// O harness monta o `ContractDetailScreen` com `AppTheme.darkTheme` — é o tema
// que o aparelho usa. (O helper de contratos não aplica tema e a captura sairia
// clara, diferente da tela real.)
//
// Rodar (e regravar a prévia):
//   flutter test test/evidence/contrato_detalhe_acoes_430_test.dart \
//     --update-goldens
import 'dart:io';

import 'package:eventpro/core/theme/app_theme.dart';
import 'package:eventpro/features/contracts/contract_detail_screen.dart';
import 'package:eventpro/features/contracts/models/contract_status.dart';
import 'package:eventpro/features/contracts/providers/contract_provider.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/contracts/contracts_test_helpers.dart';
import '../features/contracts/fakes/contracts_repository_test_overrides.dart';
import '../features/contracts/fakes/fake_contract_clause_library_repository.dart';
import '../features/contracts/fakes/fake_contract_clause_repository.dart';
import '../features/contracts/fakes/fake_contract_repository.dart';
import '../features/contracts/fakes/fake_contract_template_repository.dart';
import '../features/quotes/fakes/fake_quote_repository.dart';

Quote _quote() {
  final now = DateTime(2026, 10, 12, 9);
  return Quote(
    id: 'q1',
    number: 'ORC-2026-0016',
    status: QuoteStatus.approved,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.individual,
      displayName: 'Mariana Albuquerque',
      phone: '(11) 98765-4321',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Casamento Mariana e Rafael',
      date: DateTime(2026, 11, 21),
      guestCount: 180,
    ),
    items: const [],
    subtotalCents: 8900000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 8900000,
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
    // Sem a Inter a medição do ambiente de teste fica ~2× mais larga e acusa
    // cortes que não existem no aparelho.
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

  testWidgets('ações do contrato em uma linha de texto — 430x932', (
    tester,
  ) async {
    final quote = _quote();
    final container = ProviderContainer(
      overrides: [
        ...contractsRepositoryOverrides(
          contractRepository: FakeContractRepository(
            initialContracts: [
              buildTestContract(
                id: 'c1',
                quoteId: 'q1',
                contractNumber: 'CTR-2026-0001',
                status: ContractStatus.draft,
                generatedAt: DateTime(2026, 10, 10),
              ),
            ],
          ),
          templateRepository: FakeContractTemplateRepository(),
          quoteRepository: FakeQuoteRepository(initialQuotes: [quote]),
          clauseRepository: FakeContractClauseRepository(),
          clauseLibraryRepository: FakeContractClauseLibraryRepository(),
          clock: () => DateTime(2026, 10, 30, 12),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(contractProvider.future);
    container.read(quotesProvider.notifier).hydrate([quote]);

    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          locale: const Locale('pt', 'BR'),
          supportedLocales: const [Locale('pt', 'BR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const ContractDetailScreen(contractId: 'c1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Os três botões existem e são os mesmos de antes.
    for (final key in const [
      'contract_detail_edit',
      'contract_detail_preview_pdf',
      'contract_detail_generate_pdf',
    ]) {
      expect(find.byKey(Key(key)), findsOneWidget, reason: 'faltou $key');
    }

    // A tela é longa: rola até o bloco de ações. `jumpTo` no fim do conteúdo
    // deixa as três ações e a linha seguinte (Visualizar PDF / menu) inteiras
    // no enquadramento, sem depender do momentum de um gesto.
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();

    // Cada rótulo precisa caber inteiro, em UMA linha, dentro do botão.
    for (final entry in const {
      'contract_detail_edit': 'Editar contrato',
      'contract_detail_preview_pdf': 'Pré-visualizar PDF',
      'contract_detail_generate_pdf': 'Gerar PDF',
    }.entries) {
      final button = tester.getRect(find.byKey(Key(entry.key)));
      final label = find.descendant(
        of: find.byKey(Key(entry.key)),
        matching: find.text(entry.value),
      );
      expect(label, findsOneWidget, reason: 'rótulo de ${entry.key} ausente');
      final paragraph = tester.renderObject<RenderParagraph>(label);
      final textWidth = paragraph.getMaxIntrinsicWidth(double.infinity);
      debugPrint(
        'ACAO ${entry.key}: botão=${button.width.toStringAsFixed(1)} '
        'texto=${textWidth.toStringAsFixed(1)} '
        'caixa=${paragraph.size.width.toStringAsFixed(1)} '
        'altura=${paragraph.size.height.toStringAsFixed(1)} '
        'cortou=${paragraph.didExceedMaxLines}',
      );
      expect(
        paragraph.didExceedMaxLines,
        isFalse,
        reason: '${entry.value} excedeu as linhas: texto não cabe no botão',
      );
      expect(
        paragraph.size.width + 0.5,
        greaterThanOrEqualTo(textWidth),
        reason: '${entry.value} foi comprimido dentro do botão',
      );
      expect(
        paragraph.size.height,
        lessThan(paragraph.text.style!.fontSize! * 1.9),
        reason: '${entry.value} quebrou em mais de uma linha',
      );
    }

    for (final key in const [
      'contract_detail_edit',
      'contract_detail_preview_pdf',
      'contract_detail_generate_pdf',
      'contract_detail_view_pdf',
    ]) {
      final f = find.byKey(Key(key));
      if (f.evaluate().isEmpty) continue;
      debugPrint('POS $key ${tester.getRect(f)}');
    }

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
        'shots_secundarias/13_contrato_detalhe_acoes_430x932.png',
      ),
    );
  });
}
