// D1.4 — diagnóstico do ambiente de teste (não imprime segredo nenhum).
//
// Verifica o que costuma falhar antes de culpar o código:
//   * variável ausente ou com espaço/quebra de linha colada junto;
//   * token de teste colado com "Bearer " ou com aspas;
//   * ID do número comercial no lugar do número de teste (o erro mais caro);
//   * token inválido/expirado (chamada GET read-only à Graph API);
//   * destinatário não normalizado em E.164 sem '+'.
//
// Uso:
//   node tool/whatsapp_test/doctor.mjs            # local, sem rede
//   node tool/whatsapp_test/doctor.mjs --live     # + confirma o token na Meta

import { readFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const envFile = process.env.TEST_BRIDGE_ENV_FILE ?? join(here, '.env.local');
const COMMERCIAL_PHONE_ID = '1287165577816965';
const live = process.argv.includes('--live');

let failures = 0;
const ok = (m) => console.log(`\x1b[32m✓\x1b[0m ${m}`);
const bad = (m, hint) => {
  failures++;
  console.log(`\x1b[31m✗\x1b[0m ${m}`);
  if (hint) console.log(`  → ${hint}`);
};
const warn = (m) => console.log(`\x1b[33m!\x1b[0m ${m}`);

async function loadEnv(path) {
  if (!existsSync(path)) return null;
  const out = {};
  const raw = await readFile(path, 'utf8');
  for (const line of raw.split('\n')) {
    const t = line.trim();
    if (!t || t.startsWith('#')) continue;
    const eq = t.indexOf('=');
    if (eq === -1) continue;
    const k = t.slice(0, eq).trim();
    let v = t.slice(eq + 1).trim();
    if ((v.startsWith('"') && v.endsWith('"')) || (v.startsWith("'") && v.endsWith("'"))) {
      v = v.slice(1, -1);
    }
    out[k] = v;
  }
  return out;
}

console.log('Diagnóstico do ambiente de teste do WhatsApp\n');

const env = await loadEnv(envFile);
if (!env) {
  bad(`não encontrei ${envFile}`, 'cp tool/whatsapp_test/.env.example tool/whatsapp_test/.env.local');
  process.exit(1);
}
ok(`arquivo de ambiente: ${envFile}`);

const required = {
  WHATSAPP_PHONE_NUMBER_ID: 'ID do número de teste',
  WHATSAPP_ACCESS_TOKEN: 'token de acesso de teste',
  WHATSAPP_APP_SECRET: 'chave secreta do app',
  WHATSAPP_VERIFY_TOKEN: 'token de verificação do webhook',
  BRIDGE_API_KEY: 'chave app↔bridge',
};

for (const [key, label] of Object.entries(required)) {
  const value = (env[key] ?? '').trim();
  if (!value) {
    bad(`${key} vazio (${label})`);
    continue;
  }
  if (value !== env[key]) {
    bad(`${key} tem espaço/quebra de linha nas pontas`, 'recole sem espaços');
    continue;
  }
  ok(`${key} presente (${value.length} chars)`);
}

// ---- phone number id -------------------------------------------------------
const phoneId = (env.WHATSAPP_PHONE_NUMBER_ID ?? '').trim();
if (phoneId) {
  if (phoneId === COMMERCIAL_PHONE_ID) {
    bad(
      'WHATSAPP_PHONE_NUMBER_ID é o NÚMERO COMERCIAL',
      'este ambiente é só para o número de teste da Meta; troque o valor',
    );
  } else if (!/^\d{8,25}$/.test(phoneId)) {
    bad(`WHATSAPP_PHONE_NUMBER_ID inválido: '${phoneId.slice(0, 6)}…'`, 'só dígitos');
  } else {
    ok(`ID do número de teste: ${phoneId}`);
  }
}

// ---- token -----------------------------------------------------------------
const token = (env.WHATSAPP_ACCESS_TOKEN ?? '').trim();
if (token) {
  if (/^Bearer\s/i.test(token)) {
    bad('WHATSAPP_ACCESS_TOKEN começa com "Bearer"', 'cole só o token, sem o prefixo');
  } else if (token.length < 40) {
    bad(`WHATSAPP_ACCESS_TOKEN suspeito de truncado (${token.length} chars)`,
      'tokens da Meta têm centenas de caracteres');
  } else {
    ok('formato do token plausível');
  }
}

// ---- verify token ----------------------------------------------------------
const verifyToken = (env.WHATSAPP_VERIFY_TOKEN ?? '').trim();
if (verifyToken) {
  if (verifyToken.length < 16) {
    warn(`WHATSAPP_VERIFY_TOKEN curto (${verifyToken.length} chars) — use 32+`);
  } else {
    ok('verify token com tamanho adequado');
  }
}

// ---- destinatário ----------------------------------------------------------
const recipient = (env.TEST_RECIPIENT ?? '').trim();
if (!recipient) {
  warn('TEST_RECIPIENT vazio — necessário para o teste de ida e volta');
} else if (!/^\d{10,15}$/.test(recipient)) {
  bad(`TEST_RECIPIENT inválido: '${recipient}'`, 'formato E.164 sem "+", só dígitos');
} else {
  ok(`destinatário de teste: ***${recipient.slice(-4)}`);
}

// ---- app secret ------------------------------------------------------------
const secret = (env.WHATSAPP_APP_SECRET ?? '').trim();
if (secret && secret.length !== 32) {
  warn(`WHATSAPP_APP_SECRET tem ${secret.length} chars (o esperado é 32)`);
}

// ---- assinatura do app secret na Graph API (read-only) ---------------------
if (live) {
  console.log('\nConfirmando o token na Meta (GET read-only)…');
  if (!token || !phoneId) {
    bad('sem token/phone id para o teste ao vivo');
  } else {
    try {
      const res = await fetch(
        `https://graph.facebook.com/v26.0/${encodeURIComponent(phoneId)}?fields=display_phone_number,verified_name,quality_rating`,
        { headers: { Authorization: `Bearer ${token}` } },
      );
      const body = await res.json();
      if (res.ok) {
        ok(`token válido — número ${body.display_phone_number ?? '?'} · ${body.verified_name ?? '?'}`);
        if (body.display_phone_number) {
          warn(`confirme que ${body.display_phone_number} é o número de TESTE, não o comercial`);
        }
      } else {
        bad(
          `token recusado pela Meta (${res.status}: ${body?.error?.message ?? 'sem detalhe'})`,
          'o token temporário expira em ~24 h; gere outro em Configuração da API',
        );
      }
    } catch (error) {
      bad(`falha de rede ao chamar a Graph API: ${error.message}`);
    }
  }
}

console.log('');
if (failures > 0) {
  console.log(`\x1b[31m${failures} problema(s) — corrija antes de subir o bridge.\x1b[0m`);
  process.exit(1);
}
console.log('\x1b[32mAmbiente pronto.\x1b[0m');
if (!live) console.log('Rode com --live para confirmar o token na Meta.');
