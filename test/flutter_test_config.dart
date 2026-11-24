import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Upper bound for any single test. A hang fails fast instead of waiting for
/// flutter_test's 10-minute default.
const Duration perTestTimeout = Duration(seconds: 30);

/// Applied automatically by `flutter test` to every file under `test/`.
///
/// `testWidgets` ignores `--timeout` and `dart_test.yaml`; it reads
/// [AutomatedTestWidgetsFlutterBinding.defaultTestTimeout], so it is set here.
/// Plain `test()` cases are covered by the timeout in `dart_test.yaml`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  if (binding is AutomatedTestWidgetsFlutterBinding) {
    binding.defaultTestTimeout = const Timeout(perTestTimeout);
  }
  await testMain();
}
