/// Forma temporal de um evento ao longo dos dias que ele abrange (v36).
///
/// O `storageName` é a forma persistida no banco
/// (`quote_event_snapshots.day_times_mode` e
/// `contract_event_snapshots.day_times_mode`).
///
/// A coluna é **nullable** e `NULL` significa [continuous] — é o estado de todo
/// registro anterior à v36, que continua sendo lido como o intervalo contínuo
/// de `startTime`/`endTime` de ponta a ponta. `NULL` não vira um valor do enum
/// de propósito: existe UMA representação canônica para "contínuo" (a ausência
/// de valor), e [toStorageName] normaliza qualquer escrita para ela.
///
/// O enum é vocabulário compartilhado entre o orçamento e a fotografia
/// congelada do contrato — os dois snapshots descrevem o mesmo evento e não
/// podem divergir sobre o que "por dia" significa. Por isso ele vive em um
/// único lugar (a feature que é dona do vocabulário do evento) em vez de ser
/// duplicado, como acontece com os campos simples de cada snapshot.
enum EventDayTimesMode {
  /// Um único intervalo contínuo: `date + startTime` até
  /// `endCivilDate + endTime`.
  ///
  /// É o comportamento de todo evento de um dia, de todo registro anterior à
  /// v36 e — o caso que motiva a existência deste modo — do evento que
  /// atravessa a meia-noite: `07/11 18:00 → 08/11 02:00` é **um** compromisso
  /// noturno, não dois. Fatiar esse evento por dia o transformaria em duas
  /// noites e mudaria retroativamente a disponibilidade de orçamentos já
  /// existentes, por isso o fatiamento é opt-in.
  continuous('continuous'),

  /// Horários independentes por dia.
  ///
  /// Cada dia abrangido pelo intervalo ganha o seu próprio período; dias sem
  /// horário próprio usam o par global (`startTime`/`endTime`) como padrão.
  /// Com o par global preenchido e **nenhuma** linha por dia, o resultado é "o
  /// mesmo horário em todos os dias" — o caso do congresso longo, que assim
  /// não precisa de uma linha por dia.
  perDay('per_day');

  const EventDayTimesMode(this.storageName);

  final String storageName;

  /// Valor a persistir para [mode], ou `null` quando o modo é [continuous] (ou
  /// ausente). Normalizar `continuous` para `null` garante que "contínuo" tenha
  /// uma única representação no banco, independentemente de quem escreveu.
  static String? toStorageName(EventDayTimesMode? mode) {
    if (mode == null || mode == EventDayTimesMode.continuous) {
      return null;
    }
    return mode.storageName;
  }

  /// Lê o valor persistido. `null` — e também um valor desconhecido, vindo de
  /// uma versão futura do app — devolvem `null`, que a leitura trata como
  /// [continuous]. Um modo novo nunca quebra a abertura do banco; no pior caso
  /// o evento é lido com o comportamento conservador de sempre.
  static EventDayTimesMode? fromStorageName(String? value) {
    if (value == null) {
      return null;
    }
    for (final mode in EventDayTimesMode.values) {
      if (mode.storageName == value) {
        return mode;
      }
    }
    return null;
  }
}
