// INTEGRAÇÃO — o adapter do orçamento do assistente sobre a COMPOSIÇÃO REAL.
//
// Este teste não usa test doubles para a cadeia do emissor: monta exatamente os
// objetos de produção —
//
//   QuoteAssistantWriteAdapter
//     → QuoteAssistantCompanySnapshotResolver (porta de produção)
//       → DriftCompanyProfileRepository (perfil real, banco real em memória)
//       → QuoteNewDraftCompanySnapshotCoordinator
//         → LocalQuoteCompanyLogoStorageService
//           → LocalAppImageCopyService (arquivos reais num diretório temporário)
//     → QuoteDraftCreationService → DriftQuoteRepository → QuotesDao (Drift)
//
// — e prova que um rascunho criado pelo assistente recebe e PERSISTE o snapshot
// da empresa emissora quando existe perfil configurado, nasce elegível para PDF,
// e que sem perfil o resultado é explícito e seguro (nada é inventado).
//
// Nada real é tocado: o banco é `NativeDatabase.memory()` e as imagens vivem num
// diretório temporário criado e destruído por este teste.

import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/media/services/app_image_memory_cache.dart';
import 'package:eventpro/core/media/services/local_app_image_copy_service.dart';
import 'package:eventpro/features/assistant/domain/write/assistant_write_transaction.dart';
import 'package:eventpro/features/assistant/models/assistant_execution_context.dart';
import 'package:eventpro/features/assistant/models/assistant_execution_mode.dart';
import 'package:eventpro/features/assistant/models/assistant_execution_token.dart';
import 'package:eventpro/features/assistant/models/assistant_integration_mode.dart';
import 'package:eventpro/features/assistant/models/assistant_write_capability.dart';
import 'package:eventpro/features/assistant/models/assistant_write_entity_state.dart';
import 'package:eventpro/features/assistant/models/assistant_write_idempotency_key.dart';
import 'package:eventpro/features/assistant/models/assistant_write_idempotency_status.dart';
import 'package:eventpro/features/assistant/models/assistant_write_operation.dart';
import 'package:eventpro/features/assistant/models/assistant_write_payload.dart';
import 'package:eventpro/features/assistant/models/assistant_write_request.dart';
import 'package:eventpro/features/assistant/models/assistant_write_target.dart';
import 'package:eventpro/features/assistant/models/assistant_write_transaction_status.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_write_adapter.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/data/services/local_quote_company_logo_storage_service.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_eligibility.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:eventpro/features/settings/data/repositories/drift_company_profile_repository.dart';
import 'package:eventpro/features/settings/data/services/local_company_logo_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../quotes_test_helpers.dart';

void main() {
  group('INTEGRAÇÃO — composição real do adapter do assistente', () {
    final now = DateTime(2026, 10, 11, 13, 30);
    const settingsLogoReference = 'settings/logo/logo_profile.png';

    late Directory tmp;
    late AppDatabase db;
    late DriftQuoteRepository quotes;
    late DriftCompanyProfileRepository profiles;
    late QuoteAssistantWriteAdapter adapter;

    Directory settingsLogoDir() => Directory('${tmp.path}/settings_logo');

    Directory committedAssetsDir() => Directory(
      '${tmp.path}/${LocalQuoteCompanyLogoStorageService.committedDirectoryName}',
    );

    List<File> committedAssets() => committedAssetsDir().existsSync()
        ? committedAssetsDir().listSync().whereType<File>().toList()
        : const [];

    Future<void> seedSettingsLogo() async {
      final dir = settingsLogoDir();
      await dir.create(recursive: true);
      await File(
        '${dir.path}/logo_profile.png',
      ).writeAsBytes(Uint8List.fromList(const [137, 80, 78, 71, 13, 10]));
    }

    AssistantWriteTransaction tx({
      String key = 'idem-int-1',
      String client = 'Maria',
      String clientType = 'individual',
      String item = 'Som',
    }) {
      final payload = AssistantWritePayload(
        operation: AssistantWriteOperation.create,
        target: AssistantWriteTarget.quote,
        requestedState: AssistantWriteEntityState.draft,
        clientDisplayName: client,
        clientType: clientType,
        lineItemName: item,
        lineItemUnitPriceCents: '150000',
        attributes: const {'eventName': 'Aniversário', 'guestCount': '120'},
      );
      return AssistantWriteTransaction(
        id: 'tx-int-1',
        request: AssistantWriteRequest(
          id: 'wr-int-1',
          requestId: 'req-int-1',
          operation: AssistantWriteOperation.create,
          target: AssistantWriteTarget.quote,
          capability: AssistantWriteCapability.createQuote,
          idempotencyKey: AssistantWriteIdempotencyKey(key),
          requestedState: AssistantWriteEntityState.draft,
        ),
        payload: payload,
        context: AssistantExecutionContext(
          requestId: 'req-int-1',
          token: const AssistantExecutionToken('tok-int-1'),
          mode: AssistantExecutionMode.production,
          integrationMode: AssistantIntegrationMode.none,
          timestamp: now,
        ),
        idempotencyKey: AssistantWriteIdempotencyKey(key),
      );
    }

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('quote_assistant_snapshot_');
      db = AppDatabase(NativeDatabase.memory());
      quotes = DriftQuoteRepository(db);
      profiles = DriftCompanyProfileRepository(db);

      final cache = AppImageMemoryCache();
      final copyService = LocalAppImageCopyService(
        cache: cache,
        sourcePrefixToDirectoryName: {
          LocalCompanyLogoStorageService.committedPrefix: 'settings_logo',
        },
        targetPrefixToDirectoryName: {
          LocalQuoteCompanyLogoStorageService.committedPrefix:
              LocalQuoteCompanyLogoStorageService.committedDirectoryName,
        },
        documentsDirectoryProvider: () async => tmp,
      );
      final logoStorage = LocalQuoteCompanyLogoStorageService(
        cache: cache,
        copyService: copyService,
        documentsDirectoryProvider: () async => tmp,
      );

      adapter = QuoteAssistantWriteAdapter(
        QuoteDraftCreationService(quotes, clock: () => now),
        companySnapshotPort: QuoteAssistantCompanySnapshotResolver(
          profiles: profiles,
          coordinator: QuoteNewDraftCompanySnapshotCoordinator(
            logoStorage: logoStorage,
          ),
        ),
      );
    });

    tearDown(() async {
      await db.close();
      if (tmp.existsSync()) {
        await tmp.delete(recursive: true);
      }
    });

    test(
      'perfil configurado: o rascunho do assistente PERSISTE o snapshot da '
      'empresa emissora e nasce elegível para PDF',
      () async {
        await seedSettingsLogo();
        await profiles.upsert(
          sampleConfiguredCompanyProfile(
            timestamp: now,
            logoReference: settingsLogoReference,
          ),
        );

        final key = AssistantWriteIdempotencyKey('idem-int-1');
        final result = await adapter.execute(tx());

        expect(result.executed, isTrue);
        expect(result.mutatedErp, isTrue);
        expect(
          result.transactionStatus,
          AssistantWriteTransactionStatus.committed,
        );
        expect(
          result.warnings,
          isNot(contains(QuoteAssistantWriteAdapter.missingIssuerWarning)),
        );

        // O que importa é o que ficou PERSISTIDO, não o retorno em memória.
        final persisted = await quotes.findById(key.derivedDraftId);
        expect(persisted, isNotNull);

        final snapshot = persisted!.companySnapshot;
        expect(snapshot, isNotNull);
        expect(snapshot!.captureStatus, QuoteCompanyCaptureStatus.configured);
        expect(snapshot.identification.tradeName, 'DJ Marcelo PP');
        expect(snapshot.identification.cnpjDigits, '11222333000181');
        expect(snapshot.capturedAt, now);
        expect(snapshot.logoReference, isNotNull);
        expect(
          snapshot.logoReference,
          startsWith(LocalQuoteCompanyLogoStorageService.committedPrefix),
        );

        expect(
          QuotePdfEligibility.evaluate(persisted),
          isA<QuotePdfEligibilityAllowed>(),
        );

        // Exatamente uma logo congelada — e ela existe em disco.
        final assets = committedAssets();
        expect(assets, hasLength(1));
        expect(await assets.single.readAsBytes(), isNotEmpty);
        expect(
          snapshot.logoReference,
          endsWith(assets.single.uri.pathSegments.last),
        );
      },
    );

    test(
      'sem perfil configurado: cria o rascunho sem emissor, com aviso '
      'explícito, PDF bloqueado e nenhum dado fiscal inventado',
      () async {
        final key = AssistantWriteIdempotencyKey('idem-int-2');
        final result = await adapter.execute(tx(key: 'idem-int-2'));

        expect(result.executed, isTrue);
        expect(
          result.warnings,
          contains(QuoteAssistantWriteAdapter.missingIssuerWarning),
        );

        final persisted = await quotes.findById(key.derivedDraftId);
        expect(persisted, isNotNull);
        expect(persisted!.companySnapshot, isNull);

        final eligibility = QuotePdfEligibility.evaluate(persisted);
        expect(eligibility, isA<QuotePdfEligibilityBlocked>());
        expect(
          (eligibility as QuotePdfEligibilityBlocked).message,
          QuotePdfEligibility.missingCompanySnapshotMessage,
        );

        final row = await db
            .customSelect('SELECT COUNT(*) AS c FROM quote_company_snapshots')
            .getSingle();
        expect(row.read<int>('c'), 0);

        // Sem perfil nada é copiado: nenhum asset órfão.
        expect(committedAssets(), isEmpty);
      },
    );

    test(
      'replay idempotente: um único orçamento persistido e nenhuma logo '
      'duplicada ou apagada',
      () async {
        await seedSettingsLogo();
        await profiles.upsert(
          sampleConfiguredCompanyProfile(
            timestamp: now,
            logoReference: settingsLogoReference,
          ),
        );

        final first = await adapter.execute(tx());
        final second = await adapter.execute(tx());

        expect(first.mutatedErp, isTrue);
        expect(first.idempotencyStatus, AssistantWriteIdempotencyStatus.firstExecution);
        expect(
          second.idempotencyStatus,
          AssistantWriteIdempotencyStatus.replayed,
        );
        expect(second.mutatedErp, isFalse);
        expect(second.draftId, first.draftId);
        expect(second.summary, contains('já existia'));

        final all = await quotes.listAll();
        expect(all, hasLength(1));

        final persistedSnapshot = all.single.companySnapshot;
        expect(persistedSnapshot, isNotNull);
        expect(
          QuotePdfEligibility.evaluate(all.single),
          isA<QuotePdfEligibilityAllowed>(),
        );

        // A tentativa repetida não pode deixar lixo nem apagar a logo do
        // rascunho que permaneceu.
        final assets = committedAssets();
        expect(assets, hasLength(1));
        expect(
          persistedSnapshot!.logoReference,
          endsWith(assets.single.uri.pathSegments.last),
        );
        expect(
          File(
            '${committedAssetsDir().path}/'
            '${persistedSnapshot.logoReference!.split('/').last}',
          ).existsSync(),
          isTrue,
        );
      },
    );

    test(
      'cliente provisório (sem cadastro fiscal) continua suportado e recebe o '
      'snapshot da empresa',
      () async {
        await seedSettingsLogo();
        await profiles.upsert(
          sampleConfiguredCompanyProfile(
            timestamp: now,
            logoReference: settingsLogoReference,
          ),
        );

        final key = AssistantWriteIdempotencyKey('idem-int-4');
        final result = await adapter.execute(
          tx(key: 'idem-int-4', client: 'Aniversário da Ana', item: 'DJ'),
        );

        expect(result.executed, isTrue);

        final persisted = await quotes.findById(key.derivedDraftId);
        expect(persisted, isNotNull);
        expect(persisted!.clientSnapshot.displayName, 'Aniversário da Ana');
        expect(persisted.clientSnapshot.document, isNull);
        expect(persisted.companySnapshot, isNotNull);
        expect(
          QuotePdfEligibility.evaluate(persisted),
          isA<QuotePdfEligibilityAllowed>(),
        );
      },
    );
  });
}
