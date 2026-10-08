import assert from 'node:assert/strict';
import { mkdir } from 'node:fs/promises';
const { chromium } = await import(process.env.PLAYWRIGHT_MODULE ?? 'playwright');
const browser = await chromium.launch({ channel: 'chrome', headless: true });
const context = await browser.newContext({ viewport: { width: 414, height: 920 }, timezoneId: 'Europe/Moscow' });
const page = await context.newPage();
const errors = [];
page.on('pageerror', error => errors.push(error.message));
await page.clock.setFixedTime(new Date('2026-10-03T09:00:00+03:00'));
try {
  await page.goto(process.env.DEMO_URL ?? 'http://127.0.0.1:4173');
  await page.locator('flt-semantics-placeholder').waitFor();
  await page.locator('flt-semantics-placeholder').dispatchEvent('click');
  await page.getByRole('textbox').first().click();
  // Flutter activates its text-editing channel on the following semantics frame.
  // Wait for the input configuration, not just DOM focus, before sending text.
  await page.locator('input[placeholder="Что нужно сделать?"]').waitFor();
  await page.keyboard.insertText('Подготовить доклад');
  await page.keyboard.press('Enter');
  await page.getByRole('tab', { name: 'Входящие', exact: true }).click();
  await page.getByRole('button', { name: /^Подготовить доклад/ }).waitFor();
  await page.getByRole('tab', { name: 'Сегодня', exact: true }).click();
  await page.getByRole('button', { name: 'Собрать план', exact: true }).click();
  await page.getByRole('button', { name: 'Продолжить к плану', exact: true }).click();
  await page.getByRole('button', { name: 'Подтвердить план', exact: true }).click();
  await page.getByRole('checkbox').first().click();
  await page.locator('[role="checkbox"][aria-checked="true"]').waitFor();
  await page.getByRole('tab', { name: 'Прогресс', exact: true }).click();
  await page.locator('[aria-label*="10 XP"]').first().waitFor();
  await mkdir('.tools/screenshots', { recursive: true });
  await page.screenshot({ path: '.tools/screenshots/progress.png' });
  await page.reload();
  await page.locator('flt-semantics-placeholder').waitFor();
  await page.locator('flt-semantics-placeholder').dispatchEvent('click');
  await page.getByRole('tab', { name: 'Прогресс', exact: true }).click();
  await page.locator('[aria-label*="10 XP"]').first().waitFor();
  await page.getByRole('tab', { name: 'Сегодня', exact: true }).click();
  await page.getByRole('checkbox').first().waitFor();
  await page.mouse.move(0, 0);
  await page.screenshot({ path: '.tools/screenshots/today.png' });
  await page.getByRole('checkbox').first().click();
  await page.locator('[role="checkbox"][aria-checked="false"]').waitFor();
  await page.getByRole('tab', { name: 'Прогресс', exact: true }).click();
  await page.locator('[aria-label*="0 XP · 100"]').first().waitFor();
  assert.deepEqual(errors, []);
  console.log('Browser flow passed: capture → plan → completion → persistent XP → undo. No browser errors.');
} catch (error) {
  await mkdir('.tools/screenshots', { recursive: true });
  await page.screenshot({ path: '.tools/screenshots/failure.png' });
  console.error(await page.locator('body').ariaSnapshot());
  throw error;
} finally { await browser.close(); }

