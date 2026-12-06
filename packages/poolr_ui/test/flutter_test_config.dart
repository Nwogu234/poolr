import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_ui/testing.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  await loadPoolrFonts();
  await testMain();
}
