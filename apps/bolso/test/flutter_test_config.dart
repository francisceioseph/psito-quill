import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

/// Os testes leem a interface em português.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .localesTestValue = const [
      Locale('pt', 'BR'),
    ];
  });
  await testMain();
}
