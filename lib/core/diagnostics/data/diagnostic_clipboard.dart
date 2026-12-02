import 'package:flutter/services.dart';

Future<void> copyDiagnosticSnapshot(String snapshot) =>
    Clipboard.setData(ClipboardData(text: snapshot));
