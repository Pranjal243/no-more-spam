import 'package:material_ui/material_ui.dart';

/// Maps JSON icon names from `provider_guides.json` to simple Material icons.
IconData guideIconForName(String? name) {
  switch (name) {
    case 'mail':
      return Icons.mail_outline;
    case 'alternate_email':
      return Icons.alternate_email;
    case 'cloud_outlined':
      return Icons.cloud_outlined;
    case 'verified_user':
      return Icons.verified_user_outlined;
    case 'open_in_browser':
      return Icons.open_in_browser;
    case 'help_outline':
      return Icons.help_outline;
    case 'vpn_key':
      return Icons.vpn_key_outlined;
    case 'security':
      return Icons.security_outlined;
    default:
      return Icons.lock_outline;
  }
}
