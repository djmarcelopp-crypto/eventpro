/// FEATURE-011 — recent intents/modules for the active session (no raw text).
class ContextHistory {
  const ContextHistory({
    this.recentIntents = const [],
    this.recentModules = const [],
    this.recentSubjects = const [],
  });

  final List<String> recentIntents;
  final List<String> recentModules;
  final List<String> recentSubjects;

  ContextHistory append({
    String? intent,
    List<String>? modules,
    String? subject,
    int max = 8,
  }) {
    List<String> push(List<String> base, String? value) {
      if (value == null || value.isEmpty) return base;
      final next = [...base, value];
      if (next.length <= max) return next;
      return next.sublist(next.length - max);
    }

    var mods = recentModules;
    if (modules != null && modules.isNotEmpty) {
      mods = [...recentModules, ...modules];
      if (mods.length > max) mods = mods.sublist(mods.length - max);
      // dedupe consecutive duplicates only; keep order of first occurrence overall
      final seen = <String>{};
      mods = [
        for (final m in mods)
          if (seen.add(m)) m,
      ];
      if (mods.length > max) mods = mods.sublist(mods.length - max);
    }

    return ContextHistory(
      recentIntents: push(recentIntents, intent),
      recentModules: mods,
      recentSubjects: push(recentSubjects, subject),
    );
  }

  Map<String, Object?> toDeterministicMap() => {
    'intentCount': recentIntents.length,
    'moduleCount': recentModules.length,
    'subjectCount': recentSubjects.length,
    'logsRawText': false,
  };
}
