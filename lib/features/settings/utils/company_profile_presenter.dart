import 'package:eventpro/core/formatting/text_input_masks.dart';

import '../models/company_address.dart';
import '../models/company_profile.dart';

abstract class CompanyProfilePresenter {
  static String? formatPrimaryContact(CompanyProfile profile) {
    final whatsApp = profile.whatsAppDigits;
    if (whatsApp != null && whatsApp.isNotEmpty) {
      return _formatContactDigits(
        whatsApp,
        BrazilianWhatsAppInputFormatter.formatFromDigits,
      );
    }

    final phone = profile.phoneDigits;
    if (phone != null && phone.isNotEmpty) {
      return _formatContactDigits(
        phone,
        BrazilianPhoneInputFormatter.formatFromDigits,
      );
    }

    final email = profile.email?.trim();
    if (email != null && email.isNotEmpty) {
      return email;
    }

    return null;
  }

  static String displayName(CompanyProfile? profile) {
    if (profile == null) {
      return 'Dados da empresa não configurados';
    }
    return profile.tradeName;
  }

  /// Nome curto para saudações ("Boa noite, Marcelo.").
  ///
  /// Ordem: **representante legal** → **nome fantasia** → **razão social**.
  /// Rótulos de exemplo ("Representante", "Empresa Demonstração") são pulados:
  /// a Home nunca saúda o placeholder. Sem nenhum nome real, devolve `null` —
  /// a saudação então aparece sem nome, em vez de inventar um.
  static String? greetingName(CompanyProfile? profile) {
    if (profile == null) return null;
    final candidates = <String?>[
      profile.legalRepresentative?.fullName,
      profile.tradeName,
      profile.legalName,
    ];
    for (final candidate in candidates) {
      final raw = candidate?.trim() ?? '';
      if (raw.isEmpty) continue;
      final first = _firstNameOf(raw);
      if (_isPlaceholder(first)) continue;
      return first;
    }
    return null;
  }

  /// Rótulos de exemplo do cadastro/demonstração — nunca são nome de gente.
  static const List<String> _placeholderWords = [
    'representante',
    'personalize',
    'dados',
    'demonstracao',
    'demonstração',
    'demo',
    'exemplo',
    'usuario',
    'usuário',
    'cliente',
    'empresa',
    'teste',
  ];

  static bool _isPlaceholder(String word) {
    final low = word.toLowerCase();
    return _placeholderWords.any(low.startsWith);
  }

  static String _firstNameOf(String fullName) {
    final first = fullName.split(RegExp(r'\s+')).first;
    if (first.isEmpty) return fullName;
    return first[0].toUpperCase() + first.substring(1);
  }

  static String? formatCnpj(String? digits) {
    if (digits == null || digits.isEmpty) {
      return null;
    }
    return applyDigitMask(digits, '##.###.###/####-##');
  }

  static String addressSummary(CompanyAddress address) {
    final parts = <String>[];

    void addPart(String? value) {
      final trimmed = value?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        parts.add(trimmed);
      }
    }

    addPart(address.street);
    addPart(address.number);
    addPart(address.neighborhood);
    addPart(address.city);
    addPart(address.state);

    if (parts.isEmpty) {
      return '';
    }

    return parts.join(', ');
  }

  static String _formatContactDigits(
    String digits,
    String Function(String) formatter,
  ) {
    final formatted = formatter(digits);
    if (formatted.isEmpty) {
      return digits;
    }
    return formatted;
  }
}
