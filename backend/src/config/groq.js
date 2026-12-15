import Groq from 'groq-sdk';
import { env } from './env.js';

let groqClient = null;

export function isGroqConfigured() {
  return Boolean(env.GROQ_API_KEY && env.GROQ_MODEL);
}

export function getGroqClient() {
  if (!isGroqConfigured()) {
    return null;
  }
  if (!groqClient) {
    groqClient = new Groq({
      apiKey: env.GROQ_API_KEY,
      timeout: env.AI_REQUEST_TIMEOUT_MS,
      maxRetries: 1,
    });
  }
  return groqClient;
}
