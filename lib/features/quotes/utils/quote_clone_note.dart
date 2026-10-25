/// Observações de um orçamento **copiado** — texto que não envelhece.
///
/// Uma clonagem nasce de um pedido do usuário ("copie o ORC-2026-0006") e o
/// modelo costuma registrar isso nas observações. O texto que ele escreve,
/// porém, cita valores do momento da cópia ("desconto de R$ 2.800,00"). Quando
/// o clone é editado depois — desconto zerado, item acrescentado — a observação
/// continua afirmando o valor antigo, e é esse texto que sai no PDF entregue ao
/// cliente.
///
/// A correção não é reescrever a observação a cada edição (o texto pertence ao
/// usuário e a edição não sabe distinguir o que ele digitou do que a IA
/// escreveu). É não gravar valor volátil: a observação de uma cópia declara
/// apenas o **fato permanente** — de qual orçamento ela veio — e remete os
/// valores às linhas e ao resumo do próprio orçamento, que são sempre os
/// atuais.
///
/// Puro e sem I/O: a mesma entrada produz sempre a mesma saída, o que também
/// mantém estável a identidade da proposta entre uma tentativa e outra.
library;

/// Procedência e normalização das observações de uma cópia.
abstract final class QuoteCloneNote {
  /// Número de orçamento no formato do ERP (`ORC-2026-0006`).
  static final RegExp sourceQuotePattern = RegExp(
    r'ORC-\d{4}-\d{4}',
    caseSensitive: false,
  );

  /// Prefixo fixo da frase de procedência.
  static const String provenancePrefix = 'Cópia do orçamento ';

  /// Trecho de valor monetário — `R$ 2.800,00`, `2.800,00`, `R$ 6000`.
  ///
  /// Deliberadamente amplo: qualquer frase que afirme dinheiro é volátil e não
  /// pode entrar na observação de uma cópia.
  static final RegExp _money = RegExp(
    r'(R\$\s*[\d.,]+)|(\b\d{1,3}(\.\d{3})+,\d{2}\b)|(\b\d+,\d{2}\b)|'
    r'\b(desconto|total|subtotal|frete|valor)\b',
    caseSensitive: false,
  );

  /// Primeiro número de orçamento citado no texto, se houver.
  static String? sourceNumber(String? notes) {
    if (notes == null || notes.trim().isEmpty) return null;
    final match = sourceQuotePattern.firstMatch(notes);
    return match?.group(0)?.toUpperCase();
  }

  /// `true` quando a operação é declaradamente uma cópia (`copy-<número>`).
  static bool isCopyOperation(String? operationId) {
    final value = (operationId ?? '').trim().toLowerCase();
    return value.startsWith('copy-');
  }

  /// Número de origem declarado na própria operação, se houver.
  static String? sourceNumberFromOperation(String? operationId) {
    if (!isCopyOperation(operationId)) return null;
    return sourceNumber(operationId);
  }

  /// Frase de procedência — sem nenhum valor, portanto nunca desatualizada.
  static String provenance(String sourceNumber) =>
      '$provenancePrefix$sourceNumber. Itens, quantidades, preços e pacotes '
      'iguais aos da origem; desconto e total conforme este orçamento.';

  /// Observações de uma cópia: procedência estável + o que o usuário escreveu.
  ///
  /// * Sem origem identificável, o texto é devolvido como veio — não se inventa
  ///   procedência.
  /// * Frases que afirmam dinheiro (ou repetem o número de origem) saem: são
  ///   exatamente as que envelhecem.
  static String? normalize(String? notes, {String? sourceNumber}) {
    final source = sourceNumber ?? QuoteCloneNote.sourceNumber(notes);
    if (source == null) return notes;

    final kept = <String>[];
    for (final sentence in _sentences(notes)) {
      if (_money.hasMatch(sentence)) continue;
      if (sourceQuotePattern.hasMatch(sentence)) continue;
      if (sentence.toLowerCase().startsWith(provenancePrefix.toLowerCase())) {
        continue;
      }
      kept.add(sentence);
    }

    final head = provenance(source);
    if (kept.isEmpty) return head;
    return '$head ${kept.join(' ')}';
  }

  /// Quebra o texto em frases, preservando o ponto final.
  static List<String> _sentences(String? notes) {
    if (notes == null) return const [];
    return notes
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((sentence) => sentence.trim())
        .where((sentence) => sentence.isNotEmpty)
        .toList();
  }
}
