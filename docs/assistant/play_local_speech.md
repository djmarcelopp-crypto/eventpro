# PLAY — Fala local on-device (RC-MM-VOICE-001)

Reconhecimento de fala **local** no PLAY (macOS), com texto revisável no composer e envio **manual**.

## Escopo

- macOS apenas
- `SFSpeechRecognizer` locale `pt-BR`
- `requiresOnDeviceRecognition = true` (obrigatório)
- fail-closed se on-device indisponível
- zero áudio em disco
- zero fallback remoto / HTTP / Whisper / `speech_to_text`
- zero autoenvio / escrita ERP
- zero transcript integral em logs
- não reutiliza AI-027 (`canUseVoiceEngine`)

## Capability

- `canPlayLocalSpeechInput` — flag estática (`localPlayUi()` = true)
- Port indisponível fora do macOS → CTA ausente
- `probe()` não solicita TCC
- Permissões somente após **Falar com o PLAY**

## Fluxo

```
Falar → start(sessionId) → partial (UI)
→ Finalizar (finish, aguarda final ≤ 5s) | Cancelar
→ final sanitizado → edição tipada no composer
→ usuário revisa → envio manual
```

## Limites

| Limite | Valor |
|--------|-------|
| Escuta máx. | 60 s |
| Silêncio inicial | 8 s |
| Wait pós-finish | 5 s |
| Transcrição máx. | 2000 Unicode scalars |

## Canal

Único `MethodChannel('eventpro/play_local_speech')`. Sem EventChannel. Sem áudio no payload.
