import 'package:eventpro/features/quotes/providers/quote_company_logo_storage_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/settings/providers/company_profile_repository_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pdf/services/contract_pdf_export_service.dart';
import '../pdf/services/contract_pdf_generator_service.dart';
import '../pdf/services/contract_pdf_opener_service.dart';
import 'contract_clause_repository_provider.dart';

final contractPdfGeneratorServiceProvider =
    Provider<ContractPdfGeneratorService>((ref) {
  return ContractPdfGeneratorService(
    quoteRepository: ref.watch(quoteRepositoryProvider),
    clauseRepository: ref.watch(contractClauseRepositoryProvider),
    companyProfileRepository: ref.watch(companyProfileRepositoryProvider),
    logoStorage: ref.watch(quoteCompanyLogoStorageProvider),
  );
});

final contractPdfExportServiceProvider = Provider<ContractPdfExportService>(
  (ref) => const PlatformContractPdfExportService(),
);

final contractPdfOpenerServiceProvider = Provider<ContractPdfOpenerService>(
  (ref) => const PlatformContractPdfOpenerService(),
);
