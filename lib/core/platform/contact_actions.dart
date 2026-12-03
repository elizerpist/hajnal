import 'package:url_launcher/url_launcher.dart';
import '../../features/sponsor/application/contact_actions.dart';

class PlatformContactActions implements ContactActions {
  const PlatformContactActions({this.launcher});
  final Future<bool> Function(Uri uri)? launcher;

  Future<ContactActionResult> _open(String scheme, String phone) async {
    final number = phone.trim();
    if (number.isEmpty) return ContactActionResult.missingNumber;
    try {
      final uri = Uri(scheme: scheme, path: number);
      final opened =
          await (launcher?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
      return opened
          ? ContactActionResult.opened
          : ContactActionResult.unavailable;
    } catch (_) {
      return ContactActionResult.unavailable;
    }
  }

  @override
  Future<ContactActionResult> call(String phone) => _open('tel', phone);

  @override
  Future<ContactActionResult> sms(String phone) => _open('sms', phone);
}
