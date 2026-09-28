# Backup / Exportação do banco local (eventpro.sqlite)

> Documento D0 — procedimento manual seguro para backup e restauração do banco
> local do OPPERAI. Um sistema de backup automático **não** faz parte desta
> fase e está classificado como **POST-BETA**.

## 1. Localização do arquivo

O OPPERAI é local-first: todos os dados ficam em um único arquivo SQLite. O
caminho é resolvido em `lib/core/database/database_path.dart`:

```
<ApplicationSupport>/eventpro/db/eventpro.sqlite
```

Onde `<ApplicationSupport>` é entregue pelo **SO/`path_provider`**. No macOS o
resultado **depende do App Sandbox**:

| Execução | `<ApplicationSupport>` resolvido |
|---|---|
| macOS **sandboxed** (Beta instalado — `.app` com `com.apple.security.app-sandbox` = true) | **dentro do Container**: `~/Library/Containers/com.example.eventpro/Data/Library/Application Support/com.example.eventpro/` |
| macOS **sem** sandbox (build/execução sem o entitlement) | global: `~/Library/Application Support/com.example.eventpro/` |

### Caminho REAL do Beta no Mac (sandboxed) — o CORRETO para backup

```
~/Library/Containers/com.example.eventpro/Data/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite
```

Deixe explícito: **este é o arquivo que o OPPERAI Beta realmente lê/escreve.**
Toda cópia/restauração/auditoria no Mac deve usar este caminho.

### ⚠️ Banco residual FORA do Container (não usado pelo app)

Existe um `eventpro.sqlite` **antigo** em
`~/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite`
(fora do sandbox), **resquício de quando alguma execução rodou sem sandbox**.
Ele **NÃO** é o banco ativo — nele podem permanecer apenas dados demo/
históricos. **Não confunda os dois**: usar o errado para backup/restauração não
protege (nem lê) os dados reais. Para conferência, veja `PRAGMA user_version`
(no banco ativo é o schema corrente; no residual fica congelado numa versão
anterior) e a presença dos dados reais.

| Plataforma | Caminho típico |
|---|---|
| macOS **sandboxed** (PRIMÁRIA/Beta) | `~/Library/Containers/com.example.eventpro/Data/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite` |
| macOS fora do sandbox | `~/Library/Application Support/com.example.eventpro/eventpro/db/eventpro.sqlite` |
| Windows | `%APPDATA%\Roaming\com.example.eventpro\eventpro\db\eventpro.sqlite` |
| Linux | `~/.local/share/com.example.eventpro/eventpro/db/eventpro.sqlite` |

> O diretório `eventpro/db` é criado automaticamente na primeira execução.

## 2. Quando realizar backup

- **Antes de qualquer atualização de versão** do aplicativo.
- **Antes de testes de homologação em produção real** (dados de clientes reais).
- **Periodicamente** durante o uso real (semana/mês, a critério do operador).
- Sempre que o aplicativo não esteja em execução (ver seção 4).

## 3. Como copiar/exportar

1. **Feche o OPPERAI** (ver seção 4).
2. Copie o arquivo `eventpro.sqlite` para um destino seguro (disco externo,
   pasta sincronizada da empresa, nuvem privada).
3. Por segurança, **copie junto os arquivos `-wal` e `-shm`**, se existirem
   (`eventpro.sqlite-wal`, `eventpro.sqlite-shm`). Eles fazem parte do mesmo
   banco e garantem consistência total.

Exemplo (macOS — Beta sandboxed / BANCO REAL):

```bash
mkdir -p ~/eventpro-backups/2026-08-27
DB=~/Library/Containers/com.example.eventpro/Data/Library/Application\ Support/com.example.eventpro/eventpro/db
cp "$DB/eventpro.sqlite"* ~/eventpro-backups/2026-08-27/
```

> Ajuste o caminho conforme a seção 1: **no Mac do Beta o banco real fica no
> Container**. Se a ferramenta/auditoria apontar para o Application Support
> global (fora do sandbox), ela estará olhando o banco ERRADO.

Recomenda-se nomear a pasta de backup com a data (como acima) para preservar
histórico.

## 4. Cuidados para não copiar em estado inconsistente

- **Sempre feche o aplicativo antes de copiar.** Com o app aberto, o SQLite
  pode estar com escrita em andamento e o arquivo copiado pode ficar
  inconsistente.
- **Não renomeie, mova ou exclua** o arquivo original enquanto o app estiver
  aberto.
- Se existirem arquivos `-wal`/`-shm` no momento da cópia, copie-os junto.
- **Nunca edite o `.sqlite` manualmente** (sem ferramenta SQLite apropriada) —
  uma corrupção tornaria o banco irrecuperável.
- **Não mantenha backups em rede/armazenamento do próprio app** (evite backups
  dentro da pasta do aplicativo).

> A forma mais segura de "fechar" o banco é encerrar o aplicativo por completo
> (Cmd+Q no macOS) e confirmar que o processo não está ativo.

## 5. Como restaurar

1. Feche o OPPERAI.
2. **Faça uma cópia do arquivo atual** (para reverter, se necessário).
3. Substitua o arquivo do banco pelo backup desejado:
   - Apague os arquivos `eventpro.sqlite-wal` e `eventpro.sqlite-shm`
     antigos, se existirem (são derivados do arquivo principal).
   - Copie o backup para o caminho exato da seção 1.
4. Abra o OPPERAI. Os dados devem aparecer como estavam na data do backup.

> A restauração só funciona entre **versões compatíveis do schema**. Se o banco
> foi criado em uma versão mais nova, abrir em versão mais antiga pode falhar.
> Por isso, faça backup **antes** de atualizar o aplicativo.

## 6. Recomendação mínima antes do Beta

Antes de liberar o uso real (Beta), garantir, no mínimo:

- Um **procedimento escrito** de backup (este documento) e operador treinado.
- Um backup de referência **antes da primeira operação real**.
- Um teste de **restauração completo** (copiar backup → restaurar em uma
  instalação limpa → conferir dados) realizado pelo menos uma vez em
  homologação.

### POST-BETA (fora desta fase)

- Backup automático agendado.
- Retenção/rotação de versões.
- Exportação em formato interoperável (CSV/JSON) por módulo.
- Integração com o futuro backend (WhatsApp/sincronização).
