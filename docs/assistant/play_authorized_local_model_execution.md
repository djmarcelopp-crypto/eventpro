# PLAY Authorized Local Model Execution (FEATURE-024)

Execução local autorizada do envelope 023 via `LocalMockProvider` apenas
(`local.mock` / `mock-text-v1`), sob gesto explícito.

## Posição

```
021 pack → 022 grant → 023 prepare → 024 execute (este) → LocalMockProvider
```

Fora do Planner e de `PlayModuleId`. Sem auto-run no pipeline.

## Fronteira atômica

1. Adapter constrói `AssistantModelRequest` completo (3 mensagens).
2. Callback síncrono `authorizeInvocation` retorna
   `PlayAuthorizedLocalInvocationAuthorization?` (token tipado com
   `consumedReceiptKey` hex16) ou `null` (recusa) — sem callback secundário.
3. One-shot é marcado **antes** da primeira mutação; candidato completo de
   mensagem (022+023) é pré-construído e aplicado por índice.
4. Consentimento 022 e preparação 023 são consumidos **somente** dentro do
   callback; observação 023 do candidato já reflete o contador pós-consumo.
5. `complete()` no máximo uma vez; falha pré-callback não consome.
6. Record público carrega `consumedReceiptKey` (hex16), nunca `paic|…`.

## Timeouts

- `healthTimeout = 3s`
- `executionTimeout = 10s`

## UI oficial

- CTA: **Executar simulação local**
- Durante: **Executando simulação local…**
- Aviso: **Teste local determinístico — nenhuma IA remota será contatada.**
- Sucesso: **Simulação local concluída**
- Falha: **Não foi possível concluir a simulação local.**
- Badge: **MOCK — não é IA real**

## Output

- `contentIsUntrustedModelOutput = true`
- Renderização somente como texto simples
- Badge permanente: `MOCK — não é IA real`
- Não altera `replyText` e não alimenta módulos

## Adapter

- Produção: construtor default fechado (`LocalMockProvider` fixo).
- Concorrência/timeout/respostas inválidas: fakes de
  `PlayAuthorizedLocalExecutionPort` somente em `test/`.
- Allowlist de identidade: `PlayAuthorizedLocalExecutionPolicy.configuredIdentityErrorLabel`
  (função pura); divergência → `requestBuildFailed` sem consumo.

## PortOutcome

Factory validada (completed exige record+output; failure/timeout exigem
record sem output; denied/budget/buildFailed sem payload;
`lateCompletionDiscarded` só em `timedOut`).

## Testes

Ver `assistant_play_authorized_local_model_execution_test.dart` e
`play_authorized_local_model_execution_widget_test.dart` (contagem honesta
no cabeçalho do arquivo de teste unitário).

## FEATURE-025 integration

After each associated 024 terminal, FEATURE-025 may attach `modelOutputIntegrity` in the same atomic message patch. Public `computeId` / `computeCanonicalMaterial` on output/record support opaque recomputation. Cap off leaves 024 presentation unchanged. Pipeline remains untouched.
