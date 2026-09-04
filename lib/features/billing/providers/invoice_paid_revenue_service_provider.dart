import 'package:eventpro/core/database/database_provider.dart';
import 'package:eventpro/features/financial/providers/financial_category_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_entry_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_entry_service_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/invoice_paid_revenue_service.dart';
import 'billing_clock_provider.dart';
import 'invoice_repository_provider.dart';

/// Provides the automatic Faturamento → Financeiro orchestrator used by the
/// invoice workflow when an invoice is marked as paid.
final invoicePaidRevenueServiceProvider = Provider<InvoicePaidRevenueService>((
  ref,
) {
  return InvoicePaidRevenueService(
    invoiceRepository: ref.watch(invoiceRepositoryProvider),
    entryService: ref.watch(financialEntryServiceProvider),
    categoryRepository: ref.watch(financialCategoryRepositoryProvider),
    entryRepository: ref.watch(financialEntryRepositoryProvider),
    database: ref.watch(appDatabaseProvider),
    clock: ref.watch(billingClockProvider),
  );
});
