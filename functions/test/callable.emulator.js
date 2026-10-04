import test from 'node:test';
import assert from 'node:assert/strict';

const endpoint = 'http://127.0.0.1:5001/demo-myhero/europe-west1/decomposeTask';
const input = { text: 'Подготовить доклад', clarification: '', requestId: '12345678-1234-1234-1234-123456789012' };
test('callable rejects anonymous users', async () => {
  const response = await fetch(endpoint, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ data: input }) });
  assert.equal(response.status, 401);
  assert.equal((await response.json()).error.status, 'UNAUTHENTICATED');
});
test('authenticated callable validates input and leaves disabled AI unavailable', async () => {
  const signup = await fetch('http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email: 'pilot@example.test', password: 'test-password-123', returnSecureToken: true }),
  });
  const { idToken } = await signup.json();
  assert.ok(idToken);
  const headers = { 'Content-Type': 'application/json', Authorization: `Bearer ${idToken}` };
  const invalid = await fetch(endpoint, { method: 'POST', headers, body: JSON.stringify({ data: { ...input, text: '' } }) });
  assert.equal((await invalid.json()).error.status, 'INVALID_ARGUMENT');
  const disabled = await fetch(endpoint, { method: 'POST', headers, body: JSON.stringify({ data: input }) });
  assert.equal((await disabled.json()).error.status, 'FAILED_PRECONDITION');
});
