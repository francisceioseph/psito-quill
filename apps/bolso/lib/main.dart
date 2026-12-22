import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/library.dart';
import 'src/phone.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const phone = AndroidPhone();
  final library = Library(phone, await phone.filesDir());
  library.load();
  runApp(BolsoApp(library: library));
}
