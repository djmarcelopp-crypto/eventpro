// FEATURE-022 — closed enums (status, decisions, destination catalog).

enum PlayAiConsentStatus {
  capabilityDisabled,
  prerequisitesUnavailable,
  packUnavailable,
  destinationRequired,
  destinationIneligible,
  disclosureReady,
  consentDenied,
  consentGranted,
  consentRevoked,
  consentInvalidated,
  consentConsumed,
  internalFallback;

  String get labelPt => switch (this) {
    PlayAiConsentStatus.capabilityDisabled => 'Capability desabilitada',
    PlayAiConsentStatus.prerequisitesUnavailable =>
      'Pré-requisitos indisponíveis',
    PlayAiConsentStatus.packUnavailable => 'Pacote indisponível',
    PlayAiConsentStatus.destinationRequired => 'Destino obrigatório',
    PlayAiConsentStatus.destinationIneligible => 'Destino inelegível',
    PlayAiConsentStatus.disclosureReady => 'Disclosure pronto',
    PlayAiConsentStatus.consentDenied => 'Consentimento negado',
    PlayAiConsentStatus.consentGranted => 'Consentimento concedido',
    PlayAiConsentStatus.consentRevoked => 'Consentimento revogado',
    PlayAiConsentStatus.consentInvalidated => 'Consentimento invalidado',
    PlayAiConsentStatus.consentConsumed => 'Autorização utilizada',
    PlayAiConsentStatus.internalFallback => 'Fallback interno',
  };
}

/// Typed projection of FEATURE-021 pack status (no free-form strings).
enum PlayAiConsentProjectedPackStatus {
  ready,
  readyWithLimitations,
  unavailable;

  bool get isUsable =>
      this == PlayAiConsentProjectedPackStatus.ready ||
      this == PlayAiConsentProjectedPackStatus.readyWithLimitations;
}

/// Closed FEATURE-022 projection of FEATURE-021 entry kinds (no public strings).
enum PlayAiConsentProjectedEntryKind {
  limitation,
  continuity,
  responseFact,
  evidenceFact,
  correlation,
  decision,
}

/// Closed FEATURE-022 projection of FEATURE-021 support levels.
enum PlayAiConsentProjectedSupport {
  supported,
  partiallySupported,
  structuralOnly,
}

enum PlayAiConsentDecision {
  denied,
  grantedOnce,
  revoked,
  invalidated,
  consumed,
}

enum PlayAiConsentDestinationKind { localMock, onDevice, remoteProvider }

enum PlayAiConsentRegion {
  localDevice,
  brazil,
  europeanUnion,
  unitedStates,
  otherApproved,
  unknown;

  String get labelPt => switch (this) {
    PlayAiConsentRegion.localDevice => 'Dispositivo local',
    PlayAiConsentRegion.brazil => 'Brasil',
    PlayAiConsentRegion.europeanUnion => 'União Europeia',
    PlayAiConsentRegion.unitedStates => 'Estados Unidos',
    PlayAiConsentRegion.otherApproved => 'Outra região aprovada',
    PlayAiConsentRegion.unknown => 'Desconhecida',
  };
}

enum PlayAiConsentRetention {
  none,
  sessionOnly,
  upTo30Days,
  unknown,
  unboundedProviderPolicy;

  bool get isEligible =>
      this == PlayAiConsentRetention.none ||
      this == PlayAiConsentRetention.sessionOnly ||
      this == PlayAiConsentRetention.upTo30Days;

  String get labelPt => switch (this) {
    PlayAiConsentRetention.none => 'Sem retenção',
    PlayAiConsentRetention.sessionOnly => 'Somente nesta sessão',
    PlayAiConsentRetention.upTo30Days => 'Até 30 dias',
    PlayAiConsentRetention.unknown => 'Desconhecida',
    PlayAiConsentRetention.unboundedProviderPolicy =>
      'Conforme política ilimitada do provedor',
  };
}

enum PlayAiConsentTraining {
  disabled,
  allowed,
  unknown;

  String get labelPt => switch (this) {
    PlayAiConsentTraining.disabled => 'Treinamento desabilitado',
    PlayAiConsentTraining.allowed => 'Treinamento permitido',
    PlayAiConsentTraining.unknown => 'Treinamento indefinido',
  };
}

/// Closed provider catalog (v1) — only concrete local destinations.
enum PlayAiConsentProviderKey {
  localMockProvider,
  onDeviceProvider;

  String get labelPt => switch (this) {
    PlayAiConsentProviderKey.localMockProvider => 'Mock local OPPER PRO',
    PlayAiConsentProviderKey.onDeviceProvider => 'Motor on-device OPPER PRO',
  };
}

/// Closed model catalog (v1).
enum PlayAiConsentModelKey {
  localMockModel,
  onDeviceModel;

  String get labelPt => switch (this) {
    PlayAiConsentModelKey.localMockModel => 'Modelo mock local v1',
    PlayAiConsentModelKey.onDeviceModel => 'Modelo on-device v1',
  };
}

/// Closed processor catalog (v1).
enum PlayAiConsentProcessorKey {
  localRuntime,
  onDeviceRuntime;

  String get labelPt => switch (this) {
    PlayAiConsentProcessorKey.localRuntime => 'Runtime local OPPER PRO',
    PlayAiConsentProcessorKey.onDeviceRuntime => 'Runtime on-device OPPER PRO',
  };
}

/// Closed destination catalog version (not a public constructor parameter).
class PlayAiConsentDestinationCatalog {
  const PlayAiConsentDestinationCatalog._();

  static const int version = 1;
}

/// Opaque positive-int or hex16 config revision.
class PlayAiConsentConfigRevision {
  factory PlayAiConsentConfigRevision.positiveInt(int value) {
    if (value < 1) {
      throw ArgumentError.value(value, 'value', 'must be positive int');
    }
    return PlayAiConsentConfigRevision._('i:$value');
  }

  factory PlayAiConsentConfigRevision.opaqueHex16(String hex) {
    final h = hex.trim().toLowerCase();
    if (!RegExp(r'^[0-9a-f]{16}$').hasMatch(h)) {
      throw ArgumentError.value(hex, 'hex', 'must be hex16');
    }
    return PlayAiConsentConfigRevision._('h:$h');
  }

  const PlayAiConsentConfigRevision._(this.token);

  /// Material token for destination id (never exposed in public maps).
  final String token;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayAiConsentConfigRevision && other.token == token;

  @override
  int get hashCode => token.hashCode;
}
