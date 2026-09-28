import 'package:eventpro/features/quotes/providers/quote_company_logo_storage_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/settings/providers/company_profile_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pdf/services/contract_pdf_export_service.dart';
import '../pdf/services/contract_pdf_generator_service.dart';
import '../pdf/services/contract_pdf_opener_service.dart';
import '../pdf/services/contract_pdf_share_service.dart';
import 'contract_clause_repository_provider.dart';
import 'contract_event_snapshot_repository_provider.dart';

final contractPdfGeneratorServiceProvider =
    Provider<ContractPdfGeneratorService>((ref) {
      return ContractPdfGeneratorService(
        quoteRepository: ref.watch(quoteRepositoryProvider),
        clauseRepository: ref.watch(contractClauseRepositoryProvider),
        companyProfileRepository: ref.watch(companyProfileRepositoryProvider),
        logoStorage: ref.watch(quoteCompanyLogoStorageProvider),
        // Os DADOS DO EVENTO do PDF vêm do snapshot congelado do contrato.
        eventSnapshotRepository: ref.watch(
          contractEventSnapshotRepositoryProvider,
        ),
      );
    });

final contractPdfExportServiceProvider = Provider<ContractPdfExportService>(
  (ref) => const PlatformContractPdfExportService(),
);

final contractPdfOpenerServiceProvider = Provider<ContractPdfOpenerService>(
  (ref) => const PlatformContractPdfOpenerService(),
);

/// Compartilhamento nativo do PDF (share sheet do sistema). Reutilizado por
/// "Reenviar contrato" — não cria infraestrutura paralela de arquivos.
final contractPdfShareServiceProvider = Provider<ContractPdfShareService>(
  (ref) => const PlatformContractPdfShareService(),
);
