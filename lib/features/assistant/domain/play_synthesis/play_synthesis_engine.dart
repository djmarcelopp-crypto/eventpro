import 'dart:convert';

import 'play_synthesis.dart';

/// C4 — synthesis provider abstraction.
///
/// The local engine implements this contract. A future external language model
/// would implement the same interface behind a provider — never embedding
/// credentials in the app.
abstract interface class PlaySynthesisEngine {
  PlaySynthesisResponse synthesize(PlaySynthesisInput input);
}

/// C4 — pure, deterministic synthesis engine.
///
/// Composes a [PlaySynthesisResponse] from a [PlaySynthesisInput]. No LLM is
/// simulated: the reply is assembled from real, evidence-based facts. This is
/// the local mechanism used while no external language model is connected.
class LocalPlaySynthesisEngine implements PlaySynthesisEngine {
  const LocalPlaySynthesisEngine();

  @override
  PlaySynthesisResponse synthesize(PlaySynthesisInput input) {
    switch (input.kind) {
      case PlaySynthesisKind.answered:
        return _answered(input);
      case PlaySynthesisKind.emptyResults:
        return _empty(input);
      case PlaySynthesisKind.conflict:
        return _conflict(input);
      case PlaySynthesisKind.clarification:
        return _clarification(input);
      case PlaySynthesisKind.unsupported:
        return _unsupported(input);
      case PlaySynthesisKind.error:
        return _error(input);
    }
  }

  PlaySynthesisResponse _answered(PlaySynthesisInput input) {
    final sections = input.sections
        .map(
          (s) => PlaySynthesisSection(
            id: s.id,
            title: s.title,
            items: s.items.map(_toItem).toList(growable: false),
          ),
        )
        .toList(growable: false);
    final flatItems = input.items.map(_toItem).toList(growable: false);
    return PlaySynthesisResponse(
      kind: PlaySynthesisKind.answered,
      summary: input.summary?.trim() ?? '',
      sections: sections,
      items: flatItems,
      alerts: input.alerts,
      recommendations: input.recommendations,
    );
  }

  PlaySynthesisItem _toItem(PlaySynthesisItemView v) => PlaySynthesisItem(
    id: v.id,
    module: v.content,
    content: v.content,
    title: v.title,
    detail: v.detail,
    sortRank: v.sortRank,
    conflict: v.conflict,
  );

  PlaySynthesisResponse _empty(PlaySynthesisInput input) =>
      PlaySynthesisResponse(
        kind: PlaySynthesisKind.emptyResults,
        summary:
            input.summary?.trim() ??
            'Não encontrei resultados para essa consulta.',
      );

  PlaySynthesisResponse _conflict(
    PlaySynthesisInput input,
  ) => PlaySynthesisResponse(
    kind: PlaySynthesisKind.conflict,
    summary:
        input.summary?.trim() ??
        'Encontrei informações divergentes e não posso assumir qual está correta.',
    alerts: input.alerts,
    recommendations: input.recommendations,
    followUp: input.followUpQuestion != null
        ? PlaySynthesisFollowUp(
            id: 'conflict-follow-up',
            question: input.followUpQuestion!,
          )
        : null,
  );

  PlaySynthesisResponse _clarification(PlaySynthesisInput input) {
    final question =
        input.followUpQuestion?.trim() ?? 'Qual evento você quer verificar?';
    return PlaySynthesisResponse(
      kind: PlaySynthesisKind.clarification,
      summary:
          input.summary?.trim() ?? 'Claro. Para te ajudar com mais precisão:',
      followUp: PlaySynthesisFollowUp(id: 'clarification', question: question),
    );
  }

  PlaySynthesisResponse _unsupported(
    PlaySynthesisInput input,
  ) => PlaySynthesisResponse(
    kind: PlaySynthesisKind.unsupported,
    summary:
        input.summary?.trim() ??
        'Ainda não consigo executar essa solicitação. Posso consultar dados do OPPER PRO para você — por exemplo, agenda, orçamentos, clientes e catálogo.',
  );

  PlaySynthesisResponse _error(PlaySynthesisInput input) =>
      PlaySynthesisResponse(
        kind: PlaySynthesisKind.error,
        summary:
            input.summary?.trim() ??
            'Tive um problema ao consultar essa informação. Tente novamente.',
      );

  /// Deterministic fingerprint of a synthesized response — used to prove that
  /// the local synthesis produces identical output for identical input.
  String fingerprint(PlaySynthesisInput input) =>
      jsonEncode(synthesize(input).toDeterministicMap());
}
