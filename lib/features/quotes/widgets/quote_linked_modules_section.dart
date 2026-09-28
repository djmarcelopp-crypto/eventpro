import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../billing/widgets/quote_invoice_section.dart';
import '../../contracts/widgets/quote_contract_section.dart';
import '../../logistics/widgets/quote_vehicle_section.dart';
import 'quote_equipment_section.dart';
import 'quote_team_section.dart';
import 'quote_visual_concept_section.dart';

/// Groups the auxiliary linked-module entries (visual concept, equipment,
/// team, vehicles, contracts and invoicing) into a single card to avoid
/// visual noise on the quote detail, keeping each entry as a clean row
/// separated by a hairline.
class QuoteLinkedModulesSection extends StatelessWidget {
  const QuoteLinkedModulesSection({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      key: const Key('quote_linked_modules_section'),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(title: 'Módulos vinculados'),
          const SizedBox(height: 4),
          QuoteVisualConceptSection(quoteId: quoteId),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
          QuoteEquipmentSection(quoteId: quoteId),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
          QuoteTeamSection(quoteId: quoteId),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
          QuoteVehicleSection(quoteId: quoteId),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
          QuoteContractSection(quoteId: quoteId),
          const Divider(height: 1, thickness: 1, color: AppColors.border),
          QuoteInvoiceSection(quoteId: quoteId),
        ],
      ),
    );
  }
}
