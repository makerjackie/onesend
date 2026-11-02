import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onesend/services/cimbar_native_file.dart';

void main() {
  test(
    'native documents preserve binary bytes across bounded bridge chunks',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'onesend-picker-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final bytes = Uint8List.fromList(List.generate(140000, (i) => i % 256));
      final file = File('${directory.path}/报告 "video".mp4');
      await file.writeAsBytes(bytes);
      final scripts = <String>[];
      await uploadCimbarNativeFile(XFile(file.path), (script) async {
        scripts.add(script);
      }, maxBytes: 33 * 1024 * 1024);
      expect(scripts.first, contains(jsonEncode('报告 "video".mp4')));
      final restored = <int>[];
      for (final script in scripts.where((s) => s.contains('.append('))) {
        final encoded =
            jsonDecode(
                  script.substring(script.indexOf('(') + 1, script.length - 2),
                )
                as String;
        final chunk = base64Decode(encoded);
        expect(chunk.length, lessThanOrEqualTo(64 * 1024));
        restored.addAll(chunk);
      }
      expect(restored, orderedEquals(bytes));
      expect(scripts.last, 'OneSendCimbarNativeFile.finish();');
    },
  );

  test('oversized documents never enter the WebView', () async {
    final scripts = <String>[];
    await expectLater(
      uploadCimbarNativeFile(XFile.fromData(Uint8List(10)), (script) async {
        scripts.add(script);
      }, maxBytes: 9),
      throwsRangeError,
    );
    expect(scripts, isEmpty);
  });

  test('a bridge failure releases the partially uploaded document', () async {
    final scripts = <String>[];
    await expectLater(
      uploadCimbarNativeFile(XFile.fromData(Uint8List(10)), (script) async {
        scripts.add(script);
        if (script.contains('.append(')) throw StateError('page closed');
      }, maxBytes: 10),
      throwsStateError,
    );
    expect(scripts.last, 'OneSendCimbarNativeFile.cancel();');
  });
}
