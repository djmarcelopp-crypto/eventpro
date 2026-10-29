import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/module_reader/module_reader.dart';
import '../client_type.dart';
import '../models/client.dart';
import '../utils/client_city_state_formatter.dart';
import '../utils/client_date_formatter.dart';
import '../utils/client_display_formatter.dart';

/// PAISAGEM — ficha ampliada do cliente.
///
/// Só campos que existem no modelo: nada é calculado aqui além de juntar o
/// endereço em uma linha legível. A navegação continua sendo a ficha completa
/// (`client_detail_screen`), acionada pelo botão do painel.
class ClientReaderPanel extends StatelessWidget {
  const ClientReaderPanel({
    super.key,
    required this.client,
    required this.onOpenDetail,
  });

  final Client client;
  final VoidCallback onOpenDetail;

  String? get _addressLine {
    final address = client.address;
    if (address == null) {
      return null;
    }
    final parts = <String>[
      if (_has(address.street)) address.street!.trim(),
      if (_has(address.number)) 'nº ${address.number!.trim()}',
      if (_has(address.complement)) address.complement!.trim(),
      if (_has(address.neighborhood)) address.neighborhood!.trim(),
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  static bool _has(String? value) => value != null && value.trim().isNotEmpty;

  String? get _cityStateLine {
    final address = client.address;
    if (address == null) {
      return ClientCityStateFormatter.format(client);
    }
    final city = _has(address.city) ? address.city!.trim() : null;
    final state = _has(address.state) ? address.state!.trim() : null;
    if (city == null && state == null) {
      return ClientCityStateFormatter.format(client);
    }
    if (city == null) return state;
    if (state == null) return city;
    return '$city/$state';
  }

  @override
  Widget build(BuildContext context) {
    final typeAbbrev = client.type == ClientType.individual ? 'PF' : 'PJ';
    final contactSection = <Widget>[
      if (_has(client.whatsApp))
        ModuleReaderRow(
          label: 'WhatsApp',
          value: ClientDisplayFormatter.formatWhatsApp(client.whatsApp!),
        ),
      if (_has(client.phone))
        ModuleReaderRow(
          label: 'Telefone',
          value: ClientDisplayFormatter.formatPhone(client.phone!),
        ),
      if (_has(client.email))
        ModuleReaderRow(label: 'E-mail', value: client.email!.trim()),
      if (_has(client.instagram))
        ModuleReaderRow(label: 'Instagram', value: client.instagram!.trim()),
    ];

    final documentSection = <Widget>[
      if (_has(client.document))
        ModuleReaderRow(
          label: ClientDisplayFormatter.documentLabel(client.type),
          value: ClientDisplayFormatter.formatDocument(
            client.type,
            client.document!,
          ),
        ),
      if (_addressLine != null)
        ModuleReaderRow(label: 'Endereço', value: _addressLine!),
      if (_has(client.address?.postalCode))
        ModuleReaderRow(label: 'CEP', value: client.address!.postalCode!.trim()),
      if (_cityStateLine != null)
        ModuleReaderRow(label: 'Cidade/UF', value: _cityStateLine!),
    ];

    final recordSection = <Widget>[
      ModuleReaderRow(
        label: 'Cadastrado em',
        value: ClientDateFormatter.formatRegistrationDate(client.createdAt),
      ),
      if (client.birthday != null)
        ModuleReaderRow(
          label: 'Aniversário',
          value: ClientDateFormatter.formatBirthday(client.birthday!),
        ),
      if (_has(client.internalNotes))
        ModuleReaderRow(label: 'Observações', value: client.internalNotes!.trim()),
    ];

    return ModuleReaderPanel(
      eyebrow: '${client.type.label} · $typeAbbrev',
      title: client.name,
      subtitle: _has(client.tradeName) ? client.tradeName!.trim() : null,
      badge: ModuleReaderBadge(label: typeAbbrev),
      sections: [
        if (contactSection.isNotEmpty)
          ModuleReaderSection(
            title: 'Contato',
            child: Column(children: contactSection),
          )
        else
          ModuleReaderSection(
            title: 'Contato',
            child: Text(
              'Nenhum contato cadastrado para este cliente.',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ),
        if (documentSection.isNotEmpty)
          ModuleReaderSection(
            title: 'Documento e endereço',
            child: Column(children: documentSection),
          ),
        ModuleReaderSection(
          title: 'Ficha',
          child: Column(children: recordSection),
        ),
      ],
      actions: [
        ModuleReaderAction(
          label: 'Abrir ficha completa',
          icon: Icons.open_in_new_rounded,
          primary: true,
          onPressed: onOpenDetail,
        ),
        ModuleReaderAction(
          label: 'Ver orçamentos',
          icon: Icons.request_quote_outlined,
          onPressed: () => context.go(AppRoutes.quotes),
        ),
      ],
    );
  }
}
