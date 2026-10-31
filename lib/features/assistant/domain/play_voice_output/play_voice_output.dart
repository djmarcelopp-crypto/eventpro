/// Voz de resposta do DJ PRO AI — text-to-speech.
///
/// O contrato é pequeno de propósito: a apresentação manda falar o texto que
/// já foi produzido (e humanizado) pelo Agent Core; ela nunca decide conteúdo,
/// nunca resume e nunca inventa. Se a síntese não estiver disponível, o DJ PRO
/// AI continua respondendo por escrito — falar é um extra, não um requisito.
library;

/// Saída de voz do DJ PRO AI.
abstract class PlayVoiceOutput {
  /// `false` quando a plataforma não tem sintetizador (web, testes, desktop
  /// sem engine). O composer e o cabeçalho escondem o controle nesse caso.
  bool get isSupported;

  /// Fala [text]. Chamar de novo interrompe a fala anterior (barge-in).
  Future<void> speak(String text);

  /// Interrompe imediatamente a fala corrente.
  Future<void> stop();

  /// Libera o sintetizador. Chamado apenas pelo dono da instância.
  Future<void> dispose();
}

/// Plataforma sem síntese de voz: tudo é no-op e o controle fica oculto.
class UnsupportedPlayVoiceOutput implements PlayVoiceOutput {
  const UnsupportedPlayVoiceOutput();

  @override
  bool get isSupported => false;

  @override
  Future<void> speak(String text) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

/// Prepara uma resposta do chat para ser falada.
///
/// Mantém o texto e a ordem das ideias; remove só o que existe para os olhos:
/// marcadores Markdown (`**`, `##`, crases), glifos de lista (`•`, `-`),
/// links e emoji. Quebras de linha respeitadas como pausas entre frases.
///
/// [maxCharacters] existe apenas para um relatório gigante não virar audiolivro.
/// O valor padrão cobre com folga uma resposta normal do DJ PRO AI (inclusive
/// listas e resumos), para a fala terminar junto com o texto em vez de parar na
/// metade. O corte, quando acontece, é sempre no fim de uma frase — nunca no
/// meio de uma palavra.
///
/// Não resume, não reordena e não acrescenta nada: se sobrar vazio (a resposta
/// era só formatação), devolve `''` e quem chama simplesmente não fala.
String playVoiceTextForSpeech(String reply, {int maxCharacters = 2000}) {
  var text = reply.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

  // Blocos de código não são falados.
  text = text.replaceAll(RegExp(r'```[^\n]*\n?[\s\S]*?```'), ' ');

  // Links: fica o rótulo, o endereço não é pronunciável.
  text = text.replaceAllMapped(
    RegExp(r'\[([^\]]+)\]\([^)]*\)'),
    (m) => m.group(1) ?? '',
  );
  text = text.replaceAll(RegExp(r'https?://\S+'), ' ');

  // Cabeçalhos, ênfase e código inline.
  text = text.replaceAll(RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true), '');
  text = text.replaceAll(RegExp(r'(\*\*|__|\*|`|~~)'), '');

  // Marcadores de lista e numeração no começo da linha.
  text = text.replaceAll(
    RegExp(r'^\s*(?:[•·▪◦]|[-*+]|\d+[.)])\s+', multiLine: true),
    '',
  );

  // Emoji e pictogramas.
  text = text.replaceAll(
    RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{2190}-\u{21FF}]',
      unicode: true,
    ),
    '',
  );

  // Quebras de linha viram pausas de verdade.
  text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
  text = _withNaturalPauses(text);
  // A remoção de emoji/lista pode deixar dois espaços no lugar do glifo.
  text = text.replaceAll(RegExp(r' {2,}'), ' ').trim();

  if (text.length <= maxCharacters) return text;

  final window = text.substring(0, maxCharacters);
  final lastStop = window.lastIndexOf(RegExp(r'[.!?…]'));
  // Só aceita o corte na frase se ele não deixar um resto inútil ("Oi.").
  if (lastStop >= maxCharacters ~/ 3) {
    return window.substring(0, lastStop + 1).trim();
  }
  final lastSpace = window.lastIndexOf(' ');
  return (lastSpace > 0 ? window.substring(0, lastSpace) : window).trim();
}

/// Junta as linhas mantendo o silêncio que existia entre elas.
///
/// O sintetizador só pausa onde há pontuação. Trocar toda quebra de linha por
/// um espaço (como se fazia) colava um item de lista no seguinte e a leitura
/// saía corrida, como um parágrafo único. Aqui cada quebra vira um fim de frase
/// — a não ser que a linha anterior já termine em pontuação, para não gerar
/// "dois pontos ponto".
String _withNaturalPauses(String text) {
  final lines = <String>[
    for (final line in text.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  if (lines.length <= 1) return lines.isEmpty ? '' : lines.first;

  final buffer = StringBuffer(lines.first);
  var endsWithPause = RegExp(r'[.!?…:;]$').hasMatch(lines.first);
  for (var i = 1; i < lines.length; i++) {
    buffer.write(endsWithPause ? ' ' : '. ');
    buffer.write(lines[i]);
    endsWithPause = RegExp(r'[.!?…:;]$').hasMatch(lines[i]);
  }
  return buffer.toString();
}
