import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rentsaathi/core/theme.dart';
import 'package:rentsaathi/features/auth/signup_screen.dart';

void main() {
  testWidgets('signup validates name, email and password', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const SignupScreen()));
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter a password.'), findsOneWidget);
  });

  testWidgets('signup offers only student and landlord roles', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const SignupScreen()));
    expect(find.text('Student'), findsOneWidget);
    expect(find.text('Landlord'), findsOneWidget);
    expect(find.text('Admin'), findsNothing);
    expect(find.text('I agree to the Terms and Privacy Policy.'), findsOneWidget);
  });
}
