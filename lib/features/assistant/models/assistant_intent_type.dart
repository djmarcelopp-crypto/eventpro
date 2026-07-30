/// High-level user intent recognized by the Assistente EventPRO.
///
/// AI-001 only interprets intents — it never executes ERP side effects.
enum AssistantIntentType {
  createEvent,
  createQuote,

  /// Structured ERP quote summary by public number (read-only).
  readQuote,

  checkSchedule,
  checkAvailability,
  searchClient,
  updateEvent,

  /// Commercial Copilot (FEATURE-001) — consultative commercial context.
  consultativeCommercialContext,

  /// Multimodal Intelligence (FEATURE-002) — consultative multimodal analysis.
  consultativeMultimodalAnalysis,

  unknown,
}
