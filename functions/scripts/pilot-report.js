import { readFile } from 'node:fs/promises';
import { pilotMetrics } from '../src/metrics.js';
let users;
if (process.argv[2] === '--firebase' && process.argv[3]) {
  const { initializeApp, applicationDefault } = await import('firebase-admin/app');
  const { getFirestore } = await import('firebase-admin/firestore');
  const { getAuth } = await import('firebase-admin/auth');
  initializeApp({ credential: applicationDefault(), projectId: process.argv[3] });
  const db = getFirestore(); users = [];
  let pageToken;
  do {
    const page = await getAuth().listUsers(1000, pageToken);
    for (const user of page.users) {
      const docs = await Promise.all(['events', 'plans', 'completions'].map(c => db.collection(`users/${user.uid}/${c}`).get()));
      users.push({ registeredAt: user.metadata.creationTime, events: docs[0].docs.map(d => d.data()),
        plans: docs[1].docs.map(d => d.data()), completions: docs[2].docs.map(d => d.data()) });
    }
    pageToken = page.pageToken;
  } while (pageToken);
} else if (process.argv[2]) {
  users = JSON.parse(await readFile(process.argv[2], 'utf8'));
} else { throw new Error('Use: node scripts/pilot-report.js data.json OR --firebase PROJECT_ID (read-only)'); }
console.log(JSON.stringify(pilotMetrics(users), null, 2));
