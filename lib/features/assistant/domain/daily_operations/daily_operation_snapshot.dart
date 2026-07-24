import 'daily_alert.dart';
import 'daily_event_ref.dart';
import 'daily_executive_summary.dart';
import 'daily_next_step.dart';
import 'daily_priority.dart';

/// FEATURE-006 — consolidated daily operations snapshot (read-only).
class DailyOperationSnapshot {
  const DailyOperationSnapshot({
    required this.date,
    required this.eventsToday,
    required this.eventsThisWeek,
    required this.priorities,
    required this.blockers,
    required this.risks,
    required this.nextSteps,
    required this.alerts,
    required this.executiveSummary,
    required this.generatedAt,
  });

  final DateTime date;
  final List<DailyEventRef> eventsToday;
  final List<DailyEventRef> eventsThisWeek;
  final List<DailyPriority> priorities;
  final List<String> blockers;
  final List<String> risks;
  final List<DailyNextStep> nextSteps;
  final List<DailyAlert> alerts;
  final DailyExecutiveSummary executiveSummary;
  final DateTime generatedAt;

  Map<String, Object?> toDeterministicMap() => {
    'date': date.toUtc().toIso8601String().substring(0, 10),
    'eventsToday': eventsToday.length,
    'eventsThisWeek': eventsThisWeek.length,
    'priorities': priorities.length,
    'blockers': blockers.length,
    'risks': risks.length,
    'nextSteps': nextSteps.length,
    'alerts': alerts.length,
    'executiveSummary': executiveSummary.toDeterministicMap(),
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'executes': false,
    'persists': false,
    'createsTask': false,
    'sendsMessage': false,
    'createsQuote': false,
    'createsContract': false,
    'firesSafeAction': false,
    'altersErp': false,
  };
}
