/// Turns the pipeline's internal vocabulary into conversation language.
///
/// The copilots and the orchestrator describe themselves with codes that make
/// sense inside the system: analysis statuses in English and uppercase
/// (`NEEDS_CONFIRMATION`), module ids as a prefix (`Multimodal: …`) and
/// bookkeeping assignments (`proposal=40`). Those strings are useful in debug
/// panels; in the conversation they read like a robot.
///
/// This phraser is intentionally conservative: it only rewrites what it
/// recognises and never touches free text. Anything it cannot translate stays
/// exactly as it came in, because inventing meaning is worse than showing the
/// original sentence.
abstract final class PlayTechnicalCopyPhraser {
  /// Analysis statuses that leak from the multimodal/lifecycle engines.
  static const Map<String, String> statusCodes = {
    'NEEDS_CONFIRMATION': 'precisa de confirmação',
    'ANALYZED': 'analisado',
    'PENDING': 'pendente',
    'UNSUPPORTED': 'não suportado',
    'FAILED': 'falhou',
    'EMPTY': 'sem dados',
  };

  /// Module ids used as a sentence prefix (`Multimodal: NEEDS_CONFIRMATION`).
  static const Map<String, String> moduleLabels = {
    'multimodal': 'Análise do material',
    'commercial': 'Situação comercial',
    'operational': 'Operação',
    'executive timeline': 'Linha do tempo',
    'cross module insights': 'Relações entre módulos',
    'preparation': 'Preparação do evento',
    'daily operations': 'Operação do dia',
    'event brain': 'Leitura do evento',
    'proposal': 'Proposta',
    'lifecycle': 'Fase do evento',
  };

  /// Short internal keys that lead an assignment (`proposal=40`).
  static const Map<String, String> assignmentKeys = {
    'proposal': 'Prontidão da proposta',
    'readiness': 'Prontidão',
    'eventoshoje': 'Eventos hoje',
    'eventos hoje': 'Eventos hoje',
    'riscos': 'Riscos',
    'pendencias': 'Pendências',
  };

  static final RegExp _modulePrefix = RegExp(r'^([^:=]{2,40}):\s*(.+)$');
  static final RegExp _assignment = RegExp(r'^([A-Za-zÀ-ÿ_]+)\s*=\s*(.+)$');
  static final RegExp _spaces = RegExp(r'\s{2,}');

  /// Human sentence for [text], or null when nothing readable is left.
  ///
  /// Used by the natural reply composer before a line is written and before
  /// duplicates are collapsed, so the same fact never appears twice just
  /// because two upstream modules labelled it differently.
  static String? humanize(String? text) {
    final trimmed = text?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;

    var out = _replaceStatusCodes(trimmed);
    out = _replaceAssignment(out);
    out = _replaceModulePrefix(out);
    out = out.replaceAll(_spaces, ' ').trim();
    if (out.isEmpty) return null;
    return out;
  }

  static String _replaceStatusCodes(String text) {
    var out = text;
    for (final entry in statusCodes.entries) {
      out = out.replaceAll(
        RegExp('\\b${RegExp.escape(entry.key)}\\b'),
        entry.value,
      );
    }
    return out;
  }

  /// `proposal=40` → `Prontidão da proposta: 40`.
  static String _replaceAssignment(String text) {
    final match = _assignment.firstMatch(text);
    if (match == null) return text;
    final hint = match.group(1)!;
    final label = _assignmentLabel(hint) ?? hint;
    return '$label: ${match.group(2)!.trim()}';
  }

  static String? _assignmentLabel(String hint) =>
      assignmentKeys[hint.toLowerCase().replaceAll('_', '')];

  /// `Multimodal: precisa de confirmação` → `Análise do material: …`.
  ///
  /// Only the prefix is rewritten, and only when it matches a known module —
  /// a sentence such as `Pendência: falta energia` is left untouched.
  static String _replaceModulePrefix(String text) {
    final match = _modulePrefix.firstMatch(text);
    if (match == null) return text;
    final hint = match.group(1)!.trim();
    final label = moduleLabels[hint.toLowerCase()];
    if (label == null) return text;
    return '$label: ${match.group(2)!.trim()}';
  }
}
