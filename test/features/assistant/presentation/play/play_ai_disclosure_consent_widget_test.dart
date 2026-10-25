import 'package:eventpro/features/assistant/domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import 'package:eventpro/features/assistant/presentation/play/play_view_models.dart';
import 'package:eventpro/features/assistant/presentation/play/play_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-022 AI Consent widgets', () {
    testWidgets('1 CTA Revisar uso de IA visible', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentReviewButton(
              messageId: 'm1',
              model: const PlayAiConsentViewModel(
                enabled: true,
                statusLabel: 'Disclosure pronto',
                canAuthorize: true,
              ),
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.text('Revisar uso de IA'), findsOneWidget);
    });

    testWidgets('2 dialog shows title and no-send warning', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (_) => PlayAiConsentTransparencyDialog(
                        model: PlayAiConsentViewModel(
                          enabled: true,
                          statusLabel: 'Disclosure pronto',
                          canAuthorize: true,
                          canDeny: true,
                          providerLabel: 'Mock local OPPER PRO',
                          modelLabel: 'Modelo mock local v1',
                          processorLabel: 'Runtime local OPPER PRO',
                          regionLabel: 'Dispositivo local',
                          retentionLabel: 'Sem retenção',
                          trainingLabel: 'Treinamento desabilitado',
                          transparencyLines: const [
                            'Nenhum dado será enviado nesta etapa.',
                          ],
                        ),
                      ),
                    );
                  },
                  child: const Text('open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Como o DJ PRO AI usará IA'), findsWidgets);
      expect(find.text('Nenhum dado será enviado nesta etapa.'), findsWidgets);
      expect(find.text('Autorizar uma vez'), findsOneWidget);
      expect(find.text('Não autorizar'), findsOneWidget);
      expect(find.textContaining('completion'), findsNothing);
    });

    testWidgets('3 authorize disabled when cannot authorize', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: const PlayAiConsentViewModel(
                enabled: true,
                statusLabel: 'Destino obrigatório',
                canAuthorize: false,
                blockReason: 'Destino de IA não configurado.',
              ),
            ),
          ),
        ),
      );
      final authorize = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Autorizar uma vez'),
      );
      expect(authorize.onPressed, isNull);
      expect(find.text('Destino de IA não configurado.'), findsOneWidget);
    });

    testWidgets('4 revoke visible when canRevoke', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: const PlayAiConsentViewModel(
                enabled: true,
                statusLabel: 'Consentimento concedido',
                canAuthorize: false,
                canRevoke: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Revogar autorização'), findsOneWidget);
    });

    testWidgets('5 debug panel shows opaque ids only', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentDebugPanel(
              model: PlayAiConsentDebugViewModel(
                enabled: true,
                statusLabel: 'Disclosure pronto',
                disclosureId: 'paim|aaaaaaaaaaaaaaaa',
                destinationId: 'paid|bbbbbbbbbbbbbbbb',
                packId: 'pgcp|cccccccccccccccc',
                generation: 2,
                remainingUses: 0,
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('paim|'), findsOneWidget);
      expect(find.textContaining('causesTransmission: false'), findsOneWidget);
      expect(find.textContaining('invokesProvider: false'), findsOneWidget);
    });

    testWidgets('6 CTA hidden when model disabled', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentReviewButton(
              messageId: 'm1',
              model: PlayAiConsentViewModel(enabled: false),
            ),
          ),
        ),
      );
      expect(find.text('Revisar uso de IA'), findsNothing);
    });

    testWidgets('7 deny callback fires', (tester) async {
      var denied = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: const PlayAiConsentViewModel(
                enabled: true,
                canAuthorize: true,
                canDeny: true,
              ),
              onDeny: () => denied = true,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Não autorizar'));
      await tester.pumpAndSettle();
      expect(denied, isTrue);
    });

    testWidgets('8 authorize callback fires when enabled', (tester) async {
      var granted = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: const PlayAiConsentViewModel(
                enabled: true,
                canAuthorize: true,
                canDeny: true,
              ),
              onAuthorizeOnce: () => granted = true,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Autorizar uma vez'));
      await tester.pumpAndSettle();
      expect(granted, isTrue);
    });

    testWidgets('9 semantics label on CTA', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentReviewButton(
              messageId: 'm1',
              model: const PlayAiConsentViewModel(enabled: true),
              onPressed: () {},
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Revisar uso de IA'), findsWidgets);
    });

    testWidgets('10 overflow safe dialog scroll', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(
                enabled: true,
                canAuthorize: true,
                transparencyLines: List.generate(
                  40,
                  (i) => 'Linha de transparência número $i',
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsWidgets);
    });

    testWidgets('11 view model from destinationRequired', (tester) async {
      final vm = PlayAiConsentViewModel.fromResult(
        PlayAiConsentResult(
          status: PlayAiConsentStatus.destinationRequired,
          observation: const PlayAiConsentObservation(
            aiDisclosuresPrepared: 0,
            aiDisclosurePrerequisiteFailures: 0,
            aiDestinationRequired: 1,
            aiDestinationIneligible: 0,
            aiConsentFallbacks: 0,
            aiDisclosuresViewed: 0,
            aiConsentGranted: 0,
            aiConsentDenied: 0,
            aiConsentRevoked: 0,
            aiConsentInvalidated: 0,
          ),
        ),
        enabled: true,
      );
      expect(vm.canAuthorize, isFalse);
      expect(vm.blockReason, isNotNull);
    });

    testWidgets('12 unique use warning present', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(enabled: true),
            ),
          ),
        ),
      );
      expect(
        find.text('A autorização vale para um único uso futuro.'),
        findsOneWidget,
      );
    });
    testWidgets('13 after grant only revoke no deny', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(
                enabled: true,
                canAuthorize: false,
                canDeny: false,
                canRevoke: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Não autorizar'), findsNothing);
      expect(find.text('Revogar autorização'), findsOneWidget);
      expect(find.text('Autorizar uma vez'), findsNothing);
    });

    testWidgets('14 shows Provedor Modelo Processador', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: PlayAiConsentTransparencyDialog(
              model: PlayAiConsentViewModel(
                enabled: true,
                canAuthorize: true,
                canDeny: true,
                providerLabel: 'Mock local OPPER PRO',
                modelLabel: 'Modelo mock local v1',
                processorLabel: 'Runtime local OPPER PRO',
              ),
            ),
          ),
        ),
      );
      expect(find.text('Provedor: Mock local OPPER PRO'), findsOneWidget);
      expect(find.text('Modelo: Modelo mock local v1'), findsOneWidget);
      expect(find.text('Processador: Runtime local OPPER PRO'), findsOneWidget);
      expect(find.textContaining('Provedor remoto aprovado'), findsNothing);
      expect(find.textContaining('Acme'), findsNothing);
    });
  });

  testWidgets('FEATURE-024 smoke label presence', (tester) async {
    // Inventory touch: consumed/preparationConsumed labels exist for UI binding.
    expect(PlayAiConsentStatus.consentConsumed.labelPt.isNotEmpty, isTrue);
  });
}
