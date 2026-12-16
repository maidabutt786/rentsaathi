import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rentsaathi/core/theme.dart';
import 'package:rentsaathi/features/auth/login_screen.dart';

void main() {
  testWidgets('login shows validation before calling Firebase', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const LoginScreen()));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('login has email, password and recovery controls', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const LoginScreen()));
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Forgot password?'), findsOneWidget);
    expect(find.text('Create a student or landlord account'), findsOneWidget);
    expect(find.byTooltip('Show password'), findsOneWidget);
  });
}
