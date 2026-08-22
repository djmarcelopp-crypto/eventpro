import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/formatting/brazilian_date_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_page_header.dart';
import '../../core/widgets/app_section_header.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/secondary_button.dart';
import '../catalog/utils/catalog_price_formatter.dart';
import '../equipment/models/quote_equipment.dart';
import '../equipment/providers/equipment_provider.dart';
import '../equipment/providers/quote_equipment_provider.dart';
import '../logistics/models/quote_vehicle.dart';
import '../logistics/providers/quote_vehicle_provider.dart';
import '../logistics/providers/vehicle_provider.dart';
import '../quotes/models/quote.dart';
import '../quotes/utils/quote_money.dart';
import '../team/models/quote_team_member.dart';
import '../team/providers/quote_team_provider.dart';
import '../team/providers/team_member_provider.dart';
import '../team/providers/team_role_provider.dart';
import 'models/operational_lot_creation_result.dart';
import 'providers/approved_quotes_provider.dart';
import 'providers/operational_lots_provider.dart';

/// NOVO LOTE OPERACIONAL flow: select an approved quote, confirm its data and
/// create the lot. The final eligibility rule stays in the lot service — the
/// UI only presents eligible (approved) quotes.
///
/// FASE 5: when [initialQuoteId] is provided (e.g. from the "OPERAÇÃO DO
/// EVENTO" entry on an approved quote), the quote is pre-selected and the
/// selection step is skipped — the user lands directly on the confirmation.
class NewOperationalLotScreen extends ConsumerStatefulWidget {
  const NewOperationalLotScreen({super.key, this.initialQuoteId});

  final String? initialQuoteId;

  @override
  ConsumerState<NewOperationalLotScreen> createState() =>
      _NewOperationalLotScreenState();
}

class _NewOperationalLotScreenState extends ConsumerState<NewOperationalLotScreen> {
  String? _selectedQuoteId;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _selectedQuoteId = widget.initialQuoteId;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppPageHeader(title: 'Novo Lote Operacional'),
      body: _selectedQuoteId == null
          ? _QuoteSelectionView(onSelected: (quote) {
              setState(() => _selectedQuoteId = quote.id);
            })
          : _ConfirmView(
              quoteId: _selectedQuoteId!,
              creating: _creating,
              onBackToQuotes: () => setState(() => _selectedQuoteId = null),
              onCreate: _createLot,
            ),
    );
  }

  Future<void> _createLot(String quoteId) async {
    setState(() => _creating = true);
    final result = await ref
        .read(operationalLotsProvider.notifier)
        .createFromQuote(quoteId: quoteId);
    if (!mounted) {
      return;
    }
    setState(() => _creating = false);

    if (result.isSuccess) {
      final lot = result.lot;
      if (context.mounted && lot != null) {
        // FASE 5: cai direto na ficha do lote criado, sem lista intermediária.
        context.pushReplacement(AppRoutes.operationsLotDetail(lot.id));
      }
      return;
    }
    final message = result.errors.isNotEmpty
        ? result.errors.first
        : switch (result.status) {
            OperationalLotCreationStatus.quoteNotFound =>
              'Orçamento não encontrado.',
            OperationalLotCreationStatus.duplicateActiveLot =>
              'Já existe um lote ativo para este orçamento.',
            OperationalLotCreationStatus.failure =>
              'Não foi possível criar o lote. Tente novamente.',
            _ => 'Não foi possível criar o lote.',
          };
    _showError(message);
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: AppColors.white),
        ),
        backgroundColor: AppColors.error,
      ),
    );
  }
}

class _QuoteSelectionView extends ConsumerWidget {
  const _QuoteSelectionView({required this.onSelected});

  final ValueChanged<Quote> onSelected;

  static const _maxContentWidth = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotesAsync = ref.watch(approvedQuotesProvider);

    return quotesAsync.when(
      loading: () => const AppLoadingState(),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Erro ao carregar orçamentos: $error',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error),
          ),
        ),
      ),
      data: (quotes) {
        if (quotes.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Nenhum orçamento aprovado disponível. '
                'Aprove um orçamento antes de criar um lote.',
                style: AppTextStyles.bodyMedium,
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView(
          key: const Key('new_operational_lot_quotes'),
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'SELECIONE O ORÇAMENTO',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Somente orçamentos aprovados podem originar um lote.',
                      style: AppTextStyles.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    for (final quote in quotes)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _QuoteRow(
                          quote: quote,
                          onTap: () => onSelected(quote),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _QuoteRow extends StatelessWidget {
  const _QuoteRow({required this.quote, required this.onTap});

  final Quote quote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = quote.eventSnapshot.date == null
        ? null
        : BrazilianDateFormat.format(quote.eventSnapshot.date!);
    final parts = <String>[
      ?date,
      ?quote.eventSnapshot.venueName,
    ];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('new_operational_lot_quote_${quote.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AppCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const AppIcon(
                  AppIconGlyph.quotes,
                  size: 18,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quote.number,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (quote.eventSnapshot.name != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        quote.eventSnapshot.name!,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.mutedWhite,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      [
                        quote.clientSnapshot.displayName,
                        ...parts,
                      ].join(' • '),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                        fontSize: 11,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const AppIcon(
                AppIconGlyph.chevronRight,
                color: AppColors.primary,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmView extends ConsumerWidget {
  const _ConfirmView({
    required this.quoteId,
    required this.creating,
    required this.onBackToQuotes,
    required this.onCreate,
  });

  final String quoteId;
  final bool creating;
  final VoidCallback onBackToQuotes;
  final ValueChanged<String> onCreate;

  static const _maxContentWidth = 760.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipmentAsync = ref.watch(quoteEquipmentProvider(quoteId));
    final teamAsync = ref.watch(quoteTeamProvider(quoteId));
    final vehiclesAsync = ref.watch(quoteVehicleProvider(quoteId));

    final catalogEquipment = ref.watch(equipmentProvider).value ?? const [];
    final catalogMembers = ref.watch(teamMemberProvider).value ?? const [];
    final catalogRoles = ref.watch(teamRoleProvider).value ?? const [];
    final catalogVehicles = ref.watch(vehicleProvider).value ?? const [];

    final quote = ref
        .watch(approvedQuotesProvider)
        .value
        ?.where((item) => item.id == quoteId)
        .firstOrNull;

    String equipmentName(String id) {
      for (final item in catalogEquipment) {
        if (item.id == id) {
          return item.name;
        }
      }
      return id;
    }

    String memberName(String id) {
      for (final member in catalogMembers) {
        if (member.id == id) {
          return member.name;
        }
      }
      return id;
    }

    String roleName(String id) {
      for (final role in catalogRoles) {
        if (role.id == id) {
          return role.name;
        }
      }
      return id;
    }

    String vehiclePlate(String id) {
      for (final vehicle in catalogVehicles) {
        if (vehicle.id == id) {
          return vehicle.plate;
        }
      }
      return id;
    }

    return ListView(
      key: const Key('new_operational_lot_confirm'),
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'CONFIRMAR DADOS',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Revise os dados do orçamento antes de criar o lote.',
                  style: AppTextStyles.bodyMedium,
                ),
                const SizedBox(height: 16),
                if (quote != null) ...[
                  _EventCard(quote: quote),
                  const SizedBox(height: 16),
                ],
                _EquipmentsCard(
                  items: equipmentAsync.value ?? const [],
                  nameOf: equipmentName,
                ),
                const SizedBox(height: 16),
                _TeamCard(
                  items: teamAsync.value ?? const [],
                  nameOf: memberName,
                  roleNameOf: roleName,
                ),
                const SizedBox(height: 16),
                _VehiclesCard(
                  items: vehiclesAsync.value ?? const [],
                  plateOf: vehiclePlate,
                  driverNameOf: memberName,
                ),
                const SizedBox(height: 24),
                PrimaryButton(
                  key: const Key('new_operational_lot_create'),
                  label: 'CRIAR LOTE',
                  isLoading: creating,
                  onPressed: creating ? null : () => onCreate(quoteId),
                ),
                const SizedBox(height: 12),
                SecondaryButton(
                  label: 'Alterar orçamento',
                  iconWidget: const AppIcon(
                    AppIconGlyph.chevronRight,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  onPressed: creating ? null : onBackToQuotes,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

extension on Iterable<Quote> {
  Quote? get firstOrNull {
    for (final quote in this) {
      return quote;
    }
    return null;
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.quote});

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final date = quote.eventSnapshot.date == null
        ? null
        : BrazilianDateFormat.format(quote.eventSnapshot.date!);

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Evento'),
          const SizedBox(height: 12),
          if (quote.eventSnapshot.name != null)
            Text(
              quote.eventSnapshot.name!,
              style: AppTextStyles.titleMedium,
            ),
          const SizedBox(height: 4),
          Text(
            [
              quote.clientSnapshot.displayName,
              if (date != null) 'Data: $date',
              if (quote.eventSnapshot.venueName != null)
                'Local: ${quote.eventSnapshot.venueName}',
            ].join(' • '),
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}

class _EquipmentsCard extends StatelessWidget {
  const _EquipmentsCard({required this.items, required this.nameOf});

  final List<QuoteEquipment> items;
  final String Function(String id) nameOf;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Equipamentos previstos'),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Text(
              'Nenhum equipamento previsto.',
              style: AppTextStyles.caption,
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(height: 16, color: AppColors.border),
              Row(
                children: [
                  const AppIcon(
                    AppIconGlyph.box,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      nameOf(items[i].equipmentId),
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.mutedWhite,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '× ${items[i].quantity}',
                    style: AppTextStyles.titleSmall.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.items,
    required this.nameOf,
    required this.roleNameOf,
  });

  final List<QuoteTeamMember> items;
  final String Function(String id) nameOf;
  final String Function(String id) roleNameOf;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Equipe'),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Text(
              'Nenhum colaborador previsto.',
              style: AppTextStyles.caption,
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(height: 16, color: AppColors.border),
              Row(
                children: [
                  const AppIcon(
                    AppIconGlyph.team,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nameOf(items[i].teamMemberId),
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.mutedWhite,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          roleNameOf(items[i].roleId),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    CatalogPriceFormatter.format(
                      QuoteMoney.centsToReais(items[i].dailyRate),
                    ),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.mutedWhite,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
        ],
      ),
    );
  }
}

class _VehiclesCard extends StatelessWidget {
  const _VehiclesCard({
    required this.items,
    required this.plateOf,
    required this.driverNameOf,
  });

  final List<QuoteVehicle> items;
  final String Function(String id) plateOf;
  final String Function(String id) driverNameOf;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const AppSectionHeader(title: 'Veículos'),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Text(
              'Nenhum veículo previsto.',
              style: AppTextStyles.caption,
            )
          else
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(height: 16, color: AppColors.border),
              Row(
                children: [
                  const AppIcon(
                    AppIconGlyph.logistics,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      plateOf(items[i].vehicleId),
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.mutedWhite,
                      ),
                    ),
                  ),
                  if (items[i].driverTeamMemberId case final driverId?) ...[
                    const SizedBox(width: 12),
                    Text(
                      driverNameOf(driverId),
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ],
        ],
      ),
    );
  }
}
