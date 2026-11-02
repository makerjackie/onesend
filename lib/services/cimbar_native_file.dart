import 'dart:convert';

import 'package:file_selector/file_selector.dart';

/// Pass an existing document into the encoder without WKWebView's capture UI.
/// iOS's HTML file picker offers video recording, which requests a microphone.
Future<void> uploadCimbarNativeFile(
  XFile file,
  Future<void> Function(String) runJavaScript, {
  required int maxBytes,
}) async {
  final size = await file.length();
  if (size > maxBytes) throw RangeError.range(size, 0, maxBytes);
  await runJavaScript(
    'OneSendCimbarNativeFile.begin(${jsonEncode(file.name)},$size);',
  );
  try {
    var offset = 0;
    const chunkBytes = 64 * 1024;
    while (offset < size) {
      final end = (offset + chunkBytes).clamp(0, size);
      final bytes = <int>[];
      await for (final chunk in file.openRead(offset, end)) {
        bytes.addAll(chunk);
      }
      if (bytes.length != end - offset) {
        throw const FormatException('Selected file changed while reading');
      }
      await runJavaScript(
        'OneSendCimbarNativeFile.append(${jsonEncode(base64Encode(bytes))});',
      );
      offset = end;
    }
    await runJavaScript('OneSendCimbarNativeFile.finish();');
  } catch (_) {
    try {
      await runJavaScript('OneSendCimbarNativeFile.cancel();');
    } catch (_) {
      // The page may already have been disposed. Preserve the original error.
    }
    rethrow;
  }
}
