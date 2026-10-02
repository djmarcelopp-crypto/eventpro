/// Garantias do orçamento — **fonte única da verdade**.
///
/// O orçamento guarda, na coluna `guarantees` (v34), um texto livre por
/// orçamento. Quando esse texto está vazio, o sistema apresenta as garantias
/// padrão. As duas coisas vivem aqui e em nenhum outro lugar: o PDF e a
/// visualização do orçamento leem desta classe, de modo que não exista uma
/// segunda lista de garantias padrão em paralelo.
///
/// **Precedência:** o texto do orçamento *substitui* o padrão — nunca soma a
/// ele. Uma garantia jamais aparece duas vezes na mesma apresentação.
abstract final class QuoteGuarantees {
  /// Garantias padrão do sistema, como título e descrição. São apresentadas
  /// quando o orçamento não traz texto próprio — nenhum documento anterior à
  /// v34 muda.
  static const defaultItems = <(String, String)>[
    ('Equipe técnica', 'Profissionais treinados em cada operação.'),
    ('Equipamentos reserva', 'Backup completo para garantir o evento.'),
    ('Atendimento', 'Suporte dedicado ao longo do processo.'),
    ('Segurança', 'Protocolos e prevenção de riscos.'),
    ('Garantia de execução', 'Compromisso formal com a entrega.'),
  ];

  /// Uma garantia por linha não vazia do texto do orçamento, sem descrição.
  ///
  /// Retorna `null` quando não há texto utilizável — o sinal para o chamador
  /// cair em [defaultItems].
  static List<(String, String)>? ownItems(String? raw) {
    final text = raw?.trim();
    if (text == null || text.isEmpty) {
      return null;
    }

    final items = <(String, String)>[
      for (final line in text.split('\n'))
        if (line.trim().isNotEmpty) (line.trim(), ''),
    ];

    return items.isEmpty ? null : items;
  }

  /// O que deve ser apresentado: as garantias do próprio orçamento ou, na
  /// ausência delas, as padrão do sistema. Nunca as duas.
  static List<(String, String)> effectiveItems(String? raw) =>
      ownItems(raw) ?? defaultItems;
}
