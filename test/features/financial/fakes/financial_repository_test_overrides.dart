import 'package:eventpro/features/financial/providers/financial_category_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_clock_provider.dart';
import 'package:eventpro/features/financial/providers/financial_entry_repository_provider.dart';
import 'package:eventpro/features/financial/providers/financial_receipt_repository_provider.dart';
import 'package:flutter_riverpod/misc.dart';

import 'fake_financial_category_repository.dart';
import 'fake_financial_entry_repository.dart';
import 'fake_financial_receipt_repository.dart';

List<Override> financialRepositoryOverrides({
  FakeFinancialEntryRepository? entryRepository,
  FakeFinancialCategoryRepository? categoryRepository,
  FakeFinancialReceiptRepository? receiptRepository,
  DateTime Function()? clock,
}) {
  return [
    financialEntryRepositoryProvider.overrideWithValue(
      entryRepository ?? FakeFinancialEntryRepository(),
    ),
    financialCategoryRepositoryProvider.overrideWithValue(
      categoryRepository ?? FakeFinancialCategoryRepository(),
    ),
    financialReceiptRepositoryProvider.overrideWithValue(
      receiptRepository ?? FakeFinancialReceiptRepository(),
    ),
    if (clock != null) financialClockProvider.overrideWithValue(clock),
  ];
}
