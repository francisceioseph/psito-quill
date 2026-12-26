import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/app.dart';
import 'src/library.dart';
import 'src/phone.dart';
import 'src/sync.dart';

/// O acerto com o app fechado (D-134): o sistema sobe este motor sem tela, ele
/// acerta uma vez e avisa que acabou.
@pragma('vm:entry-point')
Future<void> backgroundSync() async {
  WidgetsFlutterBinding.ensureInitialized();
  const phone = AndroidPhone();
  try {
    final root = await phone.filesDir();
    final library = Library(phone, root)..load();
    await PhoneSync(phone, library, root).syncInBackground();
  } finally {
    await phone.backgroundDone();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const phone = AndroidPhone();
  final root = await phone.filesDir();
  final library = Library(phone, root)..load();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Gelasio',
      'Tinos',
      'Arimo',
      'Cascadia Mono',
    ], await rootBundle.loadString('assets/fontes/OFL.txt'));
  });
  runApp(
    BolsoApp(
      phone: phone,
      library: library,
      sync: PhoneSync(phone, library, root),
    ),
  );
}
