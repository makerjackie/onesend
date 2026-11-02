import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import vm from 'node:vm';

function bridge() {
  const sent = [];
  const window = { OneSendCimbar: { sendFile: file => sent.push(file) } };
  vm.runInNewContext(readFileSync(new URL('../assets/cimbar/onesend_cimbar_native_file.js', import.meta.url), 'utf8'), { window, File, Uint8Array, atob });
  return { api: window.OneSendCimbarNativeFile, sent };
}

test('native picker transports a real bundled video byte for byte', async () => {
  const bytes = readFileSync(new URL('../assets/demo/onesend-optical-test.mp4', import.meta.url));
  const { api, sent } = bridge();
  const name = '测试 "video".mp4';
  api.begin(name, bytes.length);
  for (let i = 0; i < bytes.length; i += 701) api.append(bytes.subarray(i, i + 701).toString('base64'));
  api.finish();
  assert.equal(sent.length, 1);
  assert.equal(sent[0].name, name);
  assert.deepEqual(Buffer.from(await sent[0].arrayBuffer()), bytes);
});

test('empty files work; missing or oversized chunks cannot reach the encoder', () => {
  const { api, sent } = bridge();
  api.begin('empty.bin', 0);
  api.finish();
  assert.equal(sent[0].size, 0);
  api.begin('partial.bin', 2);
  api.append('AA==');
  assert.throws(() => api.finish(), /incomplete/);
  api.begin('overflow.bin', 0);
  assert.throws(() => api.append('AA=='), /exceeds/);
  assert.throws(() => api.begin('huge.bin', 33 * 1024 * 1024 + 1), /size/);
  assert.equal(sent.length, 1);
});

test('cancel clears a partial document and permits selecting another', () => {
  const { api, sent } = bridge();
  api.begin('cancel.bin', 2);
  api.cancel();
  assert.throws(() => api.finish(), /incomplete/);
  api.begin('retry.bin', 1);
  api.append('AQ==');
  api.finish();
  assert.equal(sent[0].name, 'retry.bin');
});
