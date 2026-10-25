import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/whatsapp_onboarding_state.dart';

/// D1.2 — cliente da Edge Function `whatsapp-onboarding`.
///
/// Só envia `code`/`wabaId`/`phoneNumberId`/`pin`. O `APP_SECRET` e o token da
/// Meta vivem exclusivamente no servidor — este cliente não tem como vazá-los.
///
/// Sem `confirm`, a função responde em **dry-run** e não toca a Meta. Por isso
/// o parâmetro é opcional e o chamador precisa optar explicitamente.
class WhatsAppOnboardingClient {
  WhatsAppOnboardingClient({
    required http.Client httpClient,
    required String endpoint,
    required String apiKey,
    this.requestTimeout = const Duration(seconds: 30),
  }) : _http = httpClient,
       _endpoint = endpoint.trim(),
       _apiKey = apiKey.trim();

  final http.Client _http;
  final String _endpoint;
  final String _apiKey;
  final Duration requestTimeout;

  bool get isConfigured => _endpoint.isNotEmpty && _apiKey.isNotEmpty;

  Uri get _url {
    final base = _endpoint.endsWith('/')
        ? _endpoint.substring(0, _endpoint.length - 1)
        : _endpoint;
    return Uri.parse('$base/onboard');
  }

  Future<WhatsAppOnboardingResponse> onboard({
    required String code,
    required String wabaId,
    required String phoneNumberId,
    required String pin,
    String? confirm,
  }) async {
    if (!isConfigured) {
      return const WhatsAppOnboardingResponse(
        ok: false,
        dryRun: true,
        steps: [],
        errorCode: 'not_configured',
      );
    }

    http.Response response;
    try {
      response = await _http
          .post(
            _url,
            headers: {
              'Authorization': 'Bearer $_apiKey',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'code': code,
              'wabaId': wabaId,
              'phoneNumberId': phoneNumberId,
              'pin': pin,
              'confirm': ?confirm,
            }),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      return const WhatsAppOnboardingResponse(
        ok: false,
        dryRun: true,
        steps: [],
        errorCode: 'timeout',
      );
    } on http.ClientException {
      return const WhatsAppOnboardingResponse(
        ok: false,
        dryRun: true,
        steps: [],
        errorCode: 'unavailable',
      );
    }

    Map<String, dynamic> decoded = const {};
    try {
      final parsed = jsonDecode(utf8.decode(response.bodyBytes));
      if (parsed is Map<String, dynamic>) decoded = parsed;
    } on FormatException {
      decoded = const {};
    }

    final steps = <WhatsAppOnboardingStep>[];
    final rawSteps = decoded['steps'];
    if (rawSteps is List) {
      for (final raw in rawSteps) {
        final step = WhatsAppOnboardingStep.tryParse(raw);
        if (step != null) steps.add(step);
      }
    }

    final error = decoded['error'];
    final errorCode = error is Map<String, dynamic>
        ? error['code']?.toString()
        : null;

    return WhatsAppOnboardingResponse(
      ok: response.statusCode >= 200 &&
          response.statusCode < 300 &&
          decoded['ok'] == true,
      dryRun: decoded['dryRun'] != false,
      steps: steps,
      errorCode: errorCode,
    );
  }
}
