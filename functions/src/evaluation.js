export function summarizeEvaluation(rows) {
  const valid = rows.filter(r => r.valid);
  const times = rows.map(r => r.durationMs).sort((a, b) => a - b);
  const labelled = rows.filter(r => typeof r.useful === 'boolean');
  const usefulRate = labelled.length === rows.length ? rows.filter(r => r.useful).length / rows.length : null;
  const costsKnown = rows.every(r => typeof r.costRub === 'number');
  const costPerSuccessRub = costsKnown && valid.length ? rows.reduce((s, r) => s + r.costRub, 0) / valid.length : null;
  const p95Ms = times[Math.max(0, Math.ceil(times.length * .95) - 1)] ?? null;
  return { samples: rows.length, labelled: labelled.length, validRate: rows.length ? valid.length / rows.length : 0,
    usefulRate, p95Ms, costPerSuccessRub,
    passed: rows.length >= 30 && usefulRate !== null && usefulRate >= .8 && valid.length / rows.length >= .95 && p95Ms <= 20000 && costsKnown };
}
export function selectProvider(reports) {
  return reports.filter(r => r.summary.passed).sort((a, b) => a.summary.costPerSuccessRub - b.summary.costPerSuccessRub
    || b.summary.usefulRate - a.summary.usefulRate || a.provider.localeCompare(b.provider))[0]?.provider ?? null;
}
