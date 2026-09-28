import 'play_synthesis.dart';

/// C4 — renderer abstraction from [PlaySynthesisResponse] to natural text.
abstract interface class PlaySynthesisRenderer {
  String render(PlaySynthesisResponse response);
}

/// C4 — deterministic renderer from [PlaySynthesisResponse] to natural PT-BR
/// text. No internal jargon ("Intenção detectada", "Query executada", classes,
/// providers) leaks into the user-facing reply.
class LocalPlaySynthesisTextRenderer implements PlaySynthesisRenderer {
  const LocalPlaySynthesisTextRenderer();

  @override
  String render(PlaySynthesisResponse response) {
    final buf = StringBuffer();

    final summary = response.summary.trim();
    if (summary.isNotEmpty) {
      buf.writeln(summary);
      buf.writeln();
    }

    for (final section in response.sections) {
      if (section.items.isEmpty) continue;
      if (buf.isNotEmpty) buf.writeln();
      buf.writeln(section.title);
      for (final item in section.items) {
        buf.writeln(item.content);
      }
    }

    if (response.items.isNotEmpty) {
      if (buf.isNotEmpty) buf.writeln();
      for (final item in response.items) {
        buf.writeln(item.content);
      }
    }

    for (final alert in response.alerts) {
      if (buf.isNotEmpty) buf.writeln();
      buf.writeln(alert.message);
    }

    for (final recommendation in response.recommendations) {
      if (buf.isNotEmpty) buf.writeln();
      buf.writeln('Minha recomendação:');
      buf.writeln(recommendation.action);
      if (recommendation.basis != null &&
          recommendation.basis!.trim().isNotEmpty) {
        buf.writeln('Base: ${recommendation.basis!.trim()}');
      }
    }

    final followUp = response.followUp;
    if (followUp != null) {
      if (buf.isNotEmpty) buf.writeln();
      buf.writeln(followUp.question);
    }

    var text = buf.toString().trim();
    if (text.isEmpty) {
      text = 'Não encontrei dados suficientes para responder ainda.';
    }
    return text;
  }
}
