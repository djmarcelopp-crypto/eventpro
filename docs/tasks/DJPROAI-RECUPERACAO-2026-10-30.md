# DJ PRO AI — recuperação da inteligência (2026-10-30)

Registro da investigação que explicou o "retrocesso a chatbox" e das mudanças
que devolveram ao assistente o comportamento de agente.

---

## 1. O diagnóstico

**A inteligência nunca saiu do código.** O que saiu foi do *binário*.

O cérebro é o Agent Core com tool calling nativo:

| Peça | Onde vive | Commit |
|------|-----------|--------|
| Loop de raciocínio (decide → chama ferramenta → interpreta → responde) | `lib/features/assistant/domain/agent_core/agent_core_engine.dart` | `472af7b` |
| Reasoner DeepSeek com `tools` / `toolCalls` | `services/agent_core/deepseek_agent_reasoner.dart` | `472af7b` |
| Catálogo único de ferramentas (agenda, orçamento, cliente, contrato, estoque, lote, veículo, catálogo, imagem) | `domain/tool_registry/play_tool_registry.dart` | `472af7b`, `5d4d275` |
| Executores reais (Drift/repositories) | `services/agent_core/*_agent_tool.dart` + `app/providers/agent_core_provider.dart` | `472af7b`, `5d4d275` |
| Memória operacional e registros recentes (contexto) | `AgentSession` + `recentObservations` | `472af7b` |

A ligação produção depende de **dois `dart-define`**:

```dart
// lib/app/providers/agent_core_provider.dart
const String _deepSeekEndpointUrl = String.fromEnvironment('DJPROAI_ENDPOINT');

final agentCoreReasonerProvider = Provider<AgentReasoner>((ref) {
  final endpoint = _deepSeekEndpointUrl.trim();
  if (endpoint.isEmpty) {
    return DeterministicAgentReasoner();   // ← sem IA, sem ferramentas
  }
  return DeepSeekAgentReasoner(...);
});
```

Sem `--dart-define-from-file=env.beta.json` o endpoint é `''`, o app cai no
`DeterministicAgentReasoner` (regras fixas) e o registro de provedores sobe só
com o `LocalMockProvider`. O resultado é exatamente o sintoma relatado: um chat
que reconhece algumas frases e não consulta nada.

Prova objetiva do build instalado antes da correção:

```
$ strings Runner.app/Frameworks/App.framework/App | grep -c wgexpqutirvviwotzqum.supabase.co
0        # o endpoint não estava compilado
```

E a prova de que o caminho real funciona, com os defines:

```
$ flutter test test/homologation/dj_pro_ai_agent_core_real_model_test.dart \
    --dart-define-from-file=env.beta.json
All tests passed!   # 6/6 — modelo real escolhendo ferramenta e lendo Drift
```

### Causa secundária (a que deixou isso passar em silêncio)

`scripts/install_iphone.sh` compilava com `flutter build ... || true`. Se um
`env.*.json` faltasse, o build falhava, o `|| true` engolia o erro e o
`xcodebuild` seguinte gerava um app sem IA — instalado como se estivesse bom.

---

## 2. O que mudou

### 2.1 Inteligência (recuperada, não reescrita)

- Nenhum arquivo do loop foi reescrito: o Agent Core é o mesmo.
- O que passou a existir é a **garantia de build**: o script de instalação
  falha se os defines não estiverem presentes e verifica o host do endpoint
  dentro do binário compilado.

### 2.2 Linguagem humanizada

- `agent_core_engine.dart` — o system prompt ganhou a seção **COMO FALAR**:
  português do Brasil próximo, frases curtas, começar pelo dado principal, sem
  tabelas, sem títulos markdown, sem "Segue abaixo"/"Conforme solicitado"/
  "Dados insuficientes". Pergunta por dado faltante em uma linha ("Claro. Qual
  nome você quer colocar nesse compromisso?").
- `agent_reply_humanizer.dart` — normaliza a FORMA da resposta do modelo antes
  da bolha: tabela markdown vira linhas com `•`, `**negrito**` perde os
  asteriscos, títulos `###` e réguas `---` saem. Nenhum dado é reescrito.
- Erro de raciocínio deixou de vazar código técnico: o usuário lê "Não consegui
  falar com o cérebro agora. Nada foi alterado — tenta de novo em instantes." e
  o código (`reasonerError:...`) vai para os diagnósticos.

### 2.3 Ferramenta de clima (informação externa real)

O catálogo não tinha nenhuma fonte externa. Foi adicionada **uma**:

| Peça | Arquivo |
|------|---------|
| Previsão por dia + recorte da noite (Open-Meteo, sem chave) | `features/agenda/services/weather/open_meteo_daily_forecast.dart` |
| Ferramenta `consult_weather` | `features/assistant/services/agent_core/weather_agent_tool.dart` |
| Entrada no catálogo | `play_tool_registry.dart` (`agenda.weather`) |
| Registro no executor | `app/providers/agent_core_provider.dart` |

O local vem do **mesmo resolvedor da Agenda** (cidade da empresa, cidade
escolhida ou aparelho). Sem local ou sem resposta da fonte, a ferramenta falha e
o modelo admite que não conseguiu ver — nunca inventa temperatura ou chuva.
"Não achei previsão" continua sendo uma resposta honesta; o que nunca acontece é
um número fabricado.

### 2.4 Contexto

Continua vindo de `AgentSession` (`recentObservations` + memória de intenção),
que já resolvia "e quem é o cliente?". O prompt agora instrui explicitamente a
herdar dia/período num seguimento curto ("e à noite?") em vez de perguntar de
novo.

### 2.5 Visual

- Fundo preto contínuo (`#000000`) na tela do DJ PRO AI.
- Cabeçalho sem faixa: `AppBar` transparente, sem elevação.
- Lockup OPPER PRO **fora** do topo (a marca não é elemento solto na tela).
- Voltar à esquerda; identidade "DJ PRO AI" com o estado **Online** ao lado.
- Robô como elemento principal da abertura, saudação, compositor baixo com
  microfone e envio — preservados.

### 2.6 Voz

**Entrada (STT):** `speech_to_text` + fala local on-device no macOS. Não foi
tocada. Os limites de 60 s de escuta e 5 s de espera pós-finalização pertencem
à transcrição e continuam como estavam — nenhum timeout foi aumentado.

**Saída (TTS):** não existia. O `AssistantVoicePort.synthesize` era um contrato
com `LocalMockVoiceEngine` que devolvia `mock-tts://...` e comentava "Contracts
only — no real TTS / bytes": nenhum áudio era produzido. Por isso não havia
"corte" de fala a investigar nesse caminho — não havia fala.

Implementado agora, como evolução separada do contrato antigo (que segue
intacto para a AI-027):

| Arquivo | Papel |
|---|---|
| `domain/play_voice_output/play_voice_output.dart` | contrato `PlayVoiceOutput` + `playVoiceTextForSpeech` (limpa Markdown, emoji, listas; corta no fim da frase, não no meio) |
| `services/flutter_tts_play_voice_output.dart` | `flutter_tts` em pt-BR, `awaitSpeakCompletion`, categoria `playback` + `duckOthers` no iOS |
| `app/providers/play_voice_output_provider.dart` | instância única; plataforma sem sintetizador → no-op |
| `play_conversation_controller.dart` | fala a resposta depois de ela existir na conversa; `stop()` em turno novo, ao abrir o microfone, ao silenciar e no dispose |
| `play_page.dart` | alto-falante discreto no cabeçalho (ouro quando ativo, oculto sem sintetizador) |

**A causa do corte, no desenho novo:** a engine é quem avisa o fim da fala
(`awaitSpeakCompletion`). Não existe `Timer` nem timeout externo cortando a
frase; `stop()` só acontece por ação do usuário (novo turno, microfone, mute,
saída da tela). Uma resposta longa fala até o fim.

---

## 3. Verificação

```bash
flutter analyze       # 214 issues — todas infos/avisos antigos, nenhum erro
flutter test test/features/assistant test/app test/core \
             test/evidence/zz_dj_pro_shots_test.dart   # 3227 testes, 0 falhas
```

`flutter analyze` não aponta nada em `agent_core_engine.dart`,
`agent_reply_humanizer.dart`, `weather_agent_tool.dart`,
`open_meteo_daily_forecast.dart`, `play_page.dart`, `play_widgets.dart` nem
`agent_core_provider.dart`, `play_voice_output.dart`,
`flutter_tts_play_voice_output.dart` nem `play_voice_output_provider.dart`. Os
avisos/infos restantes são dívida antiga do repositório (imports não usados,
`prefer_initializing_formals`). Nenhum erro de análise.

Suíte completa (`flutter test`): 7000+ testes passando. As 51 falhas que sobram
em `test/features/**` e `test/evidence/**` são **goldens desatualizados** de
Home, Visão Geral, Clientes e Agenda — artefato do refino de Home em andamento
nesta worktree, não do DJ PRO AI. Nenhum teste de `assistant`, `app` ou `core`
falha.

Build de release validado (o que a regressão original escondia):

```bash
flutter build ios --release \
  --dart-define-from-file=env.beta.json \
  --dart-define-from-file=env.alibaba.json \
  --dart-define-from-file=env.image.json --no-codesign
# ✓ Built build/ios/iphoneos/Runner.app (54.9MB)
# strings .../App.framework/App | grep wgexpqutirvviwotzqum.supabase.co → OK
```

Homologação com modelo real:

```bash
flutter test test/homologation/dj_pro_ai_agent_core_real_model_test.dart \
  --dart-define-from-file=env.beta.json
```

## 4. Como instalar sem repetir o erro

```bash
./scripts/install_iphone.sh
```

O script agora:

1. exige `env.beta.json`, `env.alibaba.json` e `env.image.json`;
2. **não** engole a falha do `flutter build`;
3. resolve o `DerivedData` pelo workspace (`-showBuildSettings`) em vez de fixar
   um hash — cada worktree tem o seu, e o hash fixo fazia o build passar e a
   instalação falhar;
4. verifica se o host do `DJPROAI_ENDPOINT` está dentro do binário antes de
   instalar (lendo o dump de `strings` em arquivo: `strings | grep -q` sob
   `pipefail` dá falso negativo por SIGPIPE — um build com IA embutida chegou a
   ser reprovado assim).

Build manual (fora do script) precisa dos mesmos defines:

```bash
flutter build ios --release \
  --dart-define-from-file=env.beta.json \
  --dart-define-from-file=env.alibaba.json \
  --dart-define-from-file=env.image.json
```

## 5. Ajuste final — referência visual oficial (30/10, noite)

A prancha `DJ_PRO_AI__Assistente_Dourado_Futurista` passou a ser a autoridade
visual. O que mudou na abertura:

| Elemento | Antes | Agora (referência) |
|----------|-------|--------------------|
| Cabeçalho | "DJ PRO AI" com "Online" empilhado | "DJ PRO AI" à esquerda, ponto verde + "Online" à direita, na mesma linha |
| Alto-falante | sempre visível | só em conversa ativa — a abertura fica idêntica à prancha |
| Robô | 64,2% da largura | 75% da largura, flutuando no mesmo preto |
| Saudação | 22,8 px | 25,8 px (nome em dourado) |
| Ritmo vertical | texto alto, vazio embaixo | robô → texto próximo, vazio grande entre o texto e o compositor |
| Órbita | só arcos de VU | arco de VU + círculo fino completo (profundidade, ainda discreto) |
| Compositor | 14 px da barra | 40 px — a pílula respira acima do home indicator como na prancha |

Fundo: segue `#000000` contínuo, sem faixa de cabeçalho, sem card atrás do robô
e sem lockup OPPER PRO no topo.

## 6. Conversa fora do script

A camada determinística continua dona de tudo que ela sabe responder (agenda,
orçamentos, clientes, estoque, contratos, faturamento). Quando ela **não** tem
conteúdo — só o texto de catálogo ("Não entendi...") ou a apresentação
"Sou o DJ PRO AI..." — a resposta que o cérebro já produziu naquele turno é a
que aparece. Antes, o modelo respondia e a camada local descartava a resposta.

Regra em `PlayLocalPipeline._preferBrainConversation`:

* local com conteúdo → fica a local (nada muda no que já funcionava);
* local sem conteúdo + cérebro com resposta real → resposta do cérebro;
* cérebro em erro ou também sem conteúdo → resposta local.
