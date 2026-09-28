/// Turns internal limitation bookkeeping into language a user can read.
///
/// The ERP pipeline records limitations to explain *itself* — which source was
/// planned but not delivered, that context was insufficient, that a module is
/// not integrated yet. Those notes are diagnostics: they belong to logs and
/// debug panels, never to the conversation.
///
/// [code] is the stable discriminator. A limitation without a natural sentence
/// is simply not shown — the reply composer already answers what it can.
abstract class PlayLimitationPhraser {
  /// Codes that describe the pipeline's own state rather than a fact about the
  /// company. Always silent in the conversation.
  static const Set<String> internalCodes = {
    'insufficient_context',
    'timeline_unavailable',
    'cross_module_unavailable',
    'evidence_unavailable',
    'continuation_unavailable',
  };

  /// Fragments that betray internal vocabulary. A free-text limitation that
  /// contains any of them is not shown.
  static const List<String> _internalFragments = [
    '=false',
    '=true',
    'canevent',
    'canplay',
    'canuse',
    'canexecute',
    'canplan',
    'capability_missing',
    'intenção',
    'intencao',
    'intenttype',
    'blueprint',
    'correlationid',
    'módulo:',
    'modulo:',
    'status:',
    'registros:',
  ];

  /// Natural sentence for a known limitation [code], or null when the
  /// limitation must stay internal.
  static String? forCode(String code) {
    if (internalCodes.contains(code)) return null;
    return null;
  }

  /// Natural sentence for a free-text limitation (e.g. a multimodal note).
  ///
  /// Returns null when the text carries internal vocabulary.
  static String? forFreeText(String? text) {
    final trimmed = text?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final folded = trimmed.toLowerCase();
    for (final fragment in _internalFragments) {
      if (folded.contains(fragment)) return null;
    }
    return trimmed;
  }
}
