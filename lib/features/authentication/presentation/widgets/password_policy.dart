/// The rule a new password has to meet (audit F-08). It mirrors the server's
/// `minimum_password_length` (supabase/config.toml, and the production value
/// recorded in docs/security/manual-actions.md section 13), so the form says
/// what is wrong before the request is made. The server stays the real check:
/// it also refuses passwords found in known data breaches.
const int minPasswordLength = 8;

/// Validator for a password being chosen: sign-up and password reset.
/// Signing in uses only a non-empty check, so an account made under the old
/// six-character rule can still sign in.
String? validateNewPassword(
  String? value, {
  String emptyMessage = 'Please enter a password',
}) {
  if (value == null || value.isEmpty) return emptyMessage;
  if (value.length < minPasswordLength) {
    return 'Password must be at least $minPasswordLength characters';
  }
  return null;
}
