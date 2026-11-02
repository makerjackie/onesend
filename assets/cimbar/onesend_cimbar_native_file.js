/* OneSend native document picker bridge. SPDX-License-Identifier: MIT */
(function (global) {
  'use strict';
  const maxBytes = 33 * 1024 * 1024;
  let pending = null;
  global.OneSendCimbarNativeFile = {
    begin(name, size) {
      pending = null;
      if (!Number.isSafeInteger(size) || size < 0 || size > maxBytes) {
        throw new RangeError('Invalid selected document size');
      }
      pending = { name: String(name), size, received: 0, chunks: [] };
    },
    append(encoded) {
      if (!pending) throw new Error('No selected document');
      const raw = atob(encoded);
      if (pending.received + raw.length > pending.size) {
        pending = null;
        throw new RangeError('Selected document exceeds declared size');
      }
      const bytes = Uint8Array.from(raw, c => c.charCodeAt(0));
      pending.chunks.push(bytes);
      pending.received += bytes.length;
    },
    finish() {
      const file = pending;
      pending = null;
      if (!file || file.received !== file.size) {
        throw new Error('Selected document is incomplete');
      }
      global.OneSendCimbar.sendFile(new File(file.chunks, file.name, {
        type: 'application/octet-stream',
      }));
    },
    cancel() { pending = null; },
  };
})(window);
