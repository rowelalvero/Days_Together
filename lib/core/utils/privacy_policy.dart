import 'package:days_together/app/config/app_config.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the privacy policy (audit F-19) in the browser; says so if it
/// can't.
Future<void> openPrivacyPolicy(BuildContext context) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(AppConfig.privacyPolicyUrl),
      mode: LaunchMode.externalApplication,
    );
  } catch (e) {
    debugPrint('openPrivacyPolicy: $e');
  }
  if (!opened) {
    messenger?.showSnackBar(
      const SnackBar(
        content: Text(
          'Couldn’t open the privacy policy. It’s at '
          '${AppConfig.privacyPolicyUrl}',
        ),
      ),
    );
  }
}
