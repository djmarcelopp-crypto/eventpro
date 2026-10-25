import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/features/financial/providers/financial_category_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_entry_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_entry_service_provider.dart';
import 'package:eventpro/features/financial/providers/financial_receipt_service_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/invoice_reversal_service.dart';
import 'billing_clock_provider.dart';
import 'invoice_repository_provider.dart';

/// Provides the auditable estorno orchestrator used by the invoice workflow
/// when a paid invoice is reversed (paid → reversed).
final invoiceReversalServiceProvider = Provider<InvoiceReversalService>((ref) {
  return InvoiceReversalService(
    invoiceRepository: ref.watch(invoiceRepositoryProvider),
    entryService: ref.watch(financialEntryServiceProvider),
    categoryRepository: ref.watch(financialCategoryRepositoryProvider),
    entryRepository: ref.watch(financialEntryRepositoryProvider),
    database: ref.watch(appDatabaseProvider),
    receiptService: ref.watch(financialReceiptServiceProvider),
    clock: ref.watch(billingClockProvider),
  );
});
