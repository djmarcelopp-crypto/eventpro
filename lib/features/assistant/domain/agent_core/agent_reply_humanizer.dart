/// Limpa a resposta que veio do modelo antes de ela chegar ao usuário.
///
/// O modelo é bom de conteúdo e ruim de apresentação: quando recebe uma lista
/// de orçamentos ele devolve uma tabela markdown, quando quer destacar algo
/// devolve `**negrito**`, e às vezes abre com um `### Título`. O dono da
/// empresa não está lendo um relatório — está conversando. Este normalizador
/// é determinístico e **não interpreta nem reescreve o conteúdo**: ele só
/// troca a forma (tabela → linhas, `**x**` → `x`), preservando cada informação
/// e cada número que o modelo devolveu.
abstract final class AgentReplyHumanizer {
  /// Linha de tabela markdown: começa e termina com `|`.
  static final RegExp _tableRow = RegExp(r'^\|.*\|$');

  /// Separador de tabela (`|---|---|`, `| :-- | --: |`). Exige ao menos um `-`
  /// para não engolir uma linha vazia de pipes.
  static final RegExp _tableDivider = RegExp(r'^[\s|:-]*-[\s|:-]*$');

  /// Régua horizontal (`---`), que em conversa não significa nada.
  static final RegExp _horizontalRule = RegExp(r'^\s*[-*_]{3,}\s*$');

  static final RegExp _bold = RegExp(r'\*\*(.+?)\*\*', dotAll: true);
  static final RegExp _boldUnderscore = RegExp(r'__(.+?)__', dotAll: true);
  static final RegExp _inlineCode = RegExp(r'`([^`\n]+)`');
  static final RegExp _heading = RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true);
  static final RegExp _extraBlankLines = RegExp(r'\n{3,}');

  /// Devolve o texto pronto para a bolha de conversa.
  static String humanize(String raw) {
    final text = raw.replaceAll('\r\n', '\n').trim();
    if (text.isEmpty) return text;

    final lines = <String>[];
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        lines.add('');
        continue;
      }
      if (_horizontalRule.hasMatch(trimmed)) continue;
      if (_tableDivider.hasMatch(trimmed)) continue;
      if (_tableRow.hasMatch(trimmed)) {
        final cells = trimmed
            .split('|')
            .map((cell) => cell.trim())
            .where((cell) => cell.isNotEmpty)
            .toList();
        if (cells.isEmpty) continue;
        lines.add('• ${cells.join(' · ')}');
        continue;
      }
      lines.add(line);
    }

    var result = lines.join('\n');
    result = result.replaceAllMapped(_bold, (m) => m[1]!);
    result = result.replaceAllMapped(_boldUnderscore, (m) => m[1]!);
    result = result.replaceAllMapped(_inlineCode, (m) => m[1]!);
    result = result.replaceAll(_heading, '');
    result = result.replaceAll(_extraBlankLines, '\n\n');
    return result.trim();
  }
}
