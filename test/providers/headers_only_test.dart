// Plain test(): scans the app source. The app reads headers only.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no app code fetches message bodies', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      final source = entity.readAsStringSync();
      for (final pattern in <String>[
        'BODY.PEEK[TEXT]',
        'BODY[TEXT]',
        'BODY.PEEK[]',
        'BODY[]',
        'RFC822',
        'fetchMessageBody',
      ]) {
        if (source.contains(pattern)) {
          offenders.add('${entity.path}: $pattern');
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
