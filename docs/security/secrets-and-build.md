# Segredos e Build — orientação operacional

Documento de **orientação**, não de configuração. Descreve o risco conhecido do
mecanismo atual de injeção de configuração no build e as regras operacionais
para conviver com ele com segurança.

> **Este documento não contém nenhum valor de segredo.** Nenhuma chave, token ou
> senha deve ser registrado aqui — nem parcialmente, nem "mascarado".

---

## 1. Contexto

O EventPRO distribui configuração de runtime para o app via
`--dart-define-from-file`, alimentado por `env.beta.json` (arquivo local,
**não versionado**). O mecanismo é usado por:

- `scripts/build_beta_macos.sh`
- `scripts/run_beta_macos.sh`

Quando `env.beta.json` existe, o script acrescenta ao comando do Flutter:

```
--dart-define-from-file=env.beta.json
```

Isso é conveniente para desenvolvimento, mas tem uma consequência importante —
descrita na seção seguinte.

---

## 2. O risco: exposição via linha de comando

`--dart-define-from-file` **materializa cada entrada do arquivo como um argumento
de linha de comando**, no formato `--dart-define=CHAVE=valor`.

Como resultado, durante todo o tempo de vida do processo de build/run, os valores
ficam visíveis na tabela de processos do sistema operacional para **qualquer
processo local do mesmo usuário**:

- `ps aux`
- `pgrep -l` / `pgrep -fl`
- monitores de processo, plugins de IDE e ferramentas similares

Não é um defeito do Flutter nem do EventPRO: é o comportamento inerente ao
`argv`. A mitigação é **operacional**.

### 2.1 Evidência real

Houve um incidente concreto em **10/09/2026**: a `BRIDGE_API_KEY` foi exposta
porque a saída de `pgrep -fl` sobre um `flutter run` foi capturada enquanto o
app rodava. A chave foi **rotacionada** e o processo de rotação passou a ser
obrigatório após qualquer suspeita de exposição.

---

## 3. Regras operacionais

### 3.1 Durante build/run

1. **Nunca** executar `ps aux`, `pgrep -l`, `pgrep -fl` (ou equivalentes) com um
   build/run ativo que use `--dart-define-from-file`.
2. **Nunca** capturar tela, gravar vídeo ou tirar screenshot do terminal
   durante o build/run.
3. Encerrar o processo ao terminar a sessão de trabalho — não deixar
   `flutter run` esquecido em segundo plano.

### 3.2 Compartilhamento

4. **Nunca** colar saída de `ps`, `pgrep`, logs de build ou tracebacks que
   possam conter `argv` em: chats, issues, PRs, relatórios, capturas de tela ou
   qualquer artefato durável.
5. Ao reportar erro de build, compartilhar **a mensagem de erro**, não o comando
   completo com os `-D`.

### 3.3 Ambientes

6. `env.beta.json` é **exclusivo de desenvolvimento local**. Não deve ser usado
   em CI/CD.
7. Segredos de **produção são server-side** e vivem apenas em
   `supabase secrets set` — nunca no app.
8. O app **nunca** deve receber `WHATSAPP_ACCESS_TOKEN`, `service_role` ou
   qualquer credencial de backend.

### 3.4 Resposta a exposição

9. Em caso de suspeita, a ordem é: **rotacionar primeiro, investigar depois.**
   Credencial exposta é considerada comprometida — mesmo que não haja evidência
   de uso indevido.
10. Registrar o incidente (data, componente, credencial afetada e ação tomada)
    de forma que **não** exponha o valor.

---

## 4. Invariantes do repositório

Estas condições devem permanecer verdadeiras. Se alguma quebrar, é incidente:

| Invariante | Verificação |
|---|---|
| `env.beta.json` não versionado | `git check-ignore -v env.beta.json` |
| `.whatsapp-verify-token` não versionado | `git check-ignore -v .whatsapp-verify-token` |
| Nenhum segredo real em arquivo versionado | varredura por padrões de chave antes de `git add` |
| Nenhuma credencial de backend no app | revisão de `lib/` por tokens de serviço |

---

## 5. Pendência conhecida (fora do escopo atual)

O mecanismo `--dart-define-from-file` está **preservado por decisão de produto**.
Uma substituição por solução de cofre (secret manager, injeção em CI, cofre
local) é uma iniciativa própria, que exige plano técnico e autorização
específicos. Este documento **não** propõe alterar o mecanismo.

---

## 6. Escopo deste documento

- **É:** orientação operacional para desenvolvimento e build local.
- **Não é:** justificativa para alterar `scripts/`, `env.beta.json`, secrets do
  Supabase ou qualquer configuração de infraestrutura.
