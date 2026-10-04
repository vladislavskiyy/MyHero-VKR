import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { defineSecret, defineString } from 'firebase-functions/params';
import { logger } from 'firebase-functions';
import { ServiceError, validateRequest } from './core.js';
import { createProvider } from './providers.js';
import { reserveQuota } from './quota.js';
initializeApp();
const db = getFirestore();
const apiKey = defineSecret('AI_API_KEY');
const provider = defineString('AI_PROVIDER', { default: 'disabled' });
const model = defineString('AI_MODEL', { default: 'unconfigured' });
const scope = defineString('GIGACHAT_SCOPE', { default: 'GIGACHAT_API_PERS' });
export const decomposeTask = onCall({ region: 'europe-west1', secrets: [apiKey], timeoutSeconds: 30,
  // CallableOptions requires a boolean, not a BooleanParam object. Attestation
  // is mandatory in deployed functions; only the local emulator bypasses it.
  memory: '256MiB', maxInstances: 3, enforceAppCheck: process.env.FUNCTIONS_EMULATOR !== 'true' }, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first');
  let input;
  try { input = validateRequest(request.data); } catch (error) { throw new HttpsError(error.code, error.message); }
  if (!['yandex', 'gigachat'].includes(provider.value()) || !model.value() || model.value() === 'unconfigured') throw new HttpsError('failed-precondition', 'AI provider has not passed evaluation');
  const uid = request.auth.uid;
  try {
    const reservation = await reserveQuota(db, uid, input);
    if (reservation.cached) return reservation.cached;
    const requestRef = reservation.requestRef;
    try {
      const started = performance.now();
      const output = await createProvider({ provider: provider.value(), model: model.value(), apiKey: apiKey.value(), scope: scope.value() }).decompose(input);
      const result = { steps: output.steps };
      await requestRef.update({ status: 'complete', result });
      logger.info('ai_request', { provider: provider.value(), durationMs: Math.round(performance.now() - started), inputTokens: output.usage.prompt_tokens ?? 0,
        outputTokens: output.usage.completion_tokens ?? 0, success: true });
      return result;
    } catch (error) {
      await requestRef.update({ status: 'failed' });
      logger.warn('ai_request', { provider: provider.value(), success: false });
      if (error instanceof ServiceError) throw error;
      throw new ServiceError('unavailable', 'AI service unavailable; add steps manually');
    }
  } catch (error) {
    if (error instanceof ServiceError) throw new HttpsError(error.code, error.message);
    throw new HttpsError('unavailable', 'AI service unavailable');
  }
});
