import { FieldValue, Timestamp } from 'firebase-admin/firestore';
import { fingerprint, quotaDecision } from './core.js';

export async function reserveQuota(db, uid, input, now = Date.now()) {
  const day = new Date(now).toISOString().slice(0, 10);
  const hash = fingerprint(input);
  const usageRef = db.doc(`users/${uid}/aiUsage/${day}`);
  const requestRef = db.doc(`users/${uid}/aiRequests/${input.requestId}`);
  const globalRef = db.doc(`aiGlobalUsage/${day}`);
  const decision = await db.runTransaction(async tx => {
    const [usage, previous, global] = await Promise.all([tx.get(usageRef), tx.get(requestRef), tx.get(globalRef)]);
    const next = quotaDecision({ count: usage.data()?.count, globalCount: global.data()?.count, existing: previous.data(), hash });
    if (next.cached) return next;
    tx.set(usageRef, { count: (usage.data()?.count ?? 0) + 1, updatedAt: FieldValue.serverTimestamp() });
    tx.set(globalRef, { count: (global.data()?.count ?? 0) + 1, updatedAt: FieldValue.serverTimestamp() });
    tx.create(requestRef, { hash, status: 'pending', createdAt: FieldValue.serverTimestamp(), expiresAt: Timestamp.fromMillis(now + 7 * 86400000) });
    return next;
  });
  return { ...decision, requestRef };
}
