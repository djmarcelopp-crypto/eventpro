/// Outcome of a PLAY module query, mirroring the quote-summary result kinds.
enum PlayModuleQueryResultKind {
  /// Records found.
  found,

  /// No records matched.
  notFound,

  /// Capability for the module is not enabled.
  capabilityDisabled,

  /// No read adapter registered for the module (or coordinator failure).
  internalFallback,

  /// Request itself is invalid (pagination/filters).
  invalidRequest,
}
