# DJ PRO AI — voz congelada (2026-10-31)

Registro da decisão de **desligar a reprodução de voz** do DJ PRO AI e da
auditoria que a justificou. O assistente permanece 100% funcional em texto.

---

## 1. Decisão

O DJ PRO AI responde **somente em texto**. Nenhum áudio é sintetizado nem
reproduzido, e o controle de alto-falante do cabeçalho não aparece.

Motivo: a voz disponível no iOS não atinge o padrão premium do OPPER PRO. Uma
função medíocre é pior que a ausência da função.

A frente de voz volta quando houver uma voz neural masculina, brasileira e
realmente natural — avaliada como um projeto separado.

## 2. O que o iPhone realmente oferece (medido no aparelho)

`AVSpeechSynthesisVoice.speechVoices()` no iPhone 15 Pro Max, filtrado por
`pt-BR`, devolve exatamente estas vozes utilizáveis por aplicativos:

| voz       | identificador                           | gênero    | qualidade |
|-----------|-----------------------------------------|-----------|-----------|
| Luciana   | `com.apple.voice.compact.pt-BR.Luciana` | feminina  | compact   |
| Eddy      | `com.apple.eloquence.pt-BR.Eddy`        | masculina | eloquence |
| Grandpa   | `com.apple.eloquence.pt-BR.Grandpa`     | masculina | eloquence |
| Reed      | `com.apple.eloquence.pt-BR.Reed`        | masculina | eloquence |
| Rocko     | `com.apple.eloquence.pt-BR.Rocko`       | masculina | eloquence |
| Flo, Grandma, Sandy, Shelley              | eloquence               | femininas | eloquence |

Conclusões da auditoria:

- **não existe** voz masculina brasileira `compact`, `enhanced` ou `premium`
  disponível a apps. A única de qualidade normal em pt-BR é a Luciana,
  feminina;
- as masculinas são todas do **Eloquence**, o sintetizador de formantes da
  Apple — sem respiração, sem micro-hesitações, timbre reconhecidamente
  robótico;
- a voz masculina da Siri é privada do sistema e não é exposta a terceiros;
- baixar vozes em Ajustes → Acessibilidade amplia o catálogo **de sistema**
  (ditado, VoiceOver), não o dos aplicativos.

### Comparação das quatro masculinas

Mesma frase sintetizada nas quatro vozes, com extração de frequência
fundamental, variação de pitch e centroide espectral:

| voz     | F0 mediana | variação de pitch | centroide | leitura             |
|---------|-----------:|------------------:|----------:|---------------------|
| Rocko   |    85 Hz   | alta              |   813 Hz  | grave demais, rouco |
| Grandpa |    98 Hz   | alta              |  1057 Hz  | idoso, instável     |
| **Reed**| **113 Hz** | **baixa**         |  1151 Hz  | adulto, estável     |
| Eddy    |   128 Hz   | média             |  1158 Hz  | mais jovem, leve    |

`Reed` seria a menos ruim — adulta, médio-grave, a mais estável de pitch. Mesmo
assim continua sendo Eloquence. Ajustar velocidade e pitch em um sintetizador
de formantes não cria naturalidade: só disfarça, e o disfarce é audível.

## 3. O que mudou no código

| arquivo | mudança |
|---------|---------|
| `lib/app/providers/play_voice_output_provider.dart` | devolve `UnsupportedPlayVoiceOutput`; documenta a decisão |
| `lib/features/assistant/services/flutter_tts_play_voice_output.dart` | removido |
| `pubspec.yaml` | `flutter_tts` removido |
| `lib/features/assistant/domain/play_voice_output/play_voice_output.dart` | mantido (contrato + limpeza de Markdown), com pausas por linha |
| `test/features/assistant/presentation/play/play_voice_frozen_test.dart` | novo: trava o silêncio |

`isSupported == false` é o interruptor único: esconde o botão do cabeçalho
(`showVoiceToggle`) e faz `PlayConversationController._speakReply` retornar
imediatamente.

Nada mais foi tocado: inteligência, ferramentas, contexto, Home, telas
secundárias e o visual aprovado do DJ PRO AI seguem iguais.

## 4. O que continua funcionando

Entendimento de intenção, contexto da conversa, pesquisa quando necessário,
consulta aos dados reais do OPPER PRO, ferramentas reais, respostas naturais em
português brasileiro, comportamento de agente e geração/consulta de informações.

Silenciar removeu uma capacidade, não um comportamento.

## 5. Como reativar (quando houver voz à altura)

O contrato `PlayVoiceOutput` e o ponto de chamada `_speakReply` continuam no
lugar. Basta a composição em `play_voice_output_provider.dart` devolver uma
implementação real; nenhuma tela, ferramenta ou parte do agente precisa mudar.

Critérios mínimos para reabrir a frente: voz masculina pt-BR, adulta,
médio-grave, com pausas e entonação naturais, sem timbre de locutor ou GPS —
validada de ouvido no aparelho antes de entrar no produto.

## 6. Verificação

- `flutter analyze`: sem avisos nos arquivos desta mudança.
- `flutter test test/features/assistant`: **3022 passed**, 0 failed.
- `flutter test` (suíte completa): 7026 passed, 124 failed — **nenhuma falha
  nesta frente**. As falhas são de snapshots pixel-a-pixel e de ciclo de vida
  em telas alheias (Agenda/Visão Geral/Clientes/Orçamentos) e **já falhavam no
  `HEAD`** — confirmado rodando o mesmo arquivo em um checkout limpo de
  `82bcb2a`.
- Build release assinado instalado no iPhone (bundle
  `br.com.oppperpro.eventpro`, versão 0.3.9), sem `flutter_tts` nem engines de
  áudio no binário.
