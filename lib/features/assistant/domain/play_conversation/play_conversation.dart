/// Conversational layer of the DJ PRO AI.
///
/// Everything that decides *how the assistant speaks* — and nothing that
/// decides *what the ERP does* — lives here:
///
/// * [PlayConversationalIntentResolver] — the social register of a turn
///   ("oi", "valeu", "quem é você?") never reaches the ERP planner as an
///   unidentified intention.
/// * [PlaySocialReplyComposer] — natural PT-BR replies plus the canonical
///   time-of-day greeting window.
/// * [PlayLimitationPhraser] — keeps the pipeline's own diagnostics out of the
///   conversation while preserving the user-relevant ones.
/// * [PlayTechnicalCopyPhraser] — rewrites the codes that leak from the engines
///   (statuses, module prefixes, assignments) as normal PT-BR.
///
/// The composer that consumes the presentation view models lives next to them
/// (`presentation/play/play_natural_reply_composer.dart`), so this folder stays
/// free of presentation dependencies.
library;

export 'play_conversational_intent.dart';
export 'play_limitation_phraser.dart';
export 'play_positioning_context.dart';
export 'play_social_reply.dart';
export 'play_technical_copy_phraser.dart';
