import test from 'node:test';
import assert from 'node:assert/strict';
import { validateRequest, validateSteps, parseSteps, quotaDecision, fingerprint } from '../src/core.js';
import { createProvider } from '../src/providers.js';
const input = { text: 'Подготовить доклад', clarification: '', requestId: '12345678-1234-1234-1234-123456789012' };
const valid = { steps: [{ title: 'Выписать три тезиса', minutes: 5 }] };

test('input rejects blank, overlong and unsafe request identifiers', () => {
  for (const change of [{ text: '' }, { text: 'x'.repeat(201) }, { clarification: 1 }, { requestId: '../secret' }]) {
    assert.throws(() => validateRequest({ ...input, ...change }), { code: 'invalid-argument' });
  }
  assert.deepEqual(validateRequest(input), input);
});
test('AI schema rejects malformed, duplicate and non-actionable first steps', () => {
  for (const value of [{}, { steps: [] }, { steps: [{ title: 'a', minutes: 30 }] },
    { steps: [{ title: '', minutes: 5 }] }, { steps: [{ title: 'a', minutes: 5 }, { title: 'A', minutes: 10 }] }]) {
    assert.throws(() => validateSteps(value), { code: 'data-loss' });
  }
  assert.throws(() => parseSteps('```json {} ```'), { code: 'data-loss' });
  assert.deepEqual(parseSteps(JSON.stringify(valid)), valid);
});
test('daily quota allows five reservations and blocks sixth', () => {
  for (let count = 0; count < 5; count++) assert.equal(quotaDecision({ count }).reserve, true);
  assert.throws(() => quotaDecision({ count: 5 }), { code: 'resource-exhausted' });
  assert.throws(() => quotaDecision({ globalCount: 250 }), { code: 'resource-exhausted' });
});
test('replay returns saved output without consuming quota; altered replay fails', () => {
  const hash = fingerprint(input);
  const existing = { status: 'complete', hash, result: valid };
  assert.deepEqual(quotaDecision({ count: 5, hash, existing }).cached, valid);
  assert.throws(() => quotaDecision({ hash: 'different', existing }), { code: 'already-exists' });
  assert.throws(() => quotaDecision({ hash, existing: { hash, status: 'pending' } }), { code: 'aborted' });
});
test('disabled AI makes no external request', async () => {
  const provider = createProvider({ provider: 'disabled' }, () => assert.fail('Unexpected request'));
  await assert.rejects(provider.decompose(input), { code: 'failed-precondition' });
});
test('Yandex adapter sends schema and only the selected task', async () => {
  const provider = createProvider({ provider: 'yandex', apiKey: 'test', model: 'test-model' }, async (url, options) => {
    assert.equal(url, 'https://ai.api.cloud.yandex.net/v1/chat/completions');
    const body = JSON.parse(options.body);
    assert.equal(body.response_format.type, 'json_schema');
    assert.deepEqual(JSON.parse(body.messages[1].content), { task: input.text, context: '' });
    assert.ok(options.signal);
    return { ok: true, json: async () => ({ choices: [{ message: { content: JSON.stringify(valid) } }], usage: { prompt_tokens: 50 } }) };
  });
  assert.deepEqual((await provider.decompose(input)).steps, valid.steps);
});
test('GigaChat adapter exchanges credentials without disabling TLS verification', async () => {
  const requests = [];
  const provider = createProvider({ provider: 'gigachat', apiKey: 'test', model: 'GigaChat' }, async (url, options) => {
    requests.push(url);
    if (requests.length === 1) return { ok: true, json: async () => ({ access_token: 'token' }) };
    assert.equal(options.headers.Authorization, 'Bearer token');
    return { ok: true, json: async () => ({ choices: [{ message: { content: JSON.stringify(valid) } }] }) };
  });
  await provider.decompose(input);
  assert.deepEqual(requests, ['https://ngw.devices.sberbank.ru:9443/api/v2/oauth', 'https://api.giga.chat/v1/chat/completions']);
});
test('provider errors and malformed output do not become fake steps', async () => {
  await assert.rejects(createProvider({ provider: 'yandex', apiKey: 'x', model: 'x' }, async () => ({ ok: false })).decompose(input), { code: 'unavailable' });
  await assert.rejects(createProvider({ provider: 'yandex', apiKey: 'x', model: 'x' }, async () => ({ ok: true, json: async () => ({ choices: [] }) })).decompose(input), { code: 'data-loss' });
});
