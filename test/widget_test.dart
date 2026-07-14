// Smoke test for the Melodian app. Verifies:
//   1. AuthStatus enum is intact (catches accidental enum removals).
//   2. The customer-flow `UserRole` enum has the four expected roles.
//
// Full widget tests that hit the live backend are out of scope for `flutter
// test` — they require a configured `API_BASE_URL` and a running Postgres.

import 'package:flutter_test/flutter_test.dart';

import 'package:melodian/models/user_role.dart';
import 'package:melodian/providers/auth_provider.dart';

void main() {
  test('AuthStatus enum has the expected stages', () {
    expect(
      AuthStatus.values,
      containsAllInOrder(<AuthStatus>[
        AuthStatus.initial,
        AuthStatus.loading,
        AuthStatus.awaitingVerification,
        AuthStatus.authenticated,
        AuthStatus.unauthenticated,
      ]),
    );
  });

  test('UserRole enum has 4 roles per locked-in spec', () {
    expect(
      UserRole.values,
      containsAll(<UserRole>[
        UserRole.customer,
        UserRole.admin,
        UserRole.dispatcher,
        UserRole.waiter,
      ]),
    );
  });
}