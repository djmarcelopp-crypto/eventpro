import '../../domain/play_conversation/play_conversation.dart';
import '../../domain/play_response_builder/play_response_builder.dart';
import '../../domain/tool_registry/tool_registry.dart';
import '../../services/assistant_capabilities.dart';

/// Renders the deterministic content of a turn the way a person would say it.
///
/// Replaces the legacy "cognitive dump" for the conversation surface: no
/// "Interpretei como…", no capability flags, no "Limitações de contexto" block
/// and no "Nenhuma ação automática foi executada" boilerplate. What survives is
/// what a DJ would actually say out loud — the summary, the highlights, the
/// cross-module read, the copilot headline — plus the one genuinely useful
/// limitation, if any.
///
/// The blueprint and the view models are still built exactly as before; only
/// the phrasing changes. Nothing is hidden that the user asked for, and nothing
/// is invented.
class PlayNaturalReplyComposer {
  const PlayNaturalReplyComposer();

  /// Sentences that must never appear in a user-facing reply. Kept here so the
  /// behaviour tests assert against one authoritative list instead of scattered
  /// strings.
  static const List<String> forbiddenFragments = [
    'interpretei como',
    'intenção não identificada',
    'nenhuma ação automática',
    'limitações de contexto',
    'limitação:',
    'fontes presentes',
    'não está habilitado',
    'cancommercialcopilot',
    'caneventbrain',
    'caneventpreparation',
    'candailyoperations',
    'caneventlifecycle',
    'canproposalcopilot',
    'canoperationalintelligence',
    'canmultimodalintelligence',
    '=false',
    '=true',
    'minha recomendação:',
    'base:',
  ];

  /// Composes the reply from the blocks the turn really produced.
  ///
  /// [highlights] are already-phrased sentences extracted from the copilots
  /// (headline, executive summary, readiness…). [quoteSummaryBody] is the
  /// structured quote answer. [limitation] is the free-text note, passed
  /// through [PlayLimitationPhraser] before it can reach the user.
  ///
  /// [capabilities] and [sourceText] feed the fallback: when the turn has no
  /// content, what the user reads is built from the real capability catalogue
  /// instead of the old generic "não tenho essa informação".
  String compose({
    String? quoteSummaryBody,
    PlayResponseBlueprint? blueprint,
    List<String> highlights = const [],
    String? limitation,
    AssistantCapabilities? capabilities,
    String? sourceText,
  }) {
    final buffer = StringBuffer();
    final seen = <String>{};
    var wrote = false;

    bool claim(String text) => seen.add(_key(text));

    /// Every line is humanized *before* the duplicate check, so the same fact
    /// labelled differently by two upstream modules ("Análise do material:" and
    /// "Multimodal:") collapses into one sentence.
    String? line(String? text) => PlayTechnicalCopyPhraser.humanize(text);

    final quote = line(quoteSummaryBody);
    if (quote != null && quote.isNotEmpty && claim(quote)) {
      buffer.writeln(quote);
      wrote = true;
    }

    for (final highlight in highlights) {
      final text = line(highlight);
      if (text == null || text.isEmpty || !claim(text)) continue;
      buffer.writeln(text);
      wrote = true;
    }

    if (blueprint != null && !blueprint.empty) {
      for (final section in blueprint.sections) {
        // Limitations are internal bookkeeping: phrased (or dropped) below,
        // never dumped as a labelled block.
        if (section.kind == PlayResponseSectionKind.limitations) continue;
        if (section.items.isEmpty) continue;
        final fresh = <String>[];
        for (final item in section.items) {
          final humanized = line(item.content);
          if (humanized == null || humanized.isEmpty) continue;
          if (!claim(humanized)) continue;
          fresh.add(humanized);
        }
        if (fresh.isEmpty) continue;
        if (section.kind != PlayResponseSectionKind.summary) {
          buffer.writeln(section.kind.labelPt);
        }
        for (final content in fresh.take(_maxItemsPerSection)) {
          buffer.writeln('· $content');
        }
        wrote = true;
      }
    }

    final note = line(PlayLimitationPhraser.forFreeText(limitation));
    if (note != null && note.isNotEmpty && claim(note)) {
      buffer.writeln(note);
      wrote = true;
    }

    if (!wrote) {
      return const PlayConversationalFallback().compose(
        capabilities: capabilities ?? const AssistantCapabilities(),
        sourceText: sourceText,
      );
    }
    return buffer.toString().trim();
  }

  /// Kept for the behaviour helper: the generic sentence CP-1 replaced.
  ///
  /// Nothing emits it any more — the fallback is built from the capability
  /// catalogue — but the assertion "the reply did not fall into the generic
  /// fallback" stays meaningful, so the string survives as the reference the
  /// tests compare against.
  static const String nothingToSay =
      'Ainda não tenho essa informação por aqui. Me diz de outro jeito — ou '
      'pergunta sobre sua agenda, clientes ou orçamentos, que eu consulte para '
      'você.';

  static const int _maxItemsPerSection = 8;

  static String _key(String text) {
    return normalizeResponseContent(text.replaceFirst(RegExp(r'^·\s*'), ''));
  }
}
