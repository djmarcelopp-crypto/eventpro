/// FEATURE-003 — conversation UI lifecycle (presentation only).
enum PlayConversationUiStatus { initial, idle, sending, loaded, empty, error }

extension PlayConversationUiStatusLabel on PlayConversationUiStatus {
  String get labelPt => switch (this) {
    PlayConversationUiStatus.initial => 'INITIAL',
    PlayConversationUiStatus.idle => 'IDLE',
    PlayConversationUiStatus.sending => 'SENDING',
    PlayConversationUiStatus.loaded => 'LOADED',
    PlayConversationUiStatus.empty => 'EMPTY',
    PlayConversationUiStatus.error => 'ERROR',
  };
}

/// Message role for PLAY chat bubbles.
enum PlayMessageRole { user, play, system, error, confirmation }

extension PlayMessageRoleLabel on PlayMessageRole {
  String get labelPt => switch (this) {
    PlayMessageRole.user => 'Usuário',
    PlayMessageRole.play => 'DJ PRO AI',
    PlayMessageRole.system => 'Sistema',
    PlayMessageRole.error => 'Erro',
    PlayMessageRole.confirmation => 'Confirmação',
  };
}
