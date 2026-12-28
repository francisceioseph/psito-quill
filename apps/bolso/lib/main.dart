import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/library.dart';
import 'src/phone.dart';
import 'src/sync.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const phone = AndroidPhone();
  final root = await phone.filesDir();
  final library = Library(phone, root)..load();
  runApp(
    BolsoApp(
      phone: phone,
      library: library,
      sync: PhoneSync(phone, library, root),
    ),
  );
}
