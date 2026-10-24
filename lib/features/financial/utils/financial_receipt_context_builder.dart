import 'package:eventpro/core/formatting/text_input_masks.dart';
import 'package:eventpro/features/clients/utils/client_display_formatter.dart';
import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_receipt_draft.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/settings/models/company_profile.dart';
import 'package:eventpro/features/settings/utils/company_profile_presenter.dart';

/// Valores iniciais do formulário de emissão, montados a partir dos dados REAIS
/// já cadastrados.
///
/// Nada aqui é inventado: quando um dado não existe, o campo fica vazio e é
/// listado em [missingFields] para que o usuário saiba exatamente o que falta
/// completar — o recibo nunca imprime um dado fiscal fictício.
class FinancialReceiptContext {
  const FinancialReceiptContext({
    required this.snapshot,
    required this.missingFields,
    this.providerConfigured = true,
  });

  final FinancialReceiptSnapshot snapshot;

  /// Rótulos amigáveis dos dados ausentes (`CNPJ da empresa`, etc.).
  final List<String> missingFields;

  /// `false` quando nem o nome da empresa está cadastrado — nesse caso a
  /// emissão fica bloqueada até o cadastro ser completado.
  final bool providerConfigured;
}

abstract class FinancialReceiptContextBuilder {
  static FinancialReceiptContext build({
    required FinancialEntry entry,
    CompanyProfile? companyProfile,
    Quote? quote,
  }) {
    final providerName = companyProfile?.tradeName.trim() ?? '';
    final providerAddress = companyProfile == null
        ? null
        : CompanyProfilePresenter.addressSummary(companyProfile.address);
    final providerDocument = CompanyProfilePresenter.formatCnpj(
      companyProfile?.cnpjDigits,
    );
    final providerPhone = _formatPhone(companyProfile);
    final providerEmail = _clean(companyProfile?.email);

    final client = quote?.clientSnapshot;
    final payerName = client?.displayName.trim() ?? '';
    final payerDocument = _formatClientDocument(client);

    final eventName = _clean(quote?.eventSnapshot.name);
    final serviceDescription = _buildServiceDescription(entry, eventName);

    final missingFields = <String>[];
    if (providerDocument == null) {
      missingFields.add('CNPJ/CPF da empresa');
    }
    if (providerAddress == null || providerAddress.isEmpty) {
      missingFields.add('endereço da empresa');
    }
    if (providerPhone == null && providerEmail == null) {
      missingFields.add('telefone/e-mail da empresa');
    }
    if (payerName.isEmpty) {
      missingFields.add('nome do pagador');
    }
    if (payerDocument == null) {
      missingFields.add('CPF/CNPJ do pagador');
    }

    final issuedPlace = _issuedPlace(companyProfile);

    return FinancialReceiptContext(
      providerConfigured: providerName.isNotEmpty,
      missingFields: missingFields,
      snapshot: FinancialReceiptSnapshot(
        providerName: providerName,
        providerLegalName: _clean(companyProfile?.legalName),
        providerDocument: providerDocument,
        providerAddress: providerAddress == null || providerAddress.isEmpty
            ? null
            : providerAddress,
        providerPhone: providerPhone,
        providerEmail: providerEmail,
        payerName: payerName,
        payerDocument: payerDocument,
        serviceDescription: serviceDescription,
        quoteNumber: _clean(quote?.number),
        eventName: eventName,
        eventDate: quote?.eventSnapshot.date,
        issuedPlace: issuedPlace,
      ),
    );
  }

  /// Descrição do serviço: usa a descrição real do lançamento e, quando o
  /// evento tem nome, complementa com ele — sem inventar texto genérico.
  static String _buildServiceDescription(FinancialEntry entry, String? event) {
    final base = entry.description.trim();
    if (event == null || event.isEmpty) {
      return base;
    }
    if (base.toLowerCase().contains(event.toLowerCase())) {
      return base;
    }
    return base.isEmpty ? event : '$base — $event';
  }

  static String? _formatClientDocument(QuoteClientSnapshot? client) {
    final digits = client?.document?.replaceAll(RegExp(r'\D'), '');
    if (digits == null || digits.isEmpty) {
      return null;
    }
    final type = client!.type == QuoteClientType.company
        ? '##.###.###/####-##'
        : '###.###.###-##';
    final formatted = applyDigitMask(digits, type);
    return formatted.isEmpty ? null : formatted;
  }

  static String? _formatPhone(CompanyProfile? profile) {
    final digits =
        _clean(profile?.whatsAppDigits) ?? _clean(profile?.phoneDigits);
    if (digits == null) {
      return null;
    }
    final formatted = ClientDisplayFormatter.formatPhone(digits);
    return formatted.isEmpty ? digits : formatted;
  }

  static String? _issuedPlace(CompanyProfile? profile) {
    final city = _clean(profile?.address.city);
    final state = _clean(profile?.address.state);
    if (city == null && state == null) {
      return null;
    }
    if (city != null && state != null) {
      return '$city/$state';
    }
    return city ?? state;
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }
}
