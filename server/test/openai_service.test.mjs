import assert from "node:assert/strict";
import test from "node:test";

import {
  extractOutputText,
  OpenAIService,
  ServiceError,
} from "../src/openai_service.mjs";

test("extrai texto estruturado da resposta", () => {
  const text = extractOutputText({
    output: [
      {
        content: [{ type: "output_text", text: '{"title":"Teste"}' }],
      },
    ],
  });
  assert.equal(text, '{"title":"Teste"}');
});

test("recusa geração sem chave no servidor", async () => {
  const service = new OpenAIService({ apiKey: "" });
  await assert.rejects(
    service.generateLesson({ topic: "tecnologia" }),
    (error) =>
      error instanceof ServiceError &&
      error.statusCode === 503 &&
      error.message.includes("não foi configurada"),
  );
});

test("envia tema e esquema estrito à Responses API", async () => {
  let capturedRequest;
  const fakeFetch = async (url, options) => {
    capturedRequest = { url, options };
    const requestBody = JSON.parse(options.body);
    const exerciseCount =
      requestBody.text.format.schema.properties.exercises.minItems;
    return new Response(
      JSON.stringify({
        output_text: JSON.stringify({
          id: "lesson-1",
          title: "Tecnologia",
          level: "Fluência avançada",
          exercises: createExercises(exerciseCount, "tech"),
        }),
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  };
  const service = new OpenAIService({
    apiKey: "test-key",
    fetchImpl: fakeFetch,
  });

  const lesson = await service.generateLesson({
    topic: "inteligência artificial",
    exerciseCount: 10,
  });

  const requestBody = JSON.parse(capturedRequest.options.body);
  assert.equal(capturedRequest.url, "https://api.openai.com/v1/responses");
  assert.equal(requestBody.model, "gpt-5.6-sol");
  assert.equal(requestBody.text.format.strict, true);
  assert.equal(requestBody.text.format.schema.properties.exercises.minItems, 10);
  assert.equal(lesson.topic, "inteligência artificial");
  assert.equal(lesson.generatedByAi, true);
});

test("divide um lote de 100 em cinco blocos de 20", async () => {
  let requestCount = 0;
  const fakeFetch = async (_url, options) => {
    requestCount += 1;
    const requestBody = JSON.parse(options.body);
    const exerciseCount =
      requestBody.text.format.schema.properties.exercises.minItems;
    return new Response(
      JSON.stringify({
        output_text: JSON.stringify({
          id: `lesson-${requestCount}`,
          title: "Entrevista de emprego",
          level: "Fluência avançada",
          exercises: createExercises(
            exerciseCount,
            `batch-${requestCount}`,
          ),
        }),
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  };
  const service = new OpenAIService({
    apiKey: "test-key",
    fetchImpl: fakeFetch,
  });

  const lesson = await service.generateLesson({
    topic: "entrevista de emprego",
    exerciseCount: 100,
  });

  assert.equal(requestCount, 5);
  assert.equal(lesson.exercises.length, 100);
  assert.equal(lesson.exercises[0].id, "exercise-001");
  assert.equal(lesson.exercises[99].id, "exercise-100");
});

function createExercises(count, prefix) {
  return Array.from({ length: count }, (_, index) => ({
    id: `${prefix}-${index + 1}`,
    text: `Natural English sentence ${prefix} number ${index + 1}.`,
    translation: `Frase natural ${prefix} número ${index + 1}.`,
    context: "Contexto real",
    focus: "Conecte as palavras com naturalidade.",
    expectedDurationMs: 4000,
  }));
}
