import test, { before, after } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { initializeTestEnvironment } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDocFromServer, disableNetwork, enableNetwork, waitForPendingWrites, getDocFromCache } from 'firebase/firestore';
import { initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { reserveQuota } from '../src/quota.js';
let env, adminApp;
before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-myhero', firestore: {
    rules: await readFile(new URL('../../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080 } });
  adminApp = initializeApp({ projectId: 'demo-myhero' }, 'quota-tests');
});
after(async () => { await env?.cleanup(); if (adminApp) await deleteApp(adminApp); });
test('offline capture is locally visible and synchronizes with another session', async () => {
  const first = env.authenticatedContext('offline-user').firestore();
  const second = env.authenticatedContext('offline-user').firestore();
  await disableNetwork(first);
  const ref = doc(first, 'users/offline-user/tasks/task');
  const write = setDoc(ref, { id: 'task', title: 'Сохранено офлайн', priority: 1, minutes: 25 });
  // Wait for local cache acknowledgement without awaiting the remote write promise.
  let cached;
  for (let i = 0; i < 20; i++) {
    try { cached = await getDocFromCache(ref); if (cached.exists()) break; } catch { /* local write queued */ }
    await new Promise(resolve => setTimeout(resolve, 10));
  }
  assert.equal(cached.data().title, 'Сохранено офлайн');
  await enableNetwork(first); await write; await waitForPendingWrites(first);
  assert.equal((await getDocFromServer(doc(second, ref.path))).data().title, 'Сохранено офлайн');
});
test('same completion id from two clients produces a single record and undo wins last', async () => {
  const first = env.authenticatedContext('completion-user').firestore();
  const second = env.authenticatedContext('completion-user').firestore();
  await setDoc(doc(first, 'users/completion-user/tasks/task'), { id: 'task', title: 'Дело', priority: 1, minutes: 25 });
  const path = 'users/completion-user/completions/task';
  const complete = { taskId: 'task', day: '2026-10-02', at: '2026-10-02T09:00:00Z', active: true, rewarded: true };
  await Promise.all([setDoc(doc(first, path), complete), setDoc(doc(second, path), complete)]);
  const records = await getFirestore(adminApp).collection('users/completion-user/completions').get();
  assert.equal(records.size, 1);
  await setDoc(doc(second, path), { ...complete, active: false });
  assert.equal((await getDocFromServer(doc(first, path))).data().active, false);
});
test('daily AI limit is atomic under concurrent requests', async () => {
  const db = getFirestore(adminApp);
  const requests = Array.from({ length: 8 }, (_, i) => ({ text: 'Доклад', clarification: '', requestId: `concurrent-request-${i}` }));
  const results = await Promise.allSettled(requests.map(input => reserveQuota(db, 'quota-user', input, Date.parse('2026-10-02'))));
  assert.equal(results.filter(r => r.status === 'fulfilled').length, 5);
  const rejectedCodes = results.filter(r => r.status === 'rejected').map(r => r.reason.code);
  assert.ok(rejectedCodes.every(code => code === 'resource-exhausted'), JSON.stringify(rejectedCodes));
  assert.equal((await db.doc('users/quota-user/aiUsage/2026-10-02').get()).data().count, 5);
});
