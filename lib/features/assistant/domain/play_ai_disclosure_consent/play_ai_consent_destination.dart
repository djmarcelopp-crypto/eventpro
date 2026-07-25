import 'play_ai_consent_policy.dart';
import 'play_ai_consent_stable_digest.dart';
import 'play_ai_consent_types.dart';

/// FEATURE-022 — concrete typed destination (no secrets / no free-form ids).
///
/// Catalog v1 binds only [localMock] and [onDevice]. [remoteProvider] remains
/// an architectural kind but is never eligible without a trusted catalog entry
/// supplied via DI (none in this wave).
class PlayAiConsentDestination {
  factory PlayAiConsentDestination({
    required PlayAiConsentDestinationKind kind,
    required String providerIdentityKey,
    required String modelIdentityKey,
    PlayAiConsentProviderKey? providerKey,
    PlayAiConsentModelKey? modelKey,
    PlayAiConsentProcessorKey? processorKey,
    required PlayAiConsentRegion region,
    required PlayAiConsentRetention retention,
    required PlayAiConsentTraining training,
    required PlayAiConsentConfigRevision configRevision,
  }) {
    if (!isPlayAiConsentHex16(providerIdentityKey)) {
      throw ArgumentError.value(
        providerIdentityKey,
        'providerIdentityKey',
        'hex16 only',
      );
    }
    if (!isPlayAiConsentHex16(modelIdentityKey)) {
      throw ArgumentError.value(
        modelIdentityKey,
        'modelIdentityKey',
        'hex16 only',
      );
    }

    final isExternal = kind == PlayAiConsentDestinationKind.remoteProvider;

    switch (kind) {
      case PlayAiConsentDestinationKind.localMock:
        if (providerKey != PlayAiConsentProviderKey.localMockProvider ||
            modelKey != PlayAiConsentModelKey.localMockModel ||
            processorKey != PlayAiConsentProcessorKey.localRuntime) {
          throw ArgumentError(
            'localMock requires localMockProvider/localMockModel/localRuntime',
          );
        }
        if (region != PlayAiConsentRegion.localDevice) {
          throw ArgumentError('local kinds require region=localDevice');
        }
        if (training != PlayAiConsentTraining.disabled) {
          throw ArgumentError('local kinds require training=disabled');
        }
      case PlayAiConsentDestinationKind.onDevice:
        if (providerKey != PlayAiConsentProviderKey.onDeviceProvider ||
            modelKey != PlayAiConsentModelKey.onDeviceModel ||
            processorKey != PlayAiConsentProcessorKey.onDeviceRuntime) {
          throw ArgumentError(
            'onDevice requires onDeviceProvider/onDeviceModel/onDeviceRuntime',
          );
        }
        if (region != PlayAiConsentRegion.localDevice) {
          throw ArgumentError('local kinds require region=localDevice');
        }
        if (training != PlayAiConsentTraining.disabled) {
          throw ArgumentError('local kinds require training=disabled');
        }
      case PlayAiConsentDestinationKind.remoteProvider:
        // Catalog v1 has no remote provider/model/processor entries.
        if (providerKey != null || modelKey != null || processorKey != null) {
          throw ArgumentError(
            'remoteProvider must not bind production catalog keys (v1)',
          );
        }
        if (region == PlayAiConsentRegion.localDevice) {
          throw ArgumentError('remoteProvider cannot use localDevice region');
        }
    }

    final material =
        '${kind.name}|$providerIdentityKey|$modelIdentityKey|'
        '${providerKey?.name ?? ''}|${modelKey?.name ?? ''}|'
        '${processorKey?.name ?? ''}|'
        '${region.name}|${retention.name}|${training.name}|'
        '${configRevision.token}|'
        '${PlayAiConsentDestinationCatalog.version}';
    return PlayAiConsentDestination._(
      id: 'paid|${playAiConsentStableDigest(material)}',
      kind: kind,
      providerIdentityKey: providerIdentityKey,
      modelIdentityKey: modelIdentityKey,
      providerKey: providerKey,
      modelKey: modelKey,
      processorKey: processorKey,
      isExternal: isExternal,
      region: region,
      retention: retention,
      training: training,
      configRevision: configRevision,
    );
  }

  const PlayAiConsentDestination._({
    required this.id,
    required this.kind,
    required this.providerIdentityKey,
    required this.modelIdentityKey,
    required this.providerKey,
    required this.modelKey,
    required this.processorKey,
    required this.isExternal,
    required this.region,
    required this.retention,
    required this.training,
    required this.configRevision,
  });

  final String id;
  final PlayAiConsentDestinationKind kind;
  final String providerIdentityKey;
  final String modelIdentityKey;
  final PlayAiConsentProviderKey? providerKey;
  final PlayAiConsentModelKey? modelKey;
  final PlayAiConsentProcessorKey? processorKey;
  final bool isExternal;
  final PlayAiConsentRegion region;
  final PlayAiConsentRetention retention;
  final PlayAiConsentTraining training;
  final PlayAiConsentConfigRevision configRevision;

  /// Local mock helper for DI / tests (not a remote default).
  static PlayAiConsentDestination localMock({
    PlayAiConsentConfigRevision? configRevision,
  }) => PlayAiConsentDestination(
    kind: PlayAiConsentDestinationKind.localMock,
    providerIdentityKey: playAiConsentOpaqueKey('provider|localMock'),
    modelIdentityKey: playAiConsentOpaqueKey('model|localMock'),
    providerKey: PlayAiConsentProviderKey.localMockProvider,
    modelKey: PlayAiConsentModelKey.localMockModel,
    processorKey: PlayAiConsentProcessorKey.localRuntime,
    region: PlayAiConsentRegion.localDevice,
    retention: PlayAiConsentRetention.none,
    training: PlayAiConsentTraining.disabled,
    configRevision:
        configRevision ?? PlayAiConsentConfigRevision.positiveInt(1),
  );

  static PlayAiConsentDestination onDevice({
    PlayAiConsentConfigRevision? configRevision,
  }) => PlayAiConsentDestination(
    kind: PlayAiConsentDestinationKind.onDevice,
    providerIdentityKey: playAiConsentOpaqueKey('provider|onDevice'),
    modelIdentityKey: playAiConsentOpaqueKey('model|onDevice'),
    providerKey: PlayAiConsentProviderKey.onDeviceProvider,
    modelKey: PlayAiConsentModelKey.onDeviceModel,
    processorKey: PlayAiConsentProcessorKey.onDeviceRuntime,
    region: PlayAiConsentRegion.localDevice,
    retention: PlayAiConsentRetention.sessionOnly,
    training: PlayAiConsentTraining.disabled,
    configRevision:
        configRevision ?? PlayAiConsentConfigRevision.positiveInt(1),
  );

  bool get isEligible {
    // otherApproved is not a concrete catalog region in v1.
    if (region == PlayAiConsentRegion.otherApproved) return false;
    if (region == PlayAiConsentRegion.unknown) return false;
    if (!retention.isEligible) return false;
    if (training != PlayAiConsentTraining.disabled) return false;
    switch (kind) {
      case PlayAiConsentDestinationKind.localMock:
      case PlayAiConsentDestinationKind.onDevice:
        return region == PlayAiConsentRegion.localDevice &&
            !isExternal &&
            providerKey != null &&
            modelKey != null &&
            processorKey != null;
      case PlayAiConsentDestinationKind.remoteProvider:
        // No trusted remote catalog entry via DI in this wave.
        return false;
    }
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'kind': kind.name,
    'providerKey': providerKey?.name,
    'modelKey': modelKey?.name,
    'processorKey': processorKey?.name,
    'isExternal': isExternal,
    'region': region.name,
    'retention': retention.name,
    'training': training.name,
    'hasConfigRevision': true,
    'destinationCatalogVersion': PlayAiConsentDestinationCatalog.version,
    'eligible': isEligible,
    'policyVersion': PlayAiConsentPolicy.policyVersion,
    'causesTransmission': false,
    'invokesProvider': false,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlayAiConsentDestination && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
