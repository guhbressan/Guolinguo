import http from "node:http";

import { createHandler } from "./app.mjs";
import { OpenAIService } from "./openai_service.mjs";

const port = Number.parseInt(process.env.PORT ?? "8787", 10);
const openAIService = new OpenAIService({
  apiKey: process.env.OPENAI_API_KEY,
  textModel: process.env.OPENAI_TEXT_MODEL,
  ttsModel: process.env.OPENAI_TTS_MODEL,
  ttsVoice: process.env.OPENAI_TTS_VOICE,
});

http.createServer(createHandler({ openAIService })).listen(port, () => {
  console.log(`Guolinguo API ativa na porta ${port}.`);
});
