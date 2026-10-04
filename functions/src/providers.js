import { randomUUID } from 'node:crypto';
import { messagesFor, parseSteps, ServiceError, stepSchema } from './core.js';
async function jsonRequest(url, options, fetcher) {
  const response = await fetcher(url, options);
  if (!response.ok) throw new ServiceError('unavailable', 'AI provider unavailable');
  return response.json();
}
export function createProvider(config, fetcher = fetch) {
  return { async decompose(input) {
    const signal = AbortSignal.timeout(20000);
    let url, headers, body;
    const common = { messages: messagesFor(input), temperature: 0.2, max_tokens: 1800, stream: false };
    if (config.provider === 'yandex') {
      if (!config.apiKey || !config.model) throw new ServiceError('failed-precondition', 'AI is not configured');
      url = 'https://ai.api.cloud.yandex.net/v1/chat/completions';
      headers = { Authorization: `Bearer ${config.apiKey}`, 'Content-Type': 'application/json', 'x-data-logging-enabled': 'false' };
      body = { ...common, model: config.model, response_format: { type: 'json_schema', json_schema: { name: 'microsteps', schema: stepSchema } } };
    } else if (config.provider === 'gigachat') {
      if (!config.apiKey || !config.model) throw new ServiceError('failed-precondition', 'AI is not configured');
      const auth = await jsonRequest('https://ngw.devices.sberbank.ru:9443/api/v2/oauth', {
        method: 'POST', signal, headers: { Authorization: `Basic ${config.apiKey}`, RqUID: randomUUID(), 'Content-Type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({ scope: config.scope || 'GIGACHAT_API_PERS' }).toString(),
      }, fetcher);
      if (typeof auth.access_token !== 'string') throw new ServiceError('unavailable', 'AI authorization failed');
      url = 'https://api.giga.chat/v1/chat/completions';
      headers = { Authorization: `Bearer ${auth.access_token}`, 'Content-Type': 'application/json' };
      body = { ...common, model: config.model };
    } else { throw new ServiceError('failed-precondition', 'AI provider has not passed evaluation'); }
    const started = performance.now();
    const response = await jsonRequest(url, { method: 'POST', headers, body: JSON.stringify(body), signal }, fetcher);
    const result = parseSteps(response.choices?.[0]?.message?.content);
    return { ...result, usage: response.usage ?? {}, durationMs: Math.round(performance.now() - started) };
  } };
}
