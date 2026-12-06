import 'package:flutter/services.dart';

Future<void> copyDiagnosticText(String text) =>
    Clipboard.setData(ClipboardData(text: text));
