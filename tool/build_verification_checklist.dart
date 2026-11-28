// Regenerates tool/verification_checklist.md from the guide JSON.
//
//   dart run tool/build_verification_checklist.dart
import 'dart:io';

import 'package:inbox_reset/deletion/deletion_guide.dart';
import 'package:inbox_reset/deletion/public_suffix_list.dart';
import 'package:inbox_reset/deletion/verification_checklist.dart';

void main() {
  final catalog = DeletionGuideCatalog.fromJsonString(
    File('assets/guides/deletion-guides.json').readAsStringSync(),
    PublicSuffixList.parse(
      File('assets/psl/public_suffix_list.dat').readAsStringSync(),
    ),
  );
  File('tool/verification_checklist.md')
      .writeAsStringSync(buildVerificationChecklist(catalog));
  stdout.writeln(
    'Wrote tool/verification_checklist.md (${catalog.guides.length} entries).',
  );
}
