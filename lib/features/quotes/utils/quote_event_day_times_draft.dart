import '../models/event_day_times_mode.dart';
import '../models/quote_event_day_time.dart';
import '../models/quote_event_snapshot.dart';
import 'quote_date_formatter.dart';

/// O que a escolha do operador significa **para o banco**.
///
/// Os três rótulos que a tela oferece não são três modos persistidos — são duas
/// formas temporais com um caso particular. Separar as duas coisas é o que
/// permite a opção "mesmo horário em todos os dias" custar ZERO linhas em vez
/// de N linhas idênticas.
enum QuoteEventDayTimesChoice {
  /// Um único intervalo contínuo, de ponta a ponta: `date + startTime` até
  /// `endCivilDate + endTime`. É o default e o estado de todo orçamento
  /// anterior à v36 — o casamento que atravessa a noite é UMA ocupação.
  continuous,

  /// Por dia, com todos os dias usando o MESMO horário (o par global). Não
  /// grava nenhuma linha: cada dia herda o par, e as noites ficam livres.
  sameEveryDay,

  /// Por dia, com horários próprios nos dias que o operador ajustar.
  perDay;

  /// Modo persistido correspondente; `null` para [continuous], que é a única
  /// representação de "contínuo" no banco.
  EventDayTimesMode? get storageMode =>
      this == continuous ? null : EventDayTimesMode.perDay;
}

/// O par (modo, linhas) que vai para o snapshot do evento.
class QuoteEventDayTimesValues {
  const QuoteEventDayTimesValues({required this.mode, required this.dayTimes});

  final EventDayTimesMode? mode;
  final List<QuoteEventDayTime> dayTimes;
}

/// Estado de EDIÇÃO dos horários por dia.
///
/// Puro e independente de Flutter: a tela guarda uma instância e o widget só
/// desenha. Está separado porque as regras que importam não são visuais — são
/// de normalização, e é exatamente nelas que um formulário erra em silêncio:
///
/// * **evento de um dia não tem modo.** `per_day` em um único dia produz o
///   mesmo intervalo que o contínuo (o CP-3.2 prova isso), então persistir o
///   modo seria ruído. A normalização usa a MESMA condição do modelo: os dias
///   abrangidos.
/// * **contínuo não tem linhas.** `toSnapshotValues` nunca emite linha em modo
///   contínuo, porque o motor as ignora — seriam dado morto no banco.
/// * **dia fora da faixa não é persistido.** A lista sai ordenada pelos dias
///   abrangidos, e um override órfão simplesmente não é emitido. Ele continua
///   na memória de propósito: encolher a faixa e reexpandir não pode apagar o
///   que o operador digitou.
class QuoteEventDayTimesDraft {
  const QuoteEventDayTimesDraft({
    this.choice = QuoteEventDayTimesChoice.continuous,
    this.overrides = const {},
  });

  final QuoteEventDayTimesChoice choice;

  /// Override por dia civil, chaveado por [QuoteDateFormatter.dayKey]. Dia
  /// ausente herda o par global, **campo a campo** — ver [QuoteEventDayTime].
  final Map<String, QuoteEventDayTime> overrides;

  static const continuous = QuoteEventDayTimesDraft();

  /// A lista de dias é mostrada na tela.
  bool get showsDayRows => choice == QuoteEventDayTimesChoice.perDay;

  /// Lê o estado de edição de um snapshot.
  ///
  /// Um `per_day` **sem** linhas volta como [QuoteEventDayTimesChoice.sameEveryDay]:
  /// as duas escolhas persistem idênticas, e o estado carregado precisa ser
  /// determinístico para a tela não oscilar entre elas a cada gravação.
  static QuoteEventDayTimesDraft fromSnapshot(QuoteEventSnapshot snapshot) {
    if (!snapshot.usesPerDayTimes) {
      return continuous;
    }
    if (snapshot.dayTimes.isEmpty) {
      return const QuoteEventDayTimesDraft(
        choice: QuoteEventDayTimesChoice.sameEveryDay,
      );
    }
    return QuoteEventDayTimesDraft(
      choice: QuoteEventDayTimesChoice.perDay,
      overrides: {
        for (final dayTime in snapshot.dayTimes)
          QuoteDateFormatter.dayKey(dayTime.date): dayTime,
      },
    );
  }

  QuoteEventDayTime? overrideFor(DateTime day) =>
      overrides[QuoteDateFormatter.dayKey(day)];

  bool hasOverrideFor(DateTime day) => overrideFor(day) != null;

  /// Troca a escolha do operador.
  ///
  /// As linhas são **preservadas** ao sair de [QuoteEventDayTimesChoice.perDay]:
  /// "mesmo horário em todos os dias" apenas deixa de aplicá-las. Descartá-las
  /// aqui faria um toque acidental apagar a programação inteira de um
  /// congresso, e voltar atrás não teria desfazer.
  QuoteEventDayTimesDraft withChoice(QuoteEventDayTimesChoice next) {
    if (next == choice) {
      return this;
    }
    return QuoteEventDayTimesDraft(choice: next, overrides: overrides);
  }

  /// Define o início de [day]. `null` volta a herdar o horário global.
  QuoteEventDayTimesDraft setStartTime(DateTime day, String? value) =>
      _withField(day, startTime: value, clearStart: value == null);

  /// Define o término de [day]. `null` volta a herdar o horário global.
  QuoteEventDayTimesDraft setEndTime(DateTime day, String? value) =>
      _withField(day, endTime: value, clearEnd: value == null);

  /// Quantos dias da faixa têm horário próprio.
  int overrideCountFor(List<DateTime> coveredDays) {
    var count = 0;
    for (final day in coveredDays) {
      if (hasOverrideFor(day)) {
        count++;
      }
    }
    return count;
  }

  /// O que persistir, dados os dias que o evento abrange.
  ///
  /// [coveredDays] é a fonte da verdade da faixa — vem de
  /// `QuoteEventSnapshot.coveredCivilDates`, o mesmo ponto único que o motor de
  /// disponibilidade usa. A lista de linhas sai na ordem dos dias, e a data de
  /// cada linha é normalizada para o dia civil da faixa: o snapshot guarda a
  /// identidade do dia, e a hora vem dos campos.
  QuoteEventDayTimesValues toSnapshotValues({
    required List<DateTime> coveredDays,
  }) {
    final mode = choice.storageMode;
    // Menos de dois dias abrangidos = evento de um dia: nada de modo, nada de
    // linha, independentemente do que o operador escolheu antes de encurtar a
    // faixa. É a normalização que garante que abrir e salvar um orçamento de um
    // dia continue gravando exatamente o que gravava antes da v36.
    if (mode == null || coveredDays.length < 2) {
      return const QuoteEventDayTimesValues(mode: null, dayTimes: []);
    }

    final dayTimes = <QuoteEventDayTime>[];
    if (choice == QuoteEventDayTimesChoice.perDay) {
      for (final day in coveredDays) {
        final override = overrideFor(day);
        if (override == null) {
          continue;
        }
        dayTimes.add(
          QuoteEventDayTime(
            date: day,
            startTime: override.startTime,
            endTime: override.endTime,
          ),
        );
      }
    }

    return QuoteEventDayTimesValues(
      mode: mode,
      dayTimes: List.unmodifiable(dayTimes),
    );
  }

  QuoteEventDayTimesDraft _withField(
    DateTime day, {
    String? startTime,
    String? endTime,
    bool clearStart = false,
    bool clearEnd = false,
  }) {
    final key = QuoteDateFormatter.dayKey(day);
    final existing = overrides[key] ?? QuoteEventDayTime(date: day);
    final updated = existing.copyWith(
      date: day,
      startTime: startTime,
      endTime: endTime,
      clearStartTime: clearStart,
      clearEndTime: clearEnd,
    );

    final next = Map<String, QuoteEventDayTime>.of(overrides);
    if (updated.startTime == null && updated.endTime == null) {
      // Uma linha sem nenhum horário é o mesmo que não existir — é assim que o
      // modelo a define. Não criá-la é o que faz "mesmo horário em todos os
      // dias" custar zero linhas em vez de N linhas herdadas.
      next.remove(key);
    } else {
      next[key] = updated;
    }

    return QuoteEventDayTimesDraft(
      // Ajustar o horário de UM dia só pode significar horário por dia. A tela
      // não oferece os campos fora de `perDay`, então isto é rede de segurança
      // contra um chamador que chegue por outro caminho.
      choice: QuoteEventDayTimesChoice.perDay,
      overrides: next,
    );
  }
}
