// D1.4 — prova na TELA: um registro real do banco aparece no OPPER PRO e fica
// em "Aguardando aprovação", com o botão de envio humano ao lado.
//
// Por que não há HTTP aqui: `testWidgets` substitui o `HttpClient` do Dart por
// um dublê que devolve 400 — rede real é impossível nesse contexto, por
// construção do `flutter_test` (não é limitação do app). Então a divisão da
// evidência é:
//
//   * HTTP real + Drift + aprovação + envio → `app_loop_test.dart`;
//   * renderização da tela com linha REAL do banco → este teste;
//   * clique em "Aprovar e enviar" → `test/features/whatsapp/
//     whatsapp_screen_approval_test.dart` (notifier falso, mas caminho de UI
//     real: key, feedback, estado).
//
// Juntos cobrem o laço inteiro sem simular a parte que importa.
//
//   flutter test tool/whatsapp_test/app_screen_test.dart

import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/theme/app_theme.dart';
import 'package:eventpro/features/whatsapp/data/repositories/drift_whatsapp_interaction_repository.dart';
import 'package:eventpro/features/whatsapp/data/whatsapp_bridge_client.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_resolution.dart';
import 'package:eventpro/features/whatsapp/providers/whatsapp_inbox_service_provider.dart';
import 'package:eventpro/features/whatsapp/providers/whatsapp_interaction_repository_provider.dart';
import 'package:eventpro/features/whatsapp/providers/whatsapp_manual_approval_provider.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_client_resolver.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_inbox_service.dart';
import 'package:eventpro/features/whatsapp/services/whatsapp_response_builder.dart';
import 'package:eventpro/features/whatsapp/whatsapp_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _StubResolver implements WhatsAppClientResolver {
  @override
  Future<WhatsAppClientResolution> resolve({required String phone}) async {
    return const WhatsAppClientResolution(
      kind: WhatsAppClientResolutionKind.identifiedNoQuote,
    );
  }
}

class _ManualApprovalAlwaysOn extends WhatsAppManualApprovalEnabledNotifier {
  @override
  bool build() => true;
}

void main() {
  const recipient = '5551999998888';
  const text = 'Boa tarde, gostaria de um orçamento para 200 pessoas';
  const draft = 'Olá! Este é o atendimento do OPPER PRO. '
      'Para eu ajudá-lo, informe o nome do evento e a data.';

  testWidgets(
    'D1.4 — registro real do banco aparece na tela aguardando aprovação',
    (tester) async {
      late Directory tempDir;
      late AppDatabase database;
      late DriftWhatsAppInteractionRepository repository;
      late WhatsAppInboxService service;

      // I/O real (arquivo + banco) sempre em runAsync: o relógio do
      // testWidgets é falso e travaria o await.
      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('wa_screen_');
        database = AppDatabase.forTesting(File('${tempDir.path}/eventpro.sqlite'));
        repository = DriftWhatsAppInteractionRepository(database);

        // Mesma forma de linha que o sync grava ao receber da Meta.
        final now = DateTime.now();
        await repository.upsert(
          WhatsAppInteraction(
            id: 'wa-screen-001',
            wamid: 'wamid.SCREEN-001',
            direction: WhatsAppInteractionDirection.inbound,
            contactIdentifier: recipient,
            messageType: 'text',
            content: text,
            status: WhatsAppInteractionStatus.awaitingApproval,
            replyContent: draft,
            createdAt: now,
            updatedAt: now,
          ),
        );

        service = WhatsAppInboxService(
          // Cliente real, mas nenhuma chamada é feita nesta prova.
          bridge: WhatsAppBridgeClient(
            http: http.Client(),
            endpoint: 'http://127.0.0.1:1',
            apiKey: 'nao-usado',
          ),
          resolver: _StubResolver(),
          responseBuilder: const WhatsAppResponseBuilder(),
          interactions: repository,
        );
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            whatsappInteractionRepositoryProvider.overrideWithValue(repository),
            whatsappInboxServiceProvider.overrideWithValue(service),
            whatsappManualApprovalEnabledProvider.overrideWith(
              _ManualApprovalAlwaysOn.new,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const WhatsAppScreen(),
          ),
        ),
      );
      // O notifier da tela carrega do banco de forma assíncrona. Sob relógio
      // falso esse await nunca avança — é preciso deixar o I/O real correr
      // dentro de runAsync e só então bombear o frame.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      // A tela tem indicador animado: pumpAndSettle nunca retornaria.
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }

      expect(find.text(text), findsOneWidget,
          reason: 'mensagem recebida não apareceu no OPPER PRO');
      expect(find.textContaining('Aguardando aprovação'), findsOneWidget,
          reason: 'a tela não exige aprovação humana');
      expect(find.text('Aprovar e enviar'), findsOneWidget);
      expect(
        find.byKey(const Key('whatsapp_approve_wa-screen-001')),
        findsOneWidget,
        reason: 'botão de aprovação não está ligado a este registro',
      );

      // O rascunho existe, mas nada foi enviado.
      await tester.runAsync(() async {
        final stored = await repository.findByWamid('wamid.SCREEN-001');
        expect(stored!.sentAt, isNull, reason: 'enviou sem aprovação manual');
        expect(stored.status, WhatsAppInteractionStatus.awaitingApproval);
        await database.close();
        await tempDir.delete(recursive: true);
      });

      expect(tester.takeException(), isNull);
    },
  );
}
