/// Draft Actions (INT-024).
/// Propose ERP changes as drafts — never execute automatically.
library;

/// CP-3 — draft entity kinds.
enum DraftType {
  client,
  product,
  package,
  event,
  contract,
  supplier,
  equipment,
  agenda,
}

extension DraftTypeLabel on DraftType {
  String get labelPt => switch (this) {
    DraftType.client => 'Cliente',
    DraftType.product => 'Produto',
    DraftType.package => 'Pacote',
    DraftType.event => 'Evento',
    DraftType.contract => 'Contrato',
    DraftType.supplier => 'Fornecedor',
    DraftType.equipment => 'Equipamento',
    DraftType.agenda => 'Agenda',
  };
}

/// Lifecycle of a proposed change (never implies ERP mutation).
enum DraftStatus {
  pending,
  previewed,
  validated,
  awaitingConfirmation,
  confirmed,
  rejected,
  expired,
}

extension DraftStatusLabel on DraftStatus {
  String get labelPt => switch (this) {
    DraftStatus.pending => 'Pendente',
    DraftStatus.previewed => 'Pré-visualizado',
    DraftStatus.validated => 'Validado',
    DraftStatus.awaitingConfirmation => 'Aguardando confirmação',
    DraftStatus.confirmed => 'Confirmado',
    DraftStatus.rejected => 'Rejeitado',
    DraftStatus.expired => 'Expirado',
  };
}

/// CP-5 — validation severity.
enum DraftValidationSeverity { ok, warning, error }

extension DraftValidationSeverityLabel on DraftValidationSeverity {
  String get labelPt => switch (this) {
    DraftValidationSeverity.ok => 'OK',
    DraftValidationSeverity.warning => 'WARNING',
    DraftValidationSeverity.error => 'ERROR',
  };
}

/// CP-2 — input channels (voice/photo/document reserved for future).
enum DraftInputChannel { conversation, voice, photo, document, chat }

extension DraftInputChannelLabel on DraftInputChannel {
  String get labelPt => switch (this) {
    DraftInputChannel.conversation => 'Conversation',
    DraftInputChannel.voice => 'Voice',
    DraftInputChannel.photo => 'Photo',
    DraftInputChannel.document => 'Document',
    DraftInputChannel.chat => 'Chat',
  };

  bool get supportedNow =>
      this == DraftInputChannel.conversation || this == DraftInputChannel.chat;
}
