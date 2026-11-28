// Builds the static guide site from verified guides only.
//
//   dart run tool/build_guide_site.dart [--out site] [--base-url URL]
//
// Unverified guides never produce a page. The output directory is replaced
// only if it was created by this tool (it carries a marker file).
import 'dart:io';

import 'package:inbox_reset/deletion/deletion_guide.dart';
import 'package:inbox_reset/deletion/guide_site_builder.dart';
import 'package:inbox_reset/deletion/public_suffix_list.dart';

const String _marker = '.generated-by-build_guide_site';

void main(List<String> args) {
  var outPath = 'site';
  var baseUrl = 'https://pranjal243.github.io/no-more-spam/';
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--out':
        outPath = args[++i];
      case '--base-url':
        baseUrl = args[++i];
      default:
        stderr.writeln('Unknown argument: ${args[i]}');
        exit(64);
    }
  }
  final base = Uri.parse(baseUrl);
  if (base.scheme != 'https' || base.host.isEmpty) {
    stderr.writeln('--base-url must be an https URL.');
    exit(64);
  }

  final catalog = DeletionGuideCatalog.fromJsonString(
    File('assets/guides/deletion-guides.json').readAsStringSync(),
    PublicSuffixList.parse(
      File('assets/psl/public_suffix_list.dat').readAsStringSync(),
    ),
  );

  final out = Directory(outPath);
  if (out.existsSync()) {
    final ownedByTool = File('${out.path}/$_marker').existsSync();
    if (!ownedByTool && out.listSync().isNotEmpty) {
      stderr.writeln(
        '$outPath exists and was not created by this tool; refusing to '
        'overwrite it.',
      );
      exit(73);
    }
    out.deleteSync(recursive: true);
  }

  final files = buildGuideSite(catalog, baseUrl: base);
  for (final entry in files.entries) {
    File('${out.path}/${entry.key}')
      ..createSync(recursive: true)
      ..writeAsStringSync(entry.value);
  }
  File('${out.path}/$_marker').writeAsStringSync('');
  stdout.writeln(
    'Wrote ${files.length} files to $outPath '
    '(${catalog.verifiedGuides.length} verified of '
    '${catalog.guides.length} guides).',
  );
}
