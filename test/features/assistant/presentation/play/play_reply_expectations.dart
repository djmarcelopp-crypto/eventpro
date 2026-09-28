import 'package:eventpro/features/assistant/domain/tool_registry/tool_registry.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:flutter_test/flutter_test.dart';

/// FASE CONVERSACIONAL — expectativas de fala do DJ PRO AI num lugar só.
///
/// Antes, cada teste cobria a conversa verificando a *forma antiga* da resposta:
/// o rótulo de intenção ("Interpretei como…"), o nome interno do módulo
/// ("Proposal Copilot", "Lifecycle") e o aviso fixo "Nenhuma ação automática foi
/// executada". A conversa passou a falar como gente, então o que precisa ser
/// garantido agora é o que o usuário lê de verdade:
///
/// * a resposta existe e tem conteúdo;
/// * nenhum jargão interno aparece;
/// * o turno nunca anuncia alteração no ERP.
///
/// A lista de jargões vem do próprio composer, então o teste falha junto com a
/// implementação caso um termo técnico volte a vazar.
void expectConversationalReply(String text, {String? reason}) {
  expect(text.trim(), isNotEmpty, reason: reason);
  final folded = text.toLowerCase();
  for (final fragment in PlayNaturalReplyComposer.forbiddenFragments) {
    expect(
      folded,
      isNot(contains(fragment)),
      reason:
          'jargão "$fragment" na resposta'
          '${reason == null ? '' : ' ($reason)'}: $text',
    );
  }
  expect(
    folded,
    isNot(contains('erp alterado')),
    reason: 'nenhum turno de conversa pode anunciar alteração no ERP',
  );
}

/// A resposta trouxe o conteúdo do turno — não caiu no "não tenho isso".
///
/// Substitui as verificações que exigiam o nome interno do módulo
/// ("momento menciona Event Brain"): o que importa é que o assunto do módulo
/// chegou à conversa, com palavras que uma pessoa usaria.
void expectReplyHasSubstance(String text, {String? reason}) {
  expectConversationalReply(text, reason: reason);
  expect(
    PlayConversationalFallback.isFallback(text),
    isFalse,
    reason:
        'a resposta caiu no fallback'
        '${reason == null ? '' : ' ($reason)'}',
  );
}
