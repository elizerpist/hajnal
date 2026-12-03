import 'package:url_launcher/url_launcher.dart';

Future<void> openExternalLink(String value) async {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !['http', 'https'].contains(uri.scheme) ||
      !uri.hasAuthority) {
    throw const FormatException('Érvénytelen link');
  }
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    throw StateError('A link nem nyitható meg');
  }
}
