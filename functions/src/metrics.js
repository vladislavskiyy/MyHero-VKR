const DAY = 86400000;
const rate = (numerator, denominator) => ({ numerator, denominator, rate: denominator ? numerator / denominator : null });
export function pilotMetrics(users, asOf = Date.now()) {
  const meaningful = new Set(['task_created', 'task_edited', 'plan_confirmed', 'plan_adjusted', 'task_completed', 'manual_steps_added', 'ai_steps_accepted']);
  const retention = n => {
    const mature = users.filter(u => asOf >= Date.parse(u.registeredAt) + (n + 1) * DAY);
    return rate(mature.filter(u => u.events.some(e => meaningful.has(e.name) && Date.parse(e.at) >= Date.parse(u.registeredAt) + n * DAY
      && Date.parse(e.at) < Date.parse(u.registeredAt) + (n + 1) * DAY)).length, mature.length);
  };
  const maturedActivation = users.filter(u => asOf >= Date.parse(u.registeredAt) + DAY);
  const activated = maturedActivation.filter(u => {
    const events = u.events.filter(e => Date.parse(e.at) >= Date.parse(u.registeredAt) && Date.parse(e.at) < Date.parse(u.registeredAt) + DAY);
    return events.filter(e => e.name === 'task_created').length >= 3 && events.some(e => e.name === 'plan_confirmed') && events.some(e => e.name === 'task_completed');
  });
  let scheduled = 0, completed = 0, episodes = 0, recovered = 0;
  const planning = [];
  let aiResults = 0, aiAccepted = 0;
  for (const user of users) {
    for (const plan of user.plans) {
      // Finalized calendar days only; unfinished days would bias completion downwards.
      if (Date.parse(`${plan.date}T00:00:00Z`) + DAY > asOf) continue;
      const baseline = new Set(plan.originalTaskIds);
      scheduled += baseline.size;
      completed += new Set(user.completions.filter(c => c.active && c.day === plan.date && baseline.has(c.taskId)).map(c => c.taskId)).size;
    }
    const offers = new Map();
    for (const e of [...user.events].sort((a, b) => Date.parse(a.at) - Date.parse(b.at))) {
      if (e.name === 'plan_confirmed' && e.values?.time_to_plan_ms >= 0) planning.push(e.values.time_to_plan_ms);
      if (e.name === 'ai_result_received') aiResults++;
      if (e.name === 'ai_steps_accepted') aiAccepted++;
      if (e.name === 'recovery_offered' && !offers.has(e.day)) offers.set(e.day, e);
    }
    for (const e of offers.values()) {
      const at = Date.parse(e.at);
      if (at + 2 * DAY > asOf) continue;
      episodes++;
      if (user.events.some(c => c.name === 'task_completed' && Date.parse(c.at) >= at && Date.parse(c.at) <= at + 2 * DAY)) recovered++;
    }
  }
  planning.sort((a, b) => a - b);
  const middle = Math.floor(planning.length / 2);
  return { users: users.length, activation: rate(activated.length, maturedActivation.length), d7: retention(7), d30: retention(30),
    completion: rate(completed, scheduled), recovery: rate(recovered, episodes), aiAcceptance: rate(aiAccepted, aiResults),
    timeToPlan: { samples: planning.length, medianMs: planning.length ? (planning.length % 2 ? planning[middle] : (planning[middle - 1] + planning[middle]) / 2) : null } };
}
