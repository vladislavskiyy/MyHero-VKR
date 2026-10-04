import { readFile, writeFile } from 'node:fs/promises';
import { randomUUID } from 'node:crypto';
import { createProvider } from '../src/providers.js';
import { summarizeEvaluation, selectProvider } from '../src/evaluation.js';

const args = process.argv.slice(2);
if (args[0] === 'report') {
  const reports = [];
  for (const filename of args.slice(1)) {
    const data = JSON.parse(await readFile(filename, 'utf8'));
    reports.push({ provider: data.provider, model: data.model, summary: summarizeEvaluation(data.rows) });
  }
  console.log(JSON.stringify({ reports, selectedProvider: selectProvider(reports) }, null, 2));
} else if (args[0] === 'run' && ['yandex', 'gigachat'].includes(args[1]) && args[2]) {
  const providerName = args[1];
  const apiKey = process.env.AI_API_KEY;
  const model = process.env.AI_MODEL;
  if (!apiKey || !model) throw new Error('Set AI_API_KEY and AI_MODEL in the process environment. Never put keys in arguments.');
  const tasks = JSON.parse(await readFile(new URL('../evaluation/tasks.json', import.meta.url), 'utf8'));
  const provider = createProvider({ provider: providerName, apiKey, model, scope: process.env.GIGACHAT_SCOPE });
  const rows = [];
  for (const task of tasks) {
    const started = performance.now();
    let row;
    try {
      const output = await provider.decompose({ ...task, requestId: randomUUID() });
      const rateIn = Number(process.env.INPUT_RUB_PER_MILLION);
      const rateOut = Number(process.env.OUTPUT_RUB_PER_MILLION);
      const costRub = Number.isFinite(rateIn) && Number.isFinite(rateOut) && output.usage.prompt_tokens != null && output.usage.completion_tokens != null
        ? (output.usage.prompt_tokens * rateIn + output.usage.completion_tokens * rateOut) / 1e6 : null;
      row = { id: task.id, valid: true, steps: output.steps, useful: null, notes: '', usage: output.usage, costRub };
    } catch (error) { row = { id: task.id, valid: false, useful: false, errorCode: error.code ?? 'unavailable', costRub: null }; }
    rows.push({ ...row, durationMs: Math.round(performance.now() - started) });
    await writeFile(args[2], JSON.stringify({ provider: providerName, model, ranAt: new Date().toISOString(), rows }, null, 2));
    console.log(`${task.id}: ${row.valid ? 'valid; needs human review' : 'failed'}`);
  }
} else {
  console.log('Run: node scripts/evaluate.js run yandex|gigachat evaluation/results-provider.json\nReport after grading: node scripts/evaluate.js report evaluation/results-yandex.json evaluation/results-gigachat.json');
  process.exitCode = 1;
}
