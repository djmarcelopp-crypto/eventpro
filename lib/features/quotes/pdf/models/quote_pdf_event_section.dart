class QuotePdfEventSection {
  const QuotePdfEventSection({
    this.name,
    this.type,
    this.dateLabel,
    this.timeLabel,
    this.timeDetailLines = const [],
    this.venueName,
    this.address,
    this.guestCountLabel,
  });

  final String? name;
  final String? type;
  final String? dateLabel;

  /// Horário em UMA linha, para o resumo compacto.
  ///
  /// No evento por dia é o rótulo da ocupação ("Horário por dia" / "Mesmo
  /// horário em todos os dias"), porque o par global ali descreveria um bloco
  /// contínuo que o evento não é. As horas em si vêm em [timeDetailLines].
  final String? timeLabel;

  /// Linhas de horário do evento, uma por linha do documento.
  ///
  /// Vazio no caminho contínuo — lá o próprio [timeLabel] já traz o intervalo
  /// completo. No modo por dia traz o padrão global e os dias com horário
  /// próprio, na MESMA linguagem do detalhe do orçamento: as duas telas não
  /// podem discordar sobre o mesmo evento.
  final List<String> timeDetailLines;

  final String? venueName;
  final String? address;
  final String? guestCountLabel;

  bool get isEmpty {
    return name == null &&
        type == null &&
        dateLabel == null &&
        timeLabel == null &&
        timeDetailLines.isEmpty &&
        venueName == null &&
        address == null &&
        guestCountLabel == null;
  }
}
