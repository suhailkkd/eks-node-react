import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createApp } from './app.js';

async function withServer(fn) {
  const server = createApp().listen(0);
  const { port } = server.address();
  try {
    await fn(`http://127.0.0.1:${port}`);
  } finally {
    server.close();
  }
}

test('GET /healthz returns ok', async () => {
  await withServer(async (base) => {
    const res = await fetch(`${base}/healthz`);
    assert.equal(res.status, 200);
    assert.deepEqual(await res.json(), { status: 'ok' });
  });
});

test('GET /api/info returns pod info', async () => {
  await withServer(async (base) => {
    const body = await (await fetch(`${base}/api/info`)).json();
    assert.ok(body.pod);
    assert.ok(body.node);
  });
});

test('unknown route returns 404', async () => {
  await withServer(async (base) => {
    const res = await fetch(`${base}/nope`);
    assert.equal(res.status, 404);
  });
});
