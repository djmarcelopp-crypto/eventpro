import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../client_type.dart';
import '../models/client.dart';
import '../utils/client_city_state_formatter.dart';
import '../utils/client_display_formatter.dart';
import 'client_avatar.dart';

class ClientListItem extends StatelessWidget {
  const ClientListItem({
    super.key,
    required this.client,
    required this.onTap,
  });

  final Client client;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tradeName = client.tradeName?.trim();
    final hasTradeName = tradeName != null && tradeName.isNotEmpty;
    final primaryName = hasTradeName ? tradeName : client.name;
    final cityState = ClientCityStateFormatter.format(client);
    final phone = client.phone;
    final whatsApp = client.whatsApp;
    final primaryContact = whatsApp?.isNotEmpty == true
        ? ClientDisplayFormatter.formatWhatsApp(whatsApp!)
        : (phone?.isNotEmpty == true
            ? ClientDisplayFormatter.formatPhone(phone!)
            : null);
    final typeAbbrev = client.type == ClientType.individual ? 'PF' : 'PJ';
    final meta = cityState == null ? typeAbbrev : '$typeAbbrev • $cityState';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Row(
            children: [
              ClientAvatar(client: client),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  primaryName,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                meta,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (primaryContact != null) ...[
                const SizedBox(width: 24),
                Text(
                  primaryContact,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.secondaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right,
                color: AppColors.primary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
