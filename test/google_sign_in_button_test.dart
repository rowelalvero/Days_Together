import 'package:days_together/app/theme/theme_manager.dart';
import 'package:days_together/core/ui/material.dart';
import 'package:days_together/features/authentication/presentation/widgets/google_sign_in_button.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the label shrinks instead of overflowing a narrow button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 200,
            child: GoogleSignInButton(
              isLoading: false,
              onPressed: () {},
              theme: ThemeManager.themes.values.first,
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final button = tester.getRect(find.byType(OutlinedButton));
    final label = tester.getRect(find.text('Continue with Google'));
    expect(label.left, greaterThanOrEqualTo(button.left));
    expect(label.right, lessThanOrEqualTo(button.right));
  });
}
