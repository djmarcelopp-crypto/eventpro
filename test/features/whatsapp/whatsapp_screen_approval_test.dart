import 'package:eventpro/features/whatsapp/models/whatsapp_approval_result.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_sync_result.dart';
import 'package:eventpro/features/whatsapp/providers/whatsapp_inbox_provider.dart';
import 'package:eventpro/features/whatsapp/whatsapp_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Notifier de teste: evita banco, rede e timer, e grava as aprovações.
class _FakeInboxNotifier extends WhatsAppInboxNotifier {
  _FakeInboxNotifier(this.initial);

  final WhatsAppInboxState initial;
  final List<String> approved = [];
  final List<String> discarded = [];

  @override
  Future<WhatsAppInboxState> build() async => initial;

  @override
  Future<WhatsAppApprovalResult> approve(
    String interactionId, {
    String? text,
  }) async {
    approved.add(interactionId);
    return WhatsAppApprovalResult(
      outcome: WhatsAppApprovalOutcome.sent,
      interactionId: interactionId,
    );
  }

  @override
  Future<WhatsAppApprovalResult> discard(String interactionId) async {
    discarded.add(interactionId);
    return WhatsAppApprovalResult(
      outcome: WhatsAppApprovalOutcome.discarded,
      interactionId: interactionId,
    );
  }
}

WhatsAppInteraction _draft({
  String id = 'draft-1',
  required DateTime createdAt,
  String content = 'Olá, preciso de um orçamento',
  String reply = 'Olá Maria, identifiquei seu cadastro.',
}) {
  return WhatsAppInteraction(
    id: id,
    wamid: 'wamid-$id',
    direction: WhatsAppInteractionDirection.inbound,
    contactIdentifier: '556792572033',
    messageType: 'text',
    content: content,
    status: WhatsAppInteractionStatus.awaitingApproval,
    replyContent: reply,
    createdAt: createdAt,
    updatedAt: createdAt,
  );
}

Future<_FakeInboxNotifier> _pump(
  WidgetTester tester,
  WhatsAppInboxState state,
) async {
  late _FakeInboxNotifier notifier;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        whatsappInboxProvider.overrideWith(() {
          notifier = _FakeInboxNotifier(state);
          return notifier;
        }),
      ],
      child: const MaterialApp(home: WhatsAppScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return notifier;
}

void main() {
  group('D1.1 — tela WhatsApp com aprovação manual', () {
    testWidgets('mostra o rascunho e não envia sem clique', (tester) async {
      final now = DateTime.now();
      await _pump(
        tester,
        WhatsAppInboxState(
          interactions: [_draft(createdAt: now)],
          lastSync: const WhatsAppSyncResult(
            fetched: 1,
            processed: 1,
            replied: 0,
            failed: 0,
            skippedDuplicates: 0,
            drafted: 1,
          ),
        ),
      );

      expect(
        find.byKey(const Key('whatsapp_pending_approvals')),
        findsOneWidget,
      );
      expect(find.textContaining('Aguardando aprovação (1)'), findsOneWidget);
      expect(find.textContaining('Nada foi enviado'), findsOneWidget);
      expect(
        find.textContaining('1 aguardando aprovação'),
        findsOneWidget,
        reason: 'o resumo precisa deixar claro que nada foi enviado',
      );
      expect(find.text('Aprovar e enviar'), findsOneWidget);
    });

    testWidgets('Aprovar e enviar aciona o envio do rascunho', (tester) async {
      final notifier = await _pump(
        tester,
        WhatsAppInboxState(interactions: [_draft(createdAt: DateTime.now())]),
      );

      final approve = find.byKey(const Key('whatsapp_approve_draft-1'));
      await tester.ensureVisible(approve);
      await tester.pumpAndSettle();
      await tester.tap(approve);
      await tester.pumpAndSettle();

      expect(notifier.approved, ['draft-1']);
      expect(find.text('Resposta enviada.'), findsOneWidget);
    });

    testWidgets('Descartar não envia e limpa a pendência', (tester) async {
      final notifier = await _pump(
        tester,
        WhatsAppInboxState(interactions: [_draft(createdAt: DateTime.now())]),
      );

      final discard = find.byKey(const Key('whatsapp_discard_draft-1'));
      await tester.ensureVisible(discard);
      await tester.pumpAndSettle();
      await tester.tap(discard);
      await tester.pumpAndSettle();

      expect(notifier.discarded, ['draft-1']);
      expect(notifier.approved, isEmpty);
    });

    testWidgets('rascunho fora da janela de 24 h tem o envio bloqueado',
        (tester) async {
      await _pump(
        tester,
        WhatsAppInboxState(
          interactions: [
            _draft(
              createdAt: DateTime.now().subtract(const Duration(hours: 25)),
            ),
          ],
        ),
      );

      expect(
        find.textContaining('Janela de 24 h expirada'),
        findsOneWidget,
      );
      final button = tester.widget<FilledButton>(
        find.byKey(const Key('whatsapp_approve_draft-1')),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('sem rascunhos a seção não aparece', (tester) async {
      await _pump(tester, const WhatsAppInboxState());

      expect(
        find.byKey(const Key('whatsapp_pending_approvals')),
        findsNothing,
      );
      expect(
        find.textContaining('Nenhuma interação WhatsApp registrada ainda.'),
        findsOneWidget,
      );
    });
  });
}
