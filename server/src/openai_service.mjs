const OPENAI_API_URL = "https://api.openai.com/v1";

export class OpenAIService {
  constructor({
    apiKey,
    textModel = "gpt-5.6-sol",
    ttsModel = "gpt-4o-mini-tts",
    ttsVoice = "marin",
    fetchImpl = globalThis.fetch,
  }) {
    this.apiKey = apiKey;
    this.textModel = textModel;
    this.ttsModel = ttsModel;
    this.ttsVoice = ttsVoice;
    this.fetchImpl = fetchImpl;
  }

  get isConfigured() {
    return Boolean(this.apiKey);
  }

  async generateLesson({ topic, level = "advanced", exerciseCount = 100 }) {
    this.#assertConfigured();
    const batchSize = 20;
    const batchCount = Math.ceil(exerciseCount / batchSize);
    const batches = await Promise.all(
      Array.from({ length: batchCount }, (_, batchIndex) => {
        const count = Math.min(
          batchSize,
          exerciseCount - batchIndex * batchSize,
        );
        return this.#generateLessonBatch({
          topic,
          level,
          exerciseCount: count,
          batchIndex,
          batchCount,
        });
      }),
    );

    let exercises = deduplicateExercises(
      batches.flatMap((batch) => batch.exercises),
    );
    for (
      let retryIndex = 0;
      exercises.length < exerciseCount && retryIndex < 2;
      retryIndex += 1
    ) {
      const missingCount = exerciseCount - exercises.length;
      const replacement = await this.#generateLessonBatch({
        topic,
        level,
        exerciseCount: missingCount,
        batchIndex: batchCount + retryIndex,
        batchCount: batchCount + 2,
        excludedTexts: exercises.map((exercise) => exercise.text),
      });
      exercises = deduplicateExercises([
        ...exercises,
        ...replacement.exercises,
      ]);
    }
    if (exercises.length !== exerciseCount) {
      throw new ServiceError(
        502,
        "A IA repetiu exercícios no lote. Tente gerar novamente.",
      );
    }

    const firstBatch = batches[0];
    return {
      id: `${firstBatch.id}-${exerciseCount}`,
      title: firstBatch.title,
      level: firstBatch.level,
      topic,
      exercises: exercises.map((exercise, index) => ({
        ...exercise,
        id: `exercise-${String(index + 1).padStart(3, "0")}`,
      })),
      generatedByAi: true,
    };
  }

  async #generateLessonBatch({
    topic,
    level,
    exerciseCount,
    batchIndex,
    batchCount,
    excludedTexts = [],
  }) {
    const response = await this.fetchImpl(`${OPENAI_API_URL}/responses`, {
      method: "POST",
      headers: this.#headers(),
      body: JSON.stringify({
        model: this.textModel,
        input: [
          {
            role: "system",
            content: [
              {
                type: "input_text",
                text:
                  "Você cria práticas de inglês por repetição guiada para " +
                  "brasileiros. O produto não é um chatbot: cada item deve " +
                  "ser uma fala prevista para o usuário ouvir, compreender e " +
                  "repetir. Use inglês falado natural, tradução pt-BR fiel, " +
                  "contexto curto e uma dica objetiva de ritmo ou pronúncia. " +
                  "Não inclua transcrição fonética. Não peça respostas " +
                  "improvisadas e não repita frases dentro do lote.",
              },
            ],
          },
          {
            role: "user",
            content: [
              {
                type: "input_text",
                text:
                  `Crie ${exerciseCount} exercícios de nível ${level} sobre ` +
                  `"${topic}". Varie situações e intenções comunicativas, ` +
                  "mantenha cada fala adequada para repetição em 3 a 9 " +
                  "segundos e use português do Brasil nas traduções. Este é " +
                  `o bloco ${batchIndex + 1} de ${batchCount}; use a faixa ` +
                  `temática ${batchFocus(batchIndex)} para diferenciá-lo.` +
                  excludedInstruction(excludedTexts),
              },
            ],
          },
        ],
        text: {
          format: {
            type: "json_schema",
            name: "guolinguo_lesson",
            strict: true,
            schema: lessonSchema(exerciseCount),
          },
        },
      }),
    });

    const payload = await parseJsonResponse(response);
    const lessonText = extractOutputText(payload);
    return JSON.parse(lessonText);
  }

  async generateSpeech({ text, slowly = false }) {
    this.#assertConfigured();
    const response = await this.fetchImpl(`${OPENAI_API_URL}/audio/speech`, {
      method: "POST",
      headers: this.#headers(),
      body: JSON.stringify({
        model: this.ttsModel,
        voice: this.ttsVoice,
        input: text,
        response_format: "mp3",
        instructions: slowly
          ? "Speak natural American English clearly, warmly, and about 25% slower than normal. Preserve natural intonation."
          : "Speak natural American English with a warm, confident voice, conversational rhythm, connected speech, and clear intonation.",
      }),
    });

    if (!response.ok) await throwOpenAIError(response);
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

export function extractOutputText(payload) {
  if (typeof payload.output_text === "string" && payload.output_text) {
    return payload.output_text;
  }
  for (const item of payload.output ?? []) {
    for (const content of item.content ?? []) {
      if (content.type === "output_text" && typeof content.text === "string") {
        return content.text;
      }
    }
  }
  throw new ServiceError(502, "A IA não retornou o conteúdo da prática.");
}

async function parseJsonResponse(response) {
  if (!response.ok) await throwOpenAIError(response);
  return response.json();
}

async function throwOpenAIError(response) {
  let detail = "";
  try {
    const payload = await response.json();
    detail = payload?.error?.message ?? "";
  } catch {
    // A resposta pode não ser JSON.
  }
  throw new ServiceError(
    502,
    detail
      ? `O serviço de IA recusou a solicitação: ${detail}`
      : "O serviço de IA não respondeu corretamente.",
  );
}

function lessonSchema(exerciseCount) {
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
        minItems: exerciseCount,
        maxItems: exerciseCount,
        items: {
          type: "object",
          additionalProperties: false,
          required: [
            "id",
            "text",
            "translation",
            "context",
            "focus",
            "expectedDurationMs"
          ],
          properties: {
            id: { type: "string" },
            text: { type: "string" },
            translation: { type: "string" },
            context: { type: "string" },
            focus: { type: "string" },
            expectedDurationMs: {
              type: "integer",
              minimum: 2500,
              maximum: 10000
            }
          }
        }
      }
    }
  };
}

function batchFocus(batchIndex) {
  const focuses = [
    "situações essenciais e abertura de conversa",
    "perguntas, respostas e troca de opiniões",
    "situações práticas e resolução de problemas",
    "explicações, comparação e tomada de decisão",
    "nuances avançadas, histórias e encerramento",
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
