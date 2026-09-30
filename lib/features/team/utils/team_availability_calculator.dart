import '../../../core/utils/interval_merger.dart';
import '../../quotes/models/quote.dart';
import '../../quotes/models/quote_status.dart';
import '../models/quote_team_member.dart';
import '../models/team_availability.dart';
import '../models/team_availability_summary.dart';
import '../models/team_consuming_quote.dart';
import '../models/team_event_period.dart';
import '../models/team_member.dart';
import '../models/team_schedule_conflict.dart';
import 'team_event_period_resolver.dart';

class _Assignment {
  const _Assignment({required this.quote, required this.periods});

  final Quote quote;

  /// Janelas do orçamento para este membro, ordenadas e FUNDIDAS.
  ///
  /// Uma janela para evento contínuo (idêntico a antes da v36); uma por dia em
  /// evento por dia. Ver `IntervalMerger`.
  final List<TeamEventPeriod> periods;

  DateTime get start => periods.first.start;
}

/// Pure calculator for dynamic team availability.
///
/// Uses [QuoteTeamMember] links and quote event periods. Does **not** persist
/// results or mutate [TeamMember.status].
abstract class TeamAvailabilityCalculator {
  /// Quote statuses that occupy a member for overlapping periods.
  static const consumingStatuses = <QuoteStatus>{
    QuoteStatus.draft,
    QuoteStatus.sent,
    QuoteStatus.approved,
  };

  static const partialOverlapReason =
      'Sobreposição parcial de período com outro orçamento';
  static const totalOverlapReason =
      'Sobreposição total de período com outro orçamento';

  static TeamAvailabilitySummary summarize(List<TeamAvailability> items) {
    return TeamAvailabilitySummary.fromItems(items);
  }

  static List<TeamAvailability> calculateAll({
    required List<TeamMember> members,
    required List<QuoteTeamMember> quoteTeamMembers,
    required List<Quote> quotes,
    TeamEventPeriod? queryPeriod,
  }) {
    final quotesById = <String, Quote>{
      for (final quote in quotes) quote.id: quote,
    };

    return [
      for (final member in members)
        calculateForMember(
          member: member,
          quoteTeamMembers: quoteTeamMembers,
          quotesById: quotesById,
          queryPeriod: queryPeriod,
        ),
    ];
  }

  static TeamAvailability calculateForMember({
    required TeamMember member,
    required List<QuoteTeamMember> quoteTeamMembers,
    required Map<String, Quote> quotesById,
    TeamEventPeriod? queryPeriod,
  }) {
    final assignments = <_Assignment>[];

    for (final line in quoteTeamMembers) {
      if (line.teamMemberId != member.id) {
        continue;
      }
      final quote = quotesById[line.quoteId];
      if (quote == null) {
        continue;
      }
      if (!consumingStatuses.contains(quote.status)) {
        continue;
      }
      final periods = TeamEventPeriodResolver.resolveAll(quote.eventSnapshot);
      if (periods.isEmpty) {
        continue;
      }
      assignments.add(
        _Assignment(quote: quote, periods: _mergedPeriods(periods)),
      );
    }

    assignments.sort((a, b) => a.start.compareTo(b.start));

    // Uma entrada por JANELA: uma para evento contínuo (como antes da v36),
    // uma por dia em evento por dia — a equipe está de fato comprometida em
    // cada janela.
    final consumingQuotes = [
      for (final assignment in assignments)
        for (final period in assignment.periods)
          TeamConsumingQuote(
            quoteId: assignment.quote.id,
            quoteNumber: assignment.quote.number,
            eventName: assignment.quote.eventSnapshot.name,
            eventPeriod: period,
          ),
    ];

    final conflicts = <TeamScheduleConflict>[];
    for (var i = 0; i < assignments.length; i++) {
      for (var j = i + 1; j < assignments.length; j++) {
        final first = assignments[i];
        final second = assignments[j];
        // UM conflito por PAR de orçamentos, como antes da v36 — não um por
        // janela sobreposta, para não multiplicar entradas do mesmo par.
        final overlap = _firstOverlap(first, second);
        if (overlap == null) {
          continue;
        }
        final reason = _overlapReason(overlap.$1, overlap.$2);
        conflicts.add(
          TeamScheduleConflict(
            teamMemberId: member.id,
            quoteId: first.quote.id,
            // A janela que de fato colide, não a primeira do evento: em evento
            // por dia, apontar o dia errado seria enganoso.
            eventPeriod: overlap.$1,
            reason: reason,
          ),
        );
        conflicts.add(
          TeamScheduleConflict(
            teamMemberId: member.id,
            quoteId: second.quote.id,
            eventPeriod: overlap.$2,
            reason: reason,
          ),
        );
      }
    }

    final relevantAssignments = queryPeriod == null
        ? assignments
        : [
            for (final assignment in assignments)
              if (_overlapsQuery(assignment, queryPeriod)) assignment,
          ];

    final status = relevantAssignments.isEmpty
        ? TeamAvailabilityStatus.available
        : TeamAvailabilityStatus.unavailable;

    return TeamAvailability(
      teamMemberId: member.id,
      status: status,
      consumingQuotes: List<TeamConsumingQuote>.unmodifiable(consumingQuotes),
      conflicts: List<TeamScheduleConflict>.unmodifiable(conflicts),
    );
  }

  static bool _periodsOverlap(TeamEventPeriod first, TeamEventPeriod second) {
    return first.start.isBefore(second.end) && second.start.isBefore(first.end);
  }

  /// Primeiro par de janelas que colide entre duas escalas, ou `null`.
  static (TeamEventPeriod, TeamEventPeriod)? _firstOverlap(
    _Assignment first,
    _Assignment second,
  ) {
    for (final a in first.periods) {
      for (final b in second.periods) {
        if (_periodsOverlap(a, b)) {
          return (a, b);
        }
      }
    }
    return null;
  }

  /// `true` quando alguma janela da escala cai na janela consultada.
  static bool _overlapsQuery(_Assignment assignment, TeamEventPeriod query) {
    for (final period in assignment.periods) {
      if (_periodsOverlap(period, query)) {
        return true;
      }
    }
    return false;
  }

  /// Ordena e funde as janelas de uma escala (ver `IntervalMerger`).
  static List<TeamEventPeriod> _mergedPeriods(
    List<TeamEventPeriod> periods,
  ) {
    final merged = IntervalMerger.merge([
      for (final period in periods) (start: period.start, end: period.end),
    ]);
    return List.unmodifiable([
      for (final interval in merged)
        TeamEventPeriod(start: interval.start, end: interval.end),
    ]);
  }

  /// Total overlap when one period contains the other (or they are equal);
  /// otherwise partial.
  static String _overlapReason(TeamEventPeriod first, TeamEventPeriod second) {
    final firstContainsSecond =
        !first.start.isAfter(second.start) && !first.end.isBefore(second.end);
    final secondContainsFirst =
        !second.start.isAfter(first.start) && !second.end.isBefore(first.end);
    if (firstContainsSecond || secondContainsFirst) {
      return totalOverlapReason;
    }
    return partialOverlapReason;
  }
}
