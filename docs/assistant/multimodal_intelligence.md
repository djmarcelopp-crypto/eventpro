# Multimodal Intelligence (FEATURE-002)

Fundação multimodal do PLAY para representar e analisar referências de
imagem, foto, áudio e transcrição — **somente com texto/metadados**.

> Esta feature **NÃO** usa câmera, microfone, upload, HTTP, SDK ou IA externa.
> **NÃO** interpreta imagem/áudio reais · **NÃO** faz OCR/STT.
> **NÃO** altera Context / Memory / Workflow / Timeline.
> **NÃO** cria Draft / orçamento / contrato / Safe Action.
> Sem persistência · sem migrations · `schemaVersion` **12**.
> Compatível com AI-014…FEATURE-001.
> Tools ≠ INT-016 `assistant.media|*` (sempre notSupported).

## Objetivo

Preparar arquitetura, modelos, contratos e provider local determinístico
para integrações multimodais futuras.

## Escopo

- Modelagem de inputs/referências
- Provider local baseado em `providedText` / notes / tags
- Observations · Findings · Requirements · Risks
- Snapshot · Summary
- Tools read-only

## Limitações

- Sem visão / áudio / OCR / speech-to-text reais
- Sem bytes obrigatórios
- Sem escrita em outros domínios
- Fluxo termina no **usuário** (confirmação futura)

## Domínio

`lib/features/assistant/domain/multimodal/`

## Provider Contract

`MultimodalProvider`:

- `analyzeImageReference`
- `analyzeAudioReference`
- `analyzeTranscript`
- `analyzeTextAttachment`

### LocalDeterministicMultimodalProvider

- Não abre arquivos
- Não finge ver/ouvir mídia
- Sem texto → `NEEDS_CONFIRMATION` / `UNSUPPORTED` + limitations

## Confidence

score 0–1 (clamp) · VERY_LOW…VERY_HIGH · inferências capped (&lt; máximo)

## Evidence

Textual e explicável; sem cadeia interna de raciocínio.

## Observations / Findings / Requirements / Risks

Tipos conforme MM-05…MM-08. Requisitos nascem **UNCONFIRMED**.
Riscos **nunca** disparam ação.

## Snapshot / Summary

Consolida inputs, analyses, observations, findings, requirements, risks,
criticalItems, pendingConfirmations, limitations.

## Tools (MM-18)

| Tool | Nota |
|------|------|
| `assistant.multimodalAnalysis` | ≠ `assistant.media` |
| `assistant.multimodalSummary` | resumo |
| `assistant.multimodalObservations` | observações |
| `assistant.multimodalRequirements` | requisitos |
| `assistant.multimodalRisks` | riscos |

Catálogo: **225** tools.

## Capability

`canMultimodalIntelligence` default **false**
Factory: `localMultimodalIntelligence()`

## Observabilidade

Counters apenas (sem conteúdo completo / bytes).

## Fluxo futuro de confirmação

```
Foto/Áudio/Transcrição → Multimodal Input → Provider → Observations
  → Findings → Requirements+Risks → Analysis → Summary → Usuário
  → (futuro) Context / Memory / Workflow
```

Nesta feature o fluxo **termina no usuário**.

## Segurança e privacidade

- Sem bytes persistidos / rede / biometria / face / voz-identidade
- Inferências nunca apresentadas como fato absoluto
- Sem decisão automática baseada em mídia

## Ausência de visão e áudio reais

O provider local declara explicitamente essa limitação em toda análise
sem texto utilizável.
