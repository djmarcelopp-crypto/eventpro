import 'package:flutter/material.dart';

import '../../../core/widgets/feedback/module_empty_state.dart';

/// Estado vazio do Financeiro — composição única dos módulos.
///
/// Dois casos, os mesmos de antes: filtro sem resultado (a ação é limpar) e
/// período sem lançamento (a ação é a nova movimentação).
class FinancialEmptyState extends StatelessWidget {
  const FinancialEmptyState({
    super.key,
    this.hasActiveFilters = false,
    this.onClearFilters,
    this.onNewEntry,
  });

  final bool hasActiveFilters;
  final VoidCallback? onClearFilters;
  final VoidCallback? onNewEntry;

  @override
  Widget build(BuildContext context) {
    if (hasActiveFilters) {
      return ModuleEmptyState(
        icon: Icons.filter_alt_off_outlined,
        title: 'Nenhum lançamento com esses filtros',
        message: 'Ajuste ou limpe os filtros para ver outros lançamentos.',
        actionLabel: 'Limpar filtros',
        actionKey: const Key('financial_empty_clear_filters'),
        onAction: onClearFilters,
      );
    }

    return ModuleEmptyState(
      icon: Icons.account_balance_wallet_outlined,
      title: 'Nenhum lançamento no período',
      message: 'Registre receitas e despesas para acompanhar o saldo.',
      actionLabel: 'Nova movimentação',
      actionKey: const Key('financial_empty_new_entry'),
      onAction: onNewEntry,
    );
  }
}
