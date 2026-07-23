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
    return new Response(
      JSON.stringify({
        output_text: JSON.stringify({
          id: "lesson-1",
          title: "Tecnologia",
          level: "Fluência avançada",
          exercises: [],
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
