import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// A sign-in / sign-up failure as a sentence a user can act on.
///
/// The auth screen used to show `error.toString()` verbatim, e.g.
/// `AuthApiException(message: Invalid login credentials, statusCode: 400,
/// code: invalid_credentials)` (E2E report 2026-11-22, B7). Lives here, not
/// in the UI, because it inspects Supabase types the UI must not import.
String authErrorMessage(Object error) {
  if (error is SocketException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException) {
    return 'Can\'t reach the server. Check your connection and try again.';
  }
  if (error is AuthException) {
    switch (error.code) {
      case 'invalid_credentials':
        return 'That email and password don\'t match. Please try again.';
      case 'email_not_confirmed':
        return 'Please confirm your email first -- check your inbox for the link.';
      case 'user_already_exists':
      case 'email_exists':
        return 'An account with this email already exists. Try logging in.';
      case 'weak_password':
        // The server also refuses passwords seen in data breaches (audit
        // F-08), so the length the form checks is not the only reason.
        if (error is AuthWeakPasswordException &&
            error.reasons.contains('pwned')) {
          return 'That password has appeared in a data breach. '
              'Please choose a different one.';
        }
        return 'Please choose a stronger password: at least 8 characters.';
      case 'reauthentication_needed':
      case 'reauthentication_not_valid':
        return 'For your security, sign in again before changing your password.';
      case 'same_password':
        return "That's your current password. Please choose a new one.";
      case 'over_request_rate_limit':
      case 'over_email_send_rate_limit':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'signup_disabled':
        return 'New sign-ups are currently closed.';
    }
  }
  return 'Something went wrong. Please try again.';
}

/// A service to encapsulate all Supabase authentication activities.
class AuthService {
  AuthService._();

  /// The singleton instance of the AuthService.
  static final AuthService instance = AuthService._();

  /// The currently signed-in user's id, or null if nobody is signed in.
  String? get currentUserId => Supabase.instance.client.auth.currentUser?.id;

  /// Signs up a new user using email and password.
  Future<AuthResponse> signUpWithEmail(String email, String password) {
    return Supabase.instance.client.auth.signUp(
      email: email,
      password: password,
    );
  }

  /// Signs in an existing user using email and password.
  Future<AuthResponse> signInWithEmail(String email, String password) {
    return Supabase.instance.client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Where a password-reset email's link lands: the app, through the
  /// `daystogether://` scheme, on the /reset-password route. Its path must
  /// be a real route, because Flutter hands deep links to the router too.
  /// Every Supabase project the app talks to must allow this URL
  /// (Authentication > URL Configuration > Redirect URLs).
  static const String passwordResetRedirect =
      'daystogether://app/reset-password';

  /// Emails [email] a link to choose a new password. Succeeds whether or not
  /// an account exists, so it can't be used to find out who has one.
  ///
  /// The link has to be opened on this device: the PKCE verifier that
  /// completes it is kept here.
  Future<void> sendPasswordReset(String email) {
    return Supabase.instance.client.auth.resetPasswordForEmail(
      email,
      redirectTo: passwordResetRedirect,
    );
  }

  /// Sets the signed-in user's password -- after following a reset link.
  Future<void> updatePassword(String password) async {
    await Supabase.instance.client.auth.updateUser(
      UserAttributes(password: password),
    );
  }

  /// Signs in a user with a Google OAuth ID token and Access token.
  Future<AuthResponse> signInWithIdToken({
    required String idToken,
    required String accessToken,
  }) {
    return Supabase.instance.client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  /// Signs out the current user session.
  Future<void> signOut() {
    return Supabase.instance.client.auth.signOut();
  }

  /// Triggers account deletion for the currently authenticated user via Database RPC.
  Future<void> deleteUserAccount() async {
    final result = await Supabase.instance.client.rpc('delete_current_user');
    if (result is! Map || result['success'] != true) {
      throw StateError('Account deletion was not confirmed by the server.');
    }
  }
}
