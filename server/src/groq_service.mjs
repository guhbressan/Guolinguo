const GROQ_API_URL = "https://api.groq.com/openai/v1";

export class GroqService {
  constructor({
    apiKey,
    textModel = "openai/gpt-oss-120b",
    ttsModel = "canopylabs/orpheus-v1-english",
    ttsVoice = "hannah",
    fetchImpl = globalThis.fetch,
    sleepImpl = sleep,
  }) {
    this.apiKey = apiKey;
    this.textModel = textModel;
    this.ttsModel = ttsModel;
    this.ttsVoice = ttsVoice;
    this.fetchImpl = fetchImpl;
    this.sleepImpl = sleepImpl;
  }

  get isConfigured() {
    return Boolean(this.apiKey);
  }

  async generateLesson({
    topic,
    level = "advanced",
    dialogueCount = 20,
    dialogueMode = "continuous",
  }) {
    this.#assertConfigured();
    const batchSize = 5;
    const batchCount = Math.ceil(dialogueCount / batchSize);
    const exercises = [];
    let lessonInfo = null;

    for (let batchIndex = 0; batchIndex < batchCount; batchIndex += 1) {
      const count = Math.min(batchSize, dialogueCount - exercises.length);
      const batch = await this.#generateLessonBatch({
        topic,
        level,
        dialogueCount: count,
        dialogueMode,
        batchIndex,
        batchCount,
        previousTurns: exercises,
      });
      lessonInfo ??= batch;
      exercises.push(...batch.exercises.filter(isValidDialogue));
    }

    let uniqueExercises = deduplicateExercises(exercises);
    for (let retryIndex = 0; uniqueExercises.length < dialogueCount && retryIndex < 2; retryIndex += 1) {
      const missingCount = Math.min(5, dialogueCount - uniqueExercises.length);
      const replacement = await this.#generateLessonBatch({
        topic,
        level,
        dialogueCount: missingCount,
        dialogueMode,
        batchIndex: batchCount + retryIndex,
        batchCount: batchCount + 2,
        previousTurns: uniqueExercises,
        excludedTexts: uniqueExercises.map((exercise) => exercise.text),
      });
      uniqueExercises = deduplicateExercises([
        ...uniqueExercises,
        ...replacement.exercises.filter(isValidDialogue),
      ]);
    }

    if (uniqueExercises.length < dialogueCount) {
      throw new ServiceError(502, "A IA não retornou diálogos válidos e únicos suficientes. Tente novamente.");
    }

    return {
      id: `${lessonInfo.id}-${dialogueCount}`,
      title: lessonInfo.title,
      level: lessonInfo.level,
      topic,
      dialogueMode,
      exercises: uniqueExercises.slice(0, dialogueCount).map((exercise, index) => ({
        ...exercise,
        id: `dialogue-${String(index + 1).padStart(3, "0")}`,
      })),
      generatedByAi: true,
    };
  }

  async #generateLessonBatch({
    topic,
    level,
    dialogueCount,
    dialogueMode,
    batchIndex,
    batchCount,
    previousTurns = [],
    excludedTexts = [],
  }) {
    const continuous = dialogueMode === "continuous";
    const systemPrompt =
      "Você cria diálogos de inglês por repetição guiada para brasileiros. " +
      "Cada item deve conter uma pergunta natural em inglês e sua tradução pt-BR, " +
      "mais uma resposta sugerida natural em inglês e sua tradução pt-BR. " +
      "A pergunta e sua tradução terminam com '?'. A resposta não deve ser outra pergunta. " +
      "Use frases faladas de 3 a 9 segundos, contexto curto e dicas objetivas de pronúncia. " +
      (continuous
        ? "Todos os itens formam uma única conversa contínua: cada resposta deve responder à pergunta e preparar naturalmente o próximo turno. "
        : "Cada item é uma situação independente dentro do mesmo tema. ") +
      "Não invente fatos pessoais não informados e não repita falas.";

    const priorContext = continuousContext(previousTurns);
    const userPrompt =
      `Crie ${dialogueCount} pares de pergunta e resposta de nível ${level} sobre: "${topic}". ` +
      `Este é o bloco ${batchIndex + 1} de ${batchCount}. ` +
      (continuous && priorContext
        ? `Continue exatamente a conversa após estes turnos já gerados:\n${priorContext}\n`
        : `Use o foco temático: ${batchFocus(batchIndex)}. `) +
      "Use português do Brasil nas traduções. Cada resposta deve fazer sentido direto com sua pergunta." +
      excludedInstruction(excludedTexts);

    const url = `${GROQ_API_URL}/chat/completions`;
    const options = {
      method: "POST",
      headers: this.#headers(),
      body: JSON.stringify({
        model: this.textModel,
        messages: [
          { role: "system", content: systemPrompt },
          { role: "user", content: userPrompt },
        ],
        reasoning_effort: "low",
        response_format: {
          type: "json_schema",
          json_schema: {
            name: "guolinguo_dialogues",
            strict: true,
            schema: lessonSchema(dialogueCount),
          },
        },
      }),
    };
    const response = await this.#fetchWithRateLimitRetry(url, options);
    const payload = await parseJsonResponse(response);
    return JSON.parse(extractMessageContent(payload));
  }

  async #fetchWithRateLimitRetry(url, options) {
    const maxAttempts = 6;
    for (let attempt = 1; attempt <= maxAttempts; attempt += 1) {
      const response = await this.fetchImpl(url, options);
      const limited = response.status === 429;
      const invalidJson = await isRetryableGenerationFailure(response.clone());
      if ((!limited && !invalidJson) || attempt === maxAttempts) return response;
      const waitMs = limited
        ? await rateLimitDelayMs(response.clone())
        : Math.min(750 * attempt, 3000);
      await this.sleepImpl(waitMs);
    }
    throw new ServiceError(429, "Limite temporário da Groq atingido.");
  }

  async generateSpeech({ text, slowly = false }) {
    this.#assertConfigured();
    const response = await this.fetchImpl(`${GROQ_API_URL}/audio/speech`, {
      method: "POST",
      headers: this.#headers(),
      body: JSON.stringify({
        model: this.ttsModel,
        voice: this.ttsVoice,
        input: text,
        response_format: "wav",
        speed: slowly ? 0.75 : 1,
      }),
    });

    if (!response.ok) await throwGroqError(response);
    return Buffer.from(await response.arrayBuffer());
  }

  #headers() {
    return {
      Authorization: `Bearer ${this.apiKey}`,
      "Content-Type": "application/json",
    };
  }

  #assertConfigured() {
    if (!this.isConfigured) {
      throw new ServiceError(
        503,
        "A geração por IA ainda não foi configurada no servidor.",
      );
    }
  }
}

export class ServiceError extends Error {
  constructor(statusCode, message) {
    super(message);
    this.statusCode = statusCode;
  }
}

export function extractMessageContent(payload) {
  const content = payload?.choices?.[0]?.message?.content;
  if (typeof content === "string" && content.trim()) return content;
  throw new ServiceError(502, "A IA não retornou o conteúdo da prática.");
}

async function parseJsonResponse(response) {
  if (!response.ok) await throwGroqError(response);
  return response.json();
}

async function throwGroqError(response) {
  let detail = "";
  try {
    const payload = await response.json();
    detail = payload?.error?.message ?? "";
  } catch {
    // A resposta pode não ser JSON.
  }
  throw new ServiceError(
    response.status === 429 ? 429 : 502,
    detail
      ? `O serviço da Groq recusou a solicitação: ${detail}`
      : "O serviço da Groq não respondeu corretamente.",
  );
}

async function isRetryableGenerationFailure(response) {
  if (response.status !== 400) return false;
  try {
    const payload = await response.json();
    const message = payload?.error?.message ?? "";
    return (
      Boolean(payload?.error?.failed_generation) ||
      /failed to generate json|failed_generation/i.test(message)
    );
  } catch {
    return false;
  }
}

async function rateLimitDelayMs(response) {
  const retryAfter = Number(response.headers.get("retry-after"));
  if (Number.isFinite(retryAfter) && retryAfter > 0) {
    return Math.min(Math.max(Math.ceil(retryAfter * 1000) + 250, 500), 60_000);
  }

  let detail = "";
  try {
    const payload = await response.json();
    detail = payload?.error?.message ?? "";
  } catch {
    // Usa a espera conservadora abaixo quando não há JSON.
  }
  const match = detail.match(/try again in\s+([\d.]+)\s*(ms|s|m)/i);
  if (!match) return 15_000;
  const value = Number(match[1]);
  const unit = match[2].toLowerCase();
  const multiplier = unit === "ms" ? 1 : unit === "s" ? 1000 : 60_000;
  return Math.min(Math.max(Math.ceil(value * multiplier) + 250, 500), 60_000);
}

function sleep(milliseconds) {
  return new Promise((resolve) => setTimeout(resolve, milliseconds));
}

function lessonSchema(dialogueCount) {
  return {
    type: "object",
    additionalProperties: false,
    required: ["id", "title", "level", "exercises"],
    properties: {
      id: { type: "string" },
      title: { type: "string" },
      level: { type: "string", enum: ["Fluência avançada"] },
      exercises: {
        type: "array",
        minItems: dialogueCount,
        maxItems: dialogueCount,
        items: {
          type: "object",
          additionalProperties: false,
          required: [
            "id", "text", "translation", "context", "focus", "expectedDurationMs",
            "answerText", "answerTranslation", "answerFocus", "answerExpectedDurationMs"
          ],
          properties: {
            id: { type: "string" },
            text: { type: "string" },
            translation: { type: "string" },
            context: { type: "string" },
            focus: { type: "string" },
            expectedDurationMs: { type: "integer", minimum: 2500, maximum: 10000 },
            answerText: { type: "string" },
            answerTranslation: { type: "string" },
            answerFocus: { type: "string" },
            answerExpectedDurationMs: { type: "integer", minimum: 2500, maximum: 10000 }
          }
        }
      }
    }
  };
}

function batchFocus(batchIndex) {
  const focuses = [
    "perguntas para iniciar e manter a conversa",
    "perguntas para esclarecer detalhes e confirmar entendimento",
    "perguntas práticas para resolver problemas",
    "perguntas para comparar opções, opiniões e decisões",
    "perguntas de aprofundamento, acompanhamento e encerramento",
  ];
  return focuses[batchIndex % focuses.length];
}

function excludedInstruction(excludedTexts) {
  if (excludedTexts.length === 0) return "";
  return (
    " Não repita nem reformule estas falas já usadas: " +
    excludedTexts.slice(-100).join(" | ")
  );
}

function cleanDialogue(exercise) {
  return {
    ...exercise,
    text: stripSpeakerPrefix(exercise.text),
    translation: stripSpeakerPrefix(exercise.translation),
    answerText: stripSpeakerPrefix(exercise.answerText),
    answerTranslation: stripSpeakerPrefix(exercise.answerTranslation),
  };
}

function stripSpeakerPrefix(value) {
  return String(value ?? "").replace(/^\s*(?:Q|A|Question|Answer|Pergunta|Resposta)\s*:\s*/i, "").trim();
}
function continuousContext(previousTurns) {
  if (previousTurns.length === 0) return "";
  return previousTurns
    .slice(-10)
    .map((turn, index) => `${index + 1}. Q: ${turn.text}\n   A: ${turn.answerText}`)
    .join("\n");
}

function deduplicateExercises(exercises) {
  const seen = new Set();
  return exercises.filter((exercise) => {
    const normalized = String(exercise.text ?? "")
      .toLocaleLowerCase("en-US")
      .replace(/[^\p{L}\p{N}]+/gu, " ")
      .trim();
    if (!normalized || seen.has(normalized)) return false;
    seen.add(normalized);
    return true;
  });
}

function isValidDialogue(exercise) {
  return (
    typeof exercise?.text === "string" &&
    exercise.text.trim().endsWith("?") &&
    typeof exercise?.translation === "string" &&
    exercise.translation.trim().endsWith("?") &&
    typeof exercise?.answerText === "string" &&
    exercise.answerText.trim().length > 0 &&
    !exercise.answerText.trim().endsWith("?") &&
    typeof exercise?.answerTranslation === "string" &&
    exercise.answerTranslation.trim().length > 0 &&
    typeof exercise?.answerFocus === "string" &&
    exercise.answerFocus.trim().length > 0
  );
}