// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:melodian/main.dart';
import 'package:melodian/models/app_user.dart';
import 'package:melodian/models/user_role.dart';
import 'package:melodian/providers/auth_provider.dart';
import 'package:melodian/repositories/auth_repository.dart';

class EmptyAuthRepository implements AuthRepository {
  @override
  Future<AppUser> login({required String email, required String password}) {
    throw UnimplementedError();
  }

  @override
  Future<void> logout() async {}

  @override
  Future<AppUser> register({
    required String email,
    required String password,
    required UserRole role,
  }) {
    throw UnimplementedError();
  }

  @override
  Future<AppUser?> restoreSession() async => null;
}

void main() {
  testWidgets('Melodian app smoke test', (WidgetTester tester) async {
    final authProvider = AuthProvider(EmptyAuthRepository());
    await authProvider.initialize();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: authProvider,
        child: const MelodianApp(),
      ),
    );

    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
