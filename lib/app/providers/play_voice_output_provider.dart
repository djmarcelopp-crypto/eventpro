import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_voice_output/play_voice_output.dart';

/// Voz do DJ PRO AI — **desligada por decisão de produto**.
///
/// ## Decisão (31/10/2026)
///
/// O DJ PRO AI opera **100% em texto**. Nenhum áudio é sintetizado nem
/// reproduzido, e o controle 🔊 do cabeçalho não aparece — apresentar um botão
/// que não faz nada seria pior que não ter botão.
///
/// ## Por que
///
/// O catálogo nativo do iOS foi medido no aparelho, não presumido. Para pt-BR,
/// `AVSpeechSynthesisVoice.speechVoices()` expõe a aplicativos exatamente:
///
/// | voz     | identificador                          | gênero    |
/// |---------|----------------------------------------|-----------|
/// | Luciana | `com.apple.voice.compact.pt-BR.Luciana`| feminina  |
/// | Eddy    | `com.apple.eloquence.pt-BR.Eddy`       | masculina |
/// | Grandpa | `com.apple.eloquence.pt-BR.Grandpa`    | masculina |
/// | Reed    | `com.apple.eloquence.pt-BR.Reed`       | masculina |
/// | Rocko   | `com.apple.eloquence.pt-BR.Rocko`      | masculina |
///
/// Não existe voz masculina brasileira de qualidade normal ("compact",
/// "enhanced" ou "premium") disponível a apps: a única de qualidade normal em
/// pt-BR é a Luciana, feminina. As masculinas pertencem todas ao **Eloquence**,
/// o sintetizador de formantes da Apple — voz reconhecidamente robótica, sem
/// respiração, sem micro-hesitações. A voz masculina da Siri é privada do
/// sistema e não é exposta a terceiros.
///
/// A melhor das masculinas seria `Reed` (fundamental mediana ≈113 Hz, adulta e
/// estável), mas ajuste de velocidade e pitch em um sintetizador de formantes
/// não produz naturalidade — só disfarça. Como o padrão do OPPER PRO é premium,
/// a escolha correta é não falar até existir uma voz neural à altura.
///
/// ## O que continua funcionando
///
/// Nada mais muda: entendimento de intenção, contexto de conversa, pesquisa,
/// consulta aos dados reais, ferramentas, geração de informações e as respostas
/// em português brasileiro seguem exatamente como estavam. Silenciar é uma
/// capacidade a menos, não um comportamento a menos.
///
/// ## Como voltar (quando houver voz neural de verdade)
///
/// O contrato [PlayVoiceOutput] e o ponto de chamada
/// (`PlayConversationController._speakReply`) continuam no lugar. Basta esta
/// composição devolver uma implementação real — nenhuma outra parte do agente,
/// das telas ou do layout precisa ser tocada.
final playVoiceOutputProvider = Provider<PlayVoiceOutput>((ref) {
  // `isSupported == false` é o que esconde o controle do cabeçalho e faz
  // `_speakReply` retornar imediatamente. Silêncio garantido em uma linha.
  return const UnsupportedPlayVoiceOutput();
});
