/// Iniciais do operador exibidas no botão de perfil da Agenda.
///
/// A Agenda não tem um cadastro de "usuário": o perfil existente é o da
/// EMPRESA (`company_profile.trade_name`). O botão mostra as iniciais desse
/// nome — "MARCELO PP FESTAS & EVENTOS" → **MP**, como na referência aprovada
/// (botão real com as iniciais, nunca um boneco decorativo).
///
/// Regras (determinísticas, sem inventar dado):
///   • palavras vazias, conectivos ("&", "E") e sufixos societários
///     ("ME", "LTDA", "EIRELI") são ignorados;
///   • até duas palavras nominais → primeira letra de cada uma;
///   • uma única palavra → as duas primeiras letras (ex.: "OPPER" → "OP").
library;

const Set<String> _ignoredWords = {
  '&',
  'e',
  'me',
  'mei',
  'ltda',
  'eireli',
  'sa',
  's/a',
};

String? operatorInitialsFromTradeName(String? tradeName) {
  final name = tradeName?.trim();
  if (name == null || name.isEmpty) return null;

  final words = name
      .split(RegExp(r'\s+'))
      .map((word) => word.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ]'), ''))
      .where((word) => word.isNotEmpty)
      .where((word) => !_ignoredWords.contains(word.toLowerCase()))
      .toList(growable: false);
  if (words.isEmpty) return null;

  if (words.length == 1) {
    final single = words.first;
    return single.length == 1
        ? single.toUpperCase()
        : single.substring(0, 2).toUpperCase();
  }

  return (words[0][0] + words[1][0]).toUpperCase();
}
