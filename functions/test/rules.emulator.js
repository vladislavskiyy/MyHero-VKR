import { readFile } from 'node:fs/promises';
import { after, before, test } from 'node:test';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc } from 'firebase/firestore';
let env;
before(async () => {
  env = await initializeTestEnvironment({ projectId: 'demo-myhero', firestore: {
    rules: await readFile(new URL('../../firestore.rules', import.meta.url), 'utf8'), host: '127.0.0.1', port: 8080,
  } });
});
after(async () => { await env?.cleanup(); });
const task = { id: 'task', title: 'Учебная задача', priority: 1, minutes: 25 };
test('owner can write, strangers and anonymous users cannot read or write', async () => {
  const alice = env.authenticatedContext('alice').firestore();
  const bob = env.authenticatedContext('bob').firestore();
  await assertSucceeds(setDoc(doc(alice, 'users/alice/tasks/task'), task));
  await assertSucceeds(getDoc(doc(alice, 'users/alice/tasks/task')));
  await assertFails(getDoc(doc(bob, 'users/alice/tasks/task')));
  await assertFails(setDoc(doc(bob, 'users/alice/tasks/task'), task));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), 'users/alice/tasks/task')));
});
test('quota and cached AI results are inaccessible to clients', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(db, 'users/alice/aiUsage/2026-10-02'), { count: 0 }));
  await assertFails(getDoc(doc(db, 'users/alice/aiRequests/request')));
  await assertFails(setDoc(doc(db, 'aiGlobalUsage/2026-10-02'), { count: 0 }));
});
test('original plan denominator cannot be rewritten', async () => {
  const db = env.authenticatedContext('alice').firestore();
  const ref = doc(db, 'users/alice/plans/2026-10-02');
  await assertSucceeds(setDoc(ref, { date: '2026-10-02', blocks: [], originalTaskIds: ['task'] }));
  await assertFails(updateDoc(ref, { originalTaskIds: [] }));
  await assertSucceeds(updateDoc(ref, { blocks: [] }));
});
test('telemetry rejects user text and unknown events', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(db, 'users/alice/events/text'), { name: 'task_created', values: { title: 'private task' } }));
  await assertFails(setDoc(doc(db, 'users/alice/events/unknown'), { name: 'unknown', values: {} }));
  await assertSucceeds(setDoc(doc(db, 'users/alice/events/valid'), { name: 'task_created', values: { category: 'Личное' } }));
});
