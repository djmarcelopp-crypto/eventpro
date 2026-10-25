// D1.2 — WhatsApp Embedded Signup v4 + Coexistence (preparação, NÃO deployado).
//
// Por que esta função existe: o registro do número SMB (`is_on_biz_app: true`,
// `platform_type: ON_PREMISE`) falha com
//   "Register endpoint is not available for SMB businesses"
// quando tentado por `/register` direto. O único caminho oficial e não
// destrutivo é o Embedded Signup v4 com
// `featureType=whatsapp_business_app_onboarding` (Coexistence), que preserva o
// número e o WhatsApp Business App do celular.
//
// A troca de `code` por token exige o APP SECRET, que NUNCA pode ir para o app
// Flutter. Por isso ela acontece aqui, e o token resultante não é devolvido em
// nenhuma resposta nem escrito em log.
//
// Rotas (após `/functions/v1/whatsapp-onboarding`):
//   POST /onboard — executa (ou apenas planeja) o onboarding.
//
// Contrato de segurança:
//   * `Authorization: Bearer <ONBOARDING_API_KEY>` (ou BRIDGE_API_KEY como
//     fallback), comparado em tempo constante;
//   * sem `confirm`, a rota é **dry-run**: devolve o plano e não chama a Meta;
//   * `confirm: "EXCHANGE"` troca o code e assina o app na WABA;
//   * `confirm: "REGISTER"` faz também o `register` — ação irreversível do
//     lado da Meta, por isso exige um valor explícito e diferente;
//   * nenhum segredo, token ou telefone completo aparece em resposta ou log.

export interface WhatsappOnboardingEnv {
  WHATSAPP_APP_ID?: string;
  WHATSAPP_APP_SECRET?: string;
  ONBOARDING_API_KEY?: string;
  BRIDGE_API_KEY?: string;
  WHATSAPP_GRAPH_VERSION?: string;
}

export type OnboardingStage = "exchange" | "subscribe" | "register" | "verify";

export interface OnboardingStepResult {
  stage: OnboardingStage;
  ok: boolean;
  /** HTTP status da Meta, quando houve chamada. */
  status?: number;
  /** Código de erro da Meta, quando houve falha. */
  code?: number | string;
  /** Mensagem saneada (sem token, sem telefone completo). */
  message?: string;
}

export interface OnboardingDeps {
  /** Fetch injetável: os testes rodam sem rede. */
  fetchImpl?: typeof fetch;
  now?: () => number;
}

export const defaultGraphVersion = "v26.0";

const maxBodyBytes = 8 * 1024;
const maxCodeLength = 2048;
const pinPattern = /^\d{6}$/;
const idPattern = /^\d{5,32}$/;

/** Comparação em tempo constante — presença do header não é autenticação. */
export function safeEqual(a: string, b: string): boolean {
  const left = new TextEncoder().encode(a);
  const right = new TextEncoder().encode(b);
  let diff = left.length ^ right.length;
  const size = Math.max(left.length, right.length);
  for (let i = 0; i < size; i++) {
    diff |= (left[i] ?? 0) ^ (right[i] ?? 0);
  }
  return diff === 0;
}

/** Oculta telefone em logs/respostas: mantém só os 4 últimos dígitos. */
export function maskPhone(value: string): string {
  const digits = value.replace(/\D/g, "");
  if (digits.length <= 4) return "****";
  return `****${digits.slice(-4)}`;
}

class OnboardingHttpError extends Error {
  readonly status: number;
  readonly payload: Record<string, unknown>;

  constructor(status: number, payload: Record<string, unknown>) {
    super(`onboarding_http_${status}`);
    this.status = status;
    this.payload = payload;
  }
}

function jsonResponse(
  status: number,
  body: Record<string, unknown>,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    },
  });
}

function routePath(req: Request): string {
  const segments = new URL(req.url).pathname.split("/").filter(Boolean);
  const index = segments.lastIndexOf("whatsapp-onboarding");
  const rest = index >= 0 ? segments.slice(index + 1) : segments;
  return rest.join("/");
}

function readBearer(req: Request): string | null {
  const header = req.headers.get("authorization")?.trim() ?? "";
  const match = /^Bearer\s+(.+)$/i.exec(header);
  return match ? match[1].trim() : null;
}

function apiKeyOf(env: WhatsappOnboardingEnv): string {
  return (env.ONBOARDING_API_KEY ?? env.BRIDGE_API_KEY ?? "").trim();
}

function graphBase(env: WhatsappOnboardingEnv): string {
  const version = (env.WHATSAPP_GRAPH_VERSION ?? defaultGraphVersion).trim();
  return `https://graph.facebook.com/${version}`;
}

export interface OnboardBody {
  code: string;
  wabaId: string;
  phoneNumberId: string;
  pin: string;
  confirm: "EXCHANGE" | "REGISTER" | null;
}

function parseBody(raw: unknown): OnboardBody {
  const body = (raw ?? {}) as Record<string, unknown>;
  const code = typeof body.code === "string" ? body.code.trim() : "";
  const wabaId = typeof body.wabaId === "string" ? body.wabaId.trim() : "";
  const phoneNumberId = typeof body.phoneNumberId === "string"
    ? body.phoneNumberId.trim()
    : "";
  const pin = typeof body.pin === "string" ? body.pin.trim() : "";
  const confirmRaw = typeof body.confirm === "string"
    ? body.confirm.trim().toUpperCase()
    : "";
  const confirm = confirmRaw === "REGISTER"
    ? "REGISTER"
    : confirmRaw === "EXCHANGE"
    ? "EXCHANGE"
    : null;

  if (!code || code.length > maxCodeLength) {
    throw new OnboardingHttpError(400, {
      error: { code: "invalid_code", message: "code ausente ou inválido" },
    });
  }
  if (!idPattern.test(wabaId)) {
    throw new OnboardingHttpError(400, {
      error: { code: "invalid_waba_id", message: "wabaId inválido" },
    });
  }
  if (!idPattern.test(phoneNumberId)) {
    throw new OnboardingHttpError(400, {
      error: {
        code: "invalid_phone_number_id",
        message: "phoneNumberId inválido",
      },
    });
  }
  if (!pinPattern.test(pin)) {
    throw new OnboardingHttpError(400, {
      error: {
        code: "invalid_pin",
        message: "pin deve ter exatamente 6 dígitos",
      },
    });
  }
  return { code, wabaId, phoneNumberId, pin, confirm };
}

/** Plano devolvido no dry-run: o que cada nível de `confirm` faria. */
function plannedSteps(env: WhatsappOnboardingEnv): OnboardingStepResult[] {
  const hasSecret = Boolean(env.WHATSAPP_APP_SECRET?.trim());
  const hasAppId = Boolean(env.WHATSAPP_APP_ID?.trim());
  return [
    {
      stage: "exchange",
      ok: hasSecret && hasAppId,
      message: hasSecret && hasAppId
        ? "code → token (server-side, nunca devolvido)"
        : "faltam WHATSAPP_APP_ID / WHATSAPP_APP_SECRET no ambiente",
    },
    { stage: "subscribe", ok: true, message: "POST /{wabaId}/subscribed_apps" },
    {
      stage: "register",
      ok: true,
      message: "POST /{phoneNumberId}/register (exige confirm=REGISTER)",
    },
    {
      stage: "verify",
      ok: true,
      message: "GET /{phoneNumberId} (platform_type/is_on_biz_app/status)",
    },
  ];
}

interface GraphCallResult {
  ok: boolean;
  status: number;
  data: Record<string, unknown>;
}

async function callGraph(
  fetchImpl: typeof fetch,
  url: string,
  init: RequestInit,
): Promise<GraphCallResult> {
  let response: Response;
  try {
    response = await fetchImpl(url, init);
  } catch {
    return { ok: false, status: 0, data: { error: { message: "unreachable" } } };
  }
  let data: Record<string, unknown> = {};
  try {
    const parsed = await response.json();
    if (parsed && typeof parsed === "object") {
      data = parsed as Record<string, unknown>;
    }
  } catch {
    data = {};
  }
  return { ok: response.ok, status: response.status, data };
}

function errorFrom(
  stage: OnboardingStage,
  result: GraphCallResult,
): OnboardingStepResult {
  const error = (result.data.error ?? {}) as Record<string, unknown>;
  const code = typeof error.code === "number" || typeof error.code === "string"
    ? (error.code as number | string)
    : result.status;
  const rawMessage = typeof error.message === "string" ? error.message : "";
  // Mensagem da Meta pode ecoar a URL com `client_secret`: nunca repassar.
  const message = rawMessage.toLowerCase().includes("access_token")
    ? "provider_error"
    : rawMessage.slice(0, 240);
  return { stage, ok: false, status: result.status, code, message };
}

export interface OnboardingRunResult {
  ok: boolean;
  dryRun: boolean;
  steps: OnboardingStepResult[];
}

/** Núcleo testável: executa o onboarding com dependências injetadas. */
export async function runOnboarding(
  body: OnboardBody,
  env: WhatsappOnboardingEnv,
  deps: OnboardingDeps = {},
): Promise<OnboardingRunResult> {
  const fetchImpl = deps.fetchImpl ?? fetch;

  if (body.confirm === null) {
    return { ok: true, dryRun: true, steps: plannedSteps(env) };
  }

  const appId = env.WHATSAPP_APP_ID?.trim() ?? "";
  const appSecret = env.WHATSAPP_APP_SECRET?.trim() ?? "";
  if (!appId || !appSecret) {
    throw new OnboardingHttpError(503, {
      error: {
        code: "not_configured",
        message: "WHATSAPP_APP_ID/WHATSAPP_APP_SECRET ausentes",
      },
    });
  }

  const base = graphBase(env);
  const steps: OnboardingStepResult[] = [];

  // 1. code → token. O token fica apenas nesta variável.
  const exchangeUrl = new URL(`${base}/oauth/access_token`);
  exchangeUrl.searchParams.set("client_id", appId);
  exchangeUrl.searchParams.set("client_secret", appSecret);
  exchangeUrl.searchParams.set("code", body.code);
  const exchange = await callGraph(fetchImpl, exchangeUrl.toString(), {
    method: "GET",
  });
  const accessToken = typeof exchange.data.access_token === "string"
    ? exchange.data.access_token
    : "";

  if (!exchange.ok || !accessToken) {
    steps.push(errorFrom("exchange", exchange));
    return { ok: false, dryRun: false, steps };
  }
  steps.push({ stage: "exchange", ok: true, status: exchange.status });

  const authHeaders = {
    "Authorization": `Bearer ${accessToken}`,
    "Content-Type": "application/json",
  };

  // 2. App assinado na WABA (requisito de webhook da Cloud API).
  const subscribe = await callGraph(
    fetchImpl,
    `${base}/${body.wabaId}/subscribed_apps`,
    { method: "POST", headers: authHeaders },
  );
  if (!subscribe.ok) {
    steps.push(errorFrom("subscribe", subscribe));
    return { ok: false, dryRun: false, steps };
  }
  steps.push({ stage: "subscribe", ok: true, status: subscribe.status });

  // 3. Registro do número — exige confirmação explícita e distinta.
  if (body.confirm === "REGISTER") {
    const register = await callGraph(
      fetchImpl,
      `${base}/${body.phoneNumberId}/register`,
      {
        method: "POST",
        headers: authHeaders,
        body: JSON.stringify({
          messaging_product: "whatsapp",
          pin: body.pin,
        }),
      },
    );
    if (!register.ok) {
      steps.push(errorFrom("register", register));
      return { ok: false, dryRun: false, steps };
    }
    steps.push({ stage: "register", ok: true, status: register.status });
  }

  // 4. Estado final do número (prova de que o registro pegou).
  const verify = await callGraph(
    fetchImpl,
    `${base}/${body.phoneNumberId}?fields=` +
      "display_phone_number,verified_name,status,platform_type,is_on_biz_app,name_status",
    { method: "GET", headers: authHeaders },
  );
  if (!verify.ok) {
    steps.push(errorFrom("verify", verify));
    return { ok: false, dryRun: false, steps };
  }
  const phone = typeof verify.data.display_phone_number === "string"
    ? maskPhone(verify.data.display_phone_number)
    : null;
  steps.push({
    stage: "verify",
    ok: true,
    status: verify.status,
    message: JSON.stringify({
      phone,
      platformType: verify.data.platform_type ?? null,
      isOnBizApp: verify.data.is_on_biz_app ?? null,
      numberStatus: verify.data.status ?? null,
      nameStatus: verify.data.name_status ?? null,
    }),
  });

  return { ok: true, dryRun: false, steps };
}

export async function handleOnboardingRequest(
  req: Request,
  env: WhatsappOnboardingEnv,
  deps: OnboardingDeps = {},
): Promise<Response> {
  const path = routePath(req);

  if (req.method === "OPTIONS") {
    return new Response(null, {
      status: 204,
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers": "authorization, content-type",
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        "Access-Control-Max-Age": "600",
      },
    });
  }

  if (req.method !== "POST") {
    return jsonResponse(405, {
      error: { code: "method_not_allowed", message: "use POST" },
    });
  }

  if (path !== "onboard") {
    return jsonResponse(404, {
      error: { code: "not_found", message: "rota inexistente" },
    });
  }

  const expected = apiKeyOf(env);
  if (!expected) {
    return jsonResponse(503, {
      error: {
        code: "not_configured",
        message: "ONBOARDING_API_KEY/BRIDGE_API_KEY ausentes",
      },
    });
  }
  const provided = readBearer(req);
  if (!provided || !safeEqual(provided, expected)) {
    return jsonResponse(401, {
      error: { code: "unauthorized", message: "credencial inválida" },
    });
  }

  let raw: unknown;
  try {
    const text = await req.text();
    if (text.length > maxBodyBytes) {
      return jsonResponse(413, {
        error: { code: "payload_too_large", message: "corpo acima de 8 KB" },
      });
    }
    raw = text ? JSON.parse(text) : {};
  } catch {
    return jsonResponse(400, {
      error: { code: "invalid_json", message: "corpo não é JSON válido" },
    });
  }

  try {
    const body = parseBody(raw);
    const result = await runOnboarding(body, env, deps);
    return jsonResponse(result.ok ? 200 : 502, {
      ok: result.ok,
      dryRun: result.dryRun,
      steps: result.steps,
    });
  } catch (error) {
    if (error instanceof OnboardingHttpError) {
      return jsonResponse(error.status, error.payload);
    }
    // Nunca propaga stack/mensagem crua: pode conter URL com client_secret.
    return jsonResponse(500, {
      error: { code: "internal_error", message: "falha no onboarding" },
    });
  }
}

const denoGlobal = (globalThis as {
  Deno?: {
    serve?: (handler: (req: Request) => Promise<Response>) => void;
    env?: { toObject(): Record<string, string> };
  };
}).Deno;

if (denoGlobal?.serve && denoGlobal.env) {
  const env = denoGlobal.env.toObject() as WhatsappOnboardingEnv;
  denoGlobal.serve((req) => handleOnboardingRequest(req, env));
}
