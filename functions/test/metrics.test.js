import test from 'node:test';
import assert from 'node:assert/strict';
import { pilotMetrics } from '../src/metrics.js';
import { summarizeEvaluation, selectProvider } from '../src/evaluation.js';
test('retention excludes immature cohorts and includes meaningful activity only', () => {
  const users = [{ registeredAt: '2026-10-01T00:00:00Z', events: [{ name: 'task_completed', at: '2026-10-08T12:00:00Z' }], plans: [], completions: [] },
    { registeredAt: '2026-10-08T00:00:00Z', events: [], plans: [], completions: [] }];
  const report = pilotMetrics(users, Date.parse('2026-10-10T00:00:00Z'));
  assert.deepEqual(report.d7, { numerator: 1, denominator: 1, rate: 1 });
  assert.equal(report.d30.denominator, 0);
});
test('completion retains original denominator and deduplicates rewards', () => {
  const user = { registeredAt: '2026-10-01T00:00:00Z', events: [], plans: [{ date: '2026-10-02', originalTaskIds: ['a', 'b'] }],
    completions: [{ taskId: 'a', day: '2026-10-02', active: true }, { taskId: 'a', day: '2026-10-02', active: true }, { taskId: 'c', day: '2026-10-02', active: true }] };
  assert.equal(pilotMetrics([user], Date.parse('2026-10-04')).completion.rate, .5);
});
test('recovery excludes immature episodes and deduplicates offers on a day', () => {
  const offer = { name: 'recovery_offered', at: '2026-10-02T09:00:00Z', day: '2026-10-02' };
  const user = { registeredAt: '2026-10-01', plans: [], completions: [], events: [offer, offer, { name: 'task_completed', at: '2026-10-03T09:00:00Z' }] };
  assert.equal(pilotMetrics([user], Date.parse('2026-10-03')).recovery.denominator, 0);
  assert.deepEqual(pilotMetrics([user], Date.parse('2026-10-05')).recovery, { numerator: 1, denominator: 1, rate: 1 });
});
test('evaluation cannot pass without human grading and measured cost', () => {
  const rows = Array.from({ length: 30 }, () => ({ valid: true, durationMs: 1000, useful: null, costRub: .2 }));
  assert.equal(summarizeEvaluation(rows).passed, false);
  const report = summarizeEvaluation(rows.map(r => ({ ...r, useful: true })));
  assert.equal(report.passed, true);
  assert.equal(selectProvider([{ provider: 'a', summary: report }, { provider: 'b', summary: { ...report, costPerSuccessRub: .1 } }]), 'b');
});
