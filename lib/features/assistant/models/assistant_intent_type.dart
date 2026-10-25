/// High-level user intent recognized by the Assistente OPPER PRO.
///
/// AI-001 only interprets intents — it never executes ERP side effects.
enum AssistantIntentType {
  createEvent,
  createQuote,

  /// Structured ERP quote summary by public number (read-only).
  readQuote,

  /// C5.9 — aggregate quote read (list/status) without a public number.
  ///
  /// Distinct from [readQuote] (unit lookup by ORC- number) and from
  /// [createQuote] (write intent). Enables the C3 planner to execute the
  /// existing structured quote read capability.
  quoteStatusRead,

  /// C5.11 — structured equipment read (status / availability / maintenance /
  /// identification). Read-only: the classifier never maps write requests to
  /// this intent.
  equipmentRead,

  /// CP-5 — structured operational-lot read (status / number / listing).
  ///
  /// Read-only by construction: no lot write intent exists in this enum, so a
  /// request to create a lot, advance its status or register a movement can
  /// never become an ERP mutation from the conversation.
  operationalLotRead,

  /// CP-5 — structured fleet read (plate / status / transport listing).
  ///
  /// Read-only by construction: no vehicle write intent exists in this enum, so
  /// a request to register a vehicle or change its status can never become an
  /// ERP mutation from the conversation.
  vehicleRead,

  /// CP-4 — structured contract read (status / vigência / assinatura /
  /// listing). Read-only by construction: no contract write intent exists in
  /// this enum, so a request to create, edit, approve, cancel or sign a
  /// contract can never become an ERP mutation.
  contractRead,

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
