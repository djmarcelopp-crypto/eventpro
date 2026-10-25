import 'package:eventpro/features/clients/models/client.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';

import '../models/whatsapp_resolution.dart';

/// D1 — respostas determinísticas do WhatsApp.
///
/// Nenhuma IA generativa: textos fixos baseados apenas em dados reais do
/// OPPER PRO (cliente, orçamento, evento). Nunca inventa informação.
class WhatsAppResponseBuilder {
  const WhatsAppResponseBuilder();

  static const _greetingWords = {
    'oi',
    'ola',
    'olá',
    'eae',
    'eai',
    'salve',
    'hello',
    'hi',
    'bom dia',
    'boa tarde',
    'boa noite',
  };

  /// `true` quando o texto é uma saudação simples (case-insensitive).
  bool isGreeting(String text) {
    final normalized = text.trim().toLowerCase();
    return _greetingWords.any(normalized.startsWith);
  }

  /// Saudação de abertura, informando que o atendimento OPPER PRO está ativo.
  String greeting() {
    return 'Olá! Este é o atendimento do OPPER PRO. '
        'Para eu ajudá-lo, informe seu nome ou o assunto '
        '(ex.: orçamento, evento).';
  }

  /// Saudação considerando a identificação determinística do contato.
  String greetingFor(WhatsAppClientResolution resolution) {
    final client = resolution.client;
    if (client == null) return greeting();
    return '${greeting()}\n\n${identified(client)}';
  }

  /// Resposta contextual completa para uma resolução não-saudação.
  String buildFor(WhatsAppClientResolution resolution) {
    switch (resolution.kind) {
      case WhatsAppClientResolutionKind.unknownContact:
        return unknownContact();
      case WhatsAppClientResolutionKind.identifiedNoQuote:
        return noQuote(resolution.client!);
      case WhatsAppClientResolutionKind.singleQuote:
        return eventStatus(resolution.quotes.first);
      case WhatsAppClientResolutionKind.ambiguous:
        return ambiguous(resolution.quotes);
    }
  }

  /// Contato reconhecido: confirma a identificação pelo cadastro.
  String identified(Client client) {
    return 'Identifiquei seu contato pelo nosso cadastro: '
        '${client.name}.';
  }

  /// Cliente identificado sem orçamentos em seu nome.
  String noQuote(Client client) {
    return 'Olá ${client.name}, identifiquei seu cadastro, mas não '
        'localizei nenhum orçamento em seu nome neste momento. '
        'Se desejar, nossa equipe pode preparar uma proposta para você.';
  }

  /// Status atual do orçamento no OPPER PRO.
  String quoteStatus(Quote quote) {
    return 'Seu orçamento ${quote.number} está ${quote.status.label}.';
  }

  /// Status básico do evento derivado do orçamento.
  String eventStatus(Quote quote) {
    final event = quote.eventSnapshot;
    final parts = <String>[];
    if (event.name != null && event.name!.trim().isNotEmpty) {
      parts.add('Evento: ${event.name!.trim()}');
    }
    if (event.date != null) {
      parts.add('data: ${_formatDate(event.date!)}');
    }
    if (event.venueName != null && event.venueName!.trim().isNotEmpty) {
      parts.add('local: ${event.venueName!.trim()}');
    }
    if (parts.isEmpty) return quoteStatus(quote);
    final withStatus = '${quoteStatus(quote)}\n${parts.join('\n')}';
    return withStatus;
  }

  /// Mais de uma correspondência: pedir esclarecimento, nunca adivinhar.
  String ambiguous(List<Quote> quotes) {
    final numbers = quotes.take(4).map((q) => q.number).join(', ');
    return 'Encontrei mais de um orçamento no seu cadastro '
        '(${quotes.length} no total). Qual você quer consultar? '
        'Informe o número do orçamento (ex.: $numbers).';
  }

  /// Telefone sem correspondência no cadastro: solicitar informação mínima.
  String unknownContact() {
    return 'Não identifiquei seu contato no nosso cadastro. '
        'Por favor, informe seu nome completo para eu localizar '
        'seu orçamento ou evento.';
  }

  /// Tipos de mensagem sem conteúdo suportado (áudio, imagem, localização).
  String unsupported() {
    return 'Recebi sua mensagem, mas no momento só consigo ler '
        'mensagens de texto. Pode reescrever por aqui?';
  }

  static String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }
}
