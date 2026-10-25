import 'dart:typed_data';

import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../settings/fakes/fake_company_profile_repository.dart';
import '../fakes/fake_quote_company_logo_storage_service.dart';
import '../quotes_test_helpers.dart';

void main() {
  group('QuoteAssistantCompanySnapshotResolver', () {
    final now = DateTime(2026, 10, 11, 13, 30);

    ({QuoteAssistantCompanySnapshotResolver resolver, FakeCompanyProfileRepository profiles, FakeQuoteCompanyLogoStorageService logo})
        build({dynamic profile}) {
      final profiles = FakeCompanyProfileRepository(initialProfile: profile);
      final logo = FakeQuoteCompanyLogoStorageService();
      final resolver = QuoteAssistantCompanySnapshotResolver(
        profiles: profiles,
        coordinator: QuoteNewDraftCompanySnapshotCoordinator(
          logoStorage: logo,
        ),
      );
      return (resolver: resolver, profiles: profiles, logo: logo);
    }

    test('sem perfil de empresa: nenhum emissor é congelado — e nenhum dado '
        'fiscal é inventado', () async {
      final setup = build();

      final result = await setup.resolver.capture(
        quoteId: 'asst-quote-1',
        timestamp: now,
      );

      expect(result.snapshot, isNull);
      expect(result.copiedLogoReference, isNull);
      expect(setup.logo.copyCallCount, 0);
    });

    test('perfil configurado: congela exatamente os dados do perfil, com o '
        'mesmo timestamp da criação', () async {
      final setup = build(
        profile: sampleConfiguredCompanyProfile(timestamp: now),
      );

      final result = await setup.resolver.capture(
        quoteId: 'asst-quote-2',
        timestamp: now,
      );

      final snapshot = result.snapshot!;
      expect(snapshot.identification.tradeName, 'DJ Marcelo PP');
      expect(snapshot.identification.legalName, 'Marcelo PP Festas LTDA');
      expect(snapshot.identification.cnpjDigits, '11222333000181');
      expect(snapshot.address.city, 'Campo Grande');
      expect(snapshot.address.state, 'MS');
      expect(
        snapshot.captureStatus,
        QuoteCompanyCaptureStatus.configured,
      );
      expect(snapshot.capturedAt, now);
    });

    test('perfil incompleto continua explícito: snapshot parcial, sem CNPJ '
        'fabricado', () async {
      final setup = build(profile: sampleIncompleteCompanyProfile());

      final result = await setup.resolver.capture(
        quoteId: 'asst-quote-3',
        timestamp: now,
      );

      expect(
        result.snapshot!.captureStatus,
        QuoteCompanyCaptureStatus.incomplete,
      );
      expect(result.snapshot!.identification.cnpjDigits, isNull);
    });

    test('copia a logo do perfil e devolve a referência congelada', () async {
      final profiles = FakeCompanyProfileRepository(
        initialProfile: sampleConfiguredCompanyProfile(
          timestamp: now,
          logoReference: 'settings/logo/profile_1.png',
        ),
      );
      final logo = FakeQuoteCompanyLogoStorageService();
      logo.seedSettingsLogo(
        'settings/logo/profile_1.png',
        Uint8List.fromList([1, 2, 3]),
      );
      final resolver = QuoteAssistantCompanySnapshotResolver(
        profiles: profiles,
        coordinator: QuoteNewDraftCompanySnapshotCoordinator(
          logoStorage: logo,
        ),
      );

      final result = await resolver.capture(
        quoteId: 'asst-quote-4',
        timestamp: now,
      );

      expect(result.copiedLogoReference, isNotNull);
      expect(result.snapshot!.logoReference, result.copiedLogoReference);
      expect(
        result.copiedLogoReference,
        contains('asst-quote-4_${now.microsecondsSinceEpoch}'),
      );
      expect(logo.copyCallCount, 1);
    });

    test('rollback libera a logo copiada (nenhum asset órfão)', () async {
      final profiles = FakeCompanyProfileRepository(
        initialProfile: sampleConfiguredCompanyProfile(
          timestamp: now,
          logoReference: 'settings/logo/profile_2.png',
        ),
      );
      final logo = FakeQuoteCompanyLogoStorageService();
      logo.seedSettingsLogo(
        'settings/logo/profile_2.png',
        Uint8List.fromList([4, 5, 6]),
      );
      final resolver = QuoteAssistantCompanySnapshotResolver(
        profiles: profiles,
        coordinator: QuoteNewDraftCompanySnapshotCoordinator(
          logoStorage: logo,
        ),
      );

      final captured = await resolver.capture(
        quoteId: 'asst-quote-5',
        timestamp: now,
      );
      expect(await logo.exists(captured.copiedLogoReference!), isTrue);

      await resolver.rollback(captured);

      expect(logo.deleteLog, contains(captured.copiedLogoReference));
      expect(await logo.exists(captured.copiedLogoReference!), isFalse);
    });

    test('rollback de captura nula não faz nada', () async {
      final setup = build();

      await setup.resolver.rollback(null);

      expect(setup.logo.deleteLog, isEmpty);
    });

    test('falha ao ler o perfil propaga — o adapter aborta a escrita', () async {
      final setup = build();
      setup.profiles.shouldFailOnNextOperation = true;

      expect(
        () => setup.resolver.capture(quoteId: 'asst-quote-6', timestamp: now),
        throwsA(isA<StateError>()),
      );
    });
  });
}
