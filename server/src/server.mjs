import http from "node:http";

import { createHandler } from "./app.mjs";
import { GroqService } from "./groq_service.mjs";

const port = Number.parseInt(process.env.PORT ?? "8787", 10);
const groqService = new GroqService({
  apiKey: process.env.GROQ_API_KEY,
  textModel: process.env.GROQ_TEXT_MODEL,
  ttsModel: process.env.GROQ_TTS_MODEL,
  ttsVoice: process.env.GROQ_TTS_VOICE,
});

http.createServer(createHandler({ groqService })).listen(port, () => {
  console.log(`Guolinguo API ativa na porta ${port}.`);
});
