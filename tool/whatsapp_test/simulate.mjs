// D1.4 — simulação ponta a ponta contra o bridge REAL, sem a Meta.
//
// Prova o caminho inteiro que o app usa, com os mesmos bytes que a Meta envia
// (incluindo X-Hub-Signature-256). Não substitui o teste com o número oficial,
// mas elimina toda a incerteza que não depende da Meta:
//
//   handshake → assinatura inválida recusada → entrega aceita → /inbox →
//   /reply → /processed → reentrega deduplicada → persistência após reinício.
//
// Usa credenciais SINTÉTICAS num diretório temporário: não toca no .env.local,
// não chama a Graph API, não escreve no banco de produção.
//
//   node tool/whatsapp_test/simulate.mjs

import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { createHmac } from 'node:crypto';
import { mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const SERVER = join(here, 'server.mjs');

const APP_SECRET = 'synthetic-app-secret-0123456789ab';
const VERIFY_TOKEN = 'synthetic-verify-token-0123456789abcdef';
const PHONE_ID = '111222333444555';
const BRIDGE_KEY = 'synthetic-bridge-key-0123456789abcdef';
const RECIPIENT = '5551999998888';

/// Porta livre: um bridge de demo já rodando na 8899 faria a simulação falar
/// com o servidor errado e "provar" a coisa errada.
async function pickPort(start = 8901) {
  for (let port = start; port < start + 20; port++) {
    const free = await new Promise((resolve) => {
      const probe = createServer();
      probe.once('error', () => resolve(false));
      probe.once('listening', () => probe.close(() => resolve(true)));
      probe.listen(port, '127.0.0.1');
    });
    if (free) return port;
  }
  throw new Error('nenhuma porta livre para a simulação');
}

const PORT = await pickPort();
const BASE = `http://127.0.0.1:${PORT}`;

let failures = 0;
const ok = (m) => console.log(`\x1b[32m✓\x1b[0m ${m}`);
const bad = (m) => {
  failures++;
  console.log(`\x1b[31m✗\x1b[0m ${m}`);
};
const step = (m) => console.log(`\n\x1b[1m${m}\x1b[0m`);

const dir = await mkdtemp(join(tmpdir(), 'wa-test-'));
const envPath = join(dir, '.env.local');
await writeFile(
  envPath,
  [
    `WHATSAPP_VERIFY_TOKEN=${VERIFY_TOKEN}`,
    `WHATSAPP_APP_SECRET=${APP_SECRET}`,
    `WHATSAPP_ACCESS_TOKEN=synthetic-access-token-${'x'.repeat(60)}`,
    `WHATSAPP_PHONE_NUMBER_ID=${PHONE_ID}`,
    `BRIDGE_API_KEY=${BRIDGE_KEY}`,
    `TEST_BRIDGE_PORT=${PORT}`,
    `TEST_BRIDGE_STATE_FILE=${join(dir, 'state.json')}`,
    `TEST_BRIDGE_DRY_REPLY=1`,
    `TEST_RECIPIENT=${RECIPIENT}`,
  ].join('\n'),
  'utf8',
);

function startServer() {
  const child = spawn(process.execPath, [SERVER], {
    env: { ...process.env, TEST_BRIDGE_ENV_FILE: envPath },
    stdio: ['ignore', 'pipe', 'pipe'],
  });
  child.stdout.on('data', () => {});
  child.stderr.on('data', (d) => process.stderr.write(`[server] ${d}`));
  return child;
}

async function waitForServer(timeoutMs = 15000) {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    try {
      const res = await fetch(`${BASE}/health`);
      if (res.ok) return res.json();
    } catch {
      /* ainda subindo */
    }
    await new Promise((r) => setTimeout(r, 150));
  }
  throw new Error('servidor não respondeu em /health');
}

const inboundPayload = (wamid, text) =>
  JSON.stringify({
    object: 'whatsapp_business_account',
    entry: [
      {
        id: 'test-waba',
        changes: [
          {
            field: 'messages',
            value: {
              messaging_product: 'whatsapp',
              metadata: { phone_number_id: PHONE_ID },
              contacts: [{ profile: { name: 'Destinatário Teste' }, wa_id: RECIPIENT }],
              messages: [
                {
                  from: RECIPIENT,
                  id: wamid,
                  timestamp: String(Math.floor(Date.now() / 1000)),
                  type: 'text',
                  text: { body: text },
                },
              ],
            },
          },
        ],
      },
    ],
  });

const sign = (body, secret = APP_SECRET) =>
  'sha256=' + createHmac('sha256', secret).update(body, 'utf8').digest('hex');

async function deliver(body, { signature } = {}) {
  const res = await fetch(`${BASE}/`, {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'x-hub-signature-256': signature ?? sign(body),
    },
    body,
  });
  const text = await res.text();
  return { status: res.status, body: text };
}

async function inbox() {
  const res = await fetch(`${BASE}/inbox`, {
    headers: { Authorization: `Bearer ${BRIDGE_KEY}` },
  });
  return res.json();
}

let server = startServer();
try {
  step('1. bridge local no ar');
  const health = await waitForServer();
  ok(`/health respondeu (dry-reply: ${health.dryReply})`);

  step('2. handshake do webhook (como a Meta faz ao salvar a URL)');
  const challenge = 'challenge-1234567890';
  const hs = await fetch(
    `${BASE}/?hub.mode=subscribe&hub.verify_token=${encodeURIComponent(VERIFY_TOKEN)}&hub.challenge=${challenge}`,
  );
  const hsBody = await hs.text();
  if (hs.status === 200 && hsBody === challenge) {
    ok('challenge devolvido corretamente');
  } else {
    bad(`handshake falhou (status ${hs.status}, corpo "${hsBody.slice(0, 40)}")`);
  }

  step('3. verify token errado precisa ser recusado');
  const hsBad = await fetch(
    `${BASE}/?hub.mode=subscribe&hub.verify_token=errado&hub.challenge=${challenge}`,
  );
  if (hsBad.status >= 400) ok(`recusado (${hsBad.status}) — fail-closed`);
  else bad(`aceitou verify token errado (${hsBad.status})`);

  step('4. entrega sem assinatura precisa ser recusada');
  const body1 = inboundPayload('wamid.TEST-INBOUND-0001', 'Olá, quero um orçamento.');
  const unsigned = await deliver(body1, { signature: 'sha256=deadbeef' });
  if (unsigned.status === 401 || unsigned.status === 403) {
    ok(`recusada (${unsigned.status}) — assinatura obrigatória`);
  } else {
    bad(`aceitou entrega com assinatura falsa (${unsigned.status})`);
  }

  step('5. entrega assinada corretamente');
  const first = await deliver(body1);
  if (first.status === 200) ok('webhook aceito e persistido');
  else bad(`webhook recusado (${first.status}: ${first.body.slice(0, 120)})`);

  step('6. /inbox lista a mensagem pendente');
  let box = await inbox();
  if (box.count === 1 && box.messages[0].from === RECIPIENT) {
    ok(`1 pendente de ***${RECIPIENT.slice(-4)}: "${box.messages[0].content}"`);
  } else {
    bad(`/inbox devolveu count=${box.count}`);
  }

  step('7. reentrega do mesmo wamid não duplica');
  await deliver(body1);
  box = await inbox();
  if (box.count === 1) ok('reentrega ignorada — deduplicação por wamid');
  else bad(`duplicou: count=${box.count}`);

  step('8. /reply (modo seco: nada sai para a Meta)');
  const reply = await fetch(`${BASE}/reply`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${BRIDGE_KEY}`, 'content-type': 'application/json' },
    body: JSON.stringify({ to: RECIPIENT, text: 'Claro! Qual a data do evento?' }),
  });
  if (reply.status === 200) ok('resposta registrada pelo bridge');
  else bad(`/reply falhou (${reply.status}: ${(await reply.text()).slice(0, 120)})`);

  const dry = await fetch(`${BASE}/_state`, {
    headers: { Authorization: `Bearer ${BRIDGE_KEY}` },
  }).then((r) => r.json());
  if (dry.dryRunOutbound?.length === 1) {
    ok(`Graph API não foi chamada de verdade — intenção gravada (${dry.dryRunOutbound[0].textLength} chars)`);
  } else {
    bad(`modo seco não registrou a intenção (${JSON.stringify(dry.dryRunOutbound)})`);
  }

  step('9. /processed remove da fila');
  if (box.count === 0) {
    bad('nada para processar — o passo 6 já havia falhado');
  } else {
    const processed = await fetch(`${BASE}/processed`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${BRIDGE_KEY}`, 'content-type': 'application/json' },
      body: JSON.stringify({ messageIds: [box.messages[0].id] }),
    });
    box = await inbox();
    if (processed.status === 200 && box.count === 0) ok('fila zerada');
    else bad(`/processed status=${processed.status}, restantes=${box.count}`);
  }

  step('10. persistência: reinício do processo mantém o estado');
  server.kill('SIGTERM');
  await new Promise((r) => setTimeout(r, 400));
  server = startServer();
  await waitForServer();
  const afterRestart = await fetch(`${BASE}/_state`, {
    headers: { Authorization: `Bearer ${BRIDGE_KEY}` },
  }).then((r) => r.json());
  if (afterRestart.summary.inbound >= 1 && afterRestart.summary.duplicateWamids === 0) {
    ok(
      `estado sobreviveu: ${afterRestart.summary.conversations} conversa(s), ` +
        `${afterRestart.summary.inbound} entrada(s), ${afterRestart.summary.outbound} saída(s)`,
    );
  } else {
    bad(`estado perdido no reinício: ${JSON.stringify(afterRestart.summary)}`);
  }
} finally {
  server.kill('SIGTERM');
  await rm(dir, { recursive: true, force: true });
}

console.log('');
if (failures > 0) {
  console.log(`\x1b[31m${failures} falha(s) na simulação.\x1b[0m`);
  process.exit(1);
}
console.log(
  '\x1b[32mSimulação completa: webhook → inbox → reply → processed → dedupe → persistência.\x1b[0m',
);
