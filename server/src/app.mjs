import { ServiceError } from "./groq_service.mjs";

const MAX_BODY_BYTES = 16_384;
const RATE_LIMIT_WINDOW_MS = 10 * 60 * 1_000;
const RATE_LIMIT_MAX_REQUESTS = 50;

export function createHandler({ groqService }) {
  const rateLimits = new Map();

  return async function handler(request, response) {
    setCorsHeaders(response);
    if (request.method === "OPTIONS") {
      response.writeHead(204);
      response.end();
      return;
    }

    try {
      const url = new URL(request.url, "http://localhost");
      if (request.method === "POST" && url.pathname.startsWith("/api/")) {
        consumeRateLimit(request, rateLimits);
      }
      if (request.method === "GET" && url.pathname === "/health") {
        sendJson(response, 200, {
          status: "ok",
          aiConfigured: groqService.isConfigured,
          aiProvider: "groq",
        });
        return;
      }

      if (request.method === "POST" && url.pathname === "/api/lessons") {
        const body = await readJson(request);
        const topic = requiredText(
          body.context ?? body.topic,
          "contexto",
          3,
          500,
        );
        const dialogueCount = integerInRange(body.dialogueCount ?? body.exerciseCount ?? 20, 5, 20);
        const dialogueMode = body.dialogueMode === "independent" ? "independent" : "continuous";
        const lesson = await groqService.generateLesson({
          topic,
          level: body.level === "advanced" ? "advanced" : "advanced",
          dialogueCount,
          dialogueMode,
        });
        sendJson(response, 200, lesson);
        return;
      }

      if (request.method === "POST" && url.pathname === "/api/speech") {
        const body = await readJson(request);
        const text = requiredText(body.text, "texto", 1, 200);
        const audio = await groqService.generateSpeech({
          text,
          slowly: body.speed === "slow",
        });
        response.writeHead(200, {
          "Content-Type": "audio/wav",
          "Content-Length": audio.length,
          "Cache-Control": "public, max-age=86400",
        });
        response.end(audio);
        return;
      }

      sendJson(response, 404, { error: "Rota não encontrada." });
    } catch (error) {
      const statusCode =
        error instanceof ServiceError ? error.statusCode : 400;
      const message =
        error instanceof Error
          ? error.message
          : "Não foi possível processar a solicitação.";
      sendJson(response, statusCode, { error: message });
    }
  };
}

function consumeRateLimit(request, rateLimits) {
  const forwarded = request.headers["x-forwarded-for"];
  const clientId =
    (typeof forwarded === "string" ? forwarded.split(",")[0].trim() : "") ||
    request.socket.remoteAddress ||
    "unknown";
  const now = Date.now();
  const current = rateLimits.get(clientId);
  if (!current || now - current.startedAt >= RATE_LIMIT_WINDOW_MS) {
    rateLimits.set(clientId, { count: 1, startedAt: now });
    return;
  }
  if (current.count >= RATE_LIMIT_MAX_REQUESTS) {
    throw new ServiceError(
      429,
      "Muitas solicitações em pouco tempo. Aguarde alguns minutos.",
    );
  }
  current.count += 1;
}

function setCorsHeaders(response) {
  response.setHeader("Access-Control-Allow-Origin", "*");
  response.setHeader("Access-Control-Allow-Methods", "GET,POST,OPTIONS");
  response.setHeader("Access-Control-Allow-Headers", "Content-Type");
}

function sendJson(response, statusCode, payload) {
  const body = JSON.stringify(payload);
  response.writeHead(statusCode, {
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": Buffer.byteLength(body),
  });
  response.end(body);
}

async function readJson(request) {
  const chunks = [];
  let size = 0;
  for await (const chunk of request) {
    size += chunk.length;
    if (size > MAX_BODY_BYTES) {
      throw new ServiceError(413, "Solicitação muito grande.");
    }
    chunks.push(chunk);
  }
  if (chunks.length === 0) return {};
  try {
    return JSON.parse(Buffer.concat(chunks).toString("utf8"));
  } catch {
    throw new ServiceError(400, "JSON inválido.");
  }
}

function requiredText(value, field, minLength, maxLength) {
  if (typeof value !== "string") {
    throw new ServiceError(400, `Informe o ${field}.`);
  }
  const normalized = value.trim();
  if (
    normalized.length < minLength ||
    normalized.length > maxLength
  ) {
    throw new ServiceError(
      400,
      `O ${field} deve ter entre ${minLength} e ${maxLength} caracteres.`,
    );
  }
  return normalized;
}

function integerInRange(value, minimum, maximum) {
  if (
    !Number.isInteger(value) ||
    value < minimum ||
    value > maximum
  ) {
    throw new ServiceError(
      400,
      `A quantidade deve ficar entre ${minimum} e ${maximum}.`,
    );
  }
  return value;
}
