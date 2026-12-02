import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/features/auth/domain/auth_user.dart';
import 'package:suitflow_app/features/dashboard/domain/home_sections.dart';

void main() {
  group('AuthUser', () {
    test('reads the API user, including business, roles and permissions', () {
      final user = AuthUser.fromJson({
        'id': 7,
        'name': 'Sana',
        'email': 'sana@example.com',
        'phone': null,
        'is_super_admin': false,
        'business': {'id': 3, 'name': 'Alpha Suits'},
        'roles': ['Accountant'],
        'permissions': ['accounts.view', 'reports.view'],
      });

      expect(user.id, 7);
      expect(user.phone, isNull);
      expect(user.businessName, 'Alpha Suits');
      expect(user.roles, ['Accountant']);
      expect(user.can('accounts.view'), isTrue);
      expect(user.can('users.manage'), isFalse);
      expect(user.canAny(['users.manage', 'reports.view']), isTrue);
    });

    test('copes with a missing business and empty access', () {
      final user = AuthUser.fromJson({'id': 1, 'name': 'Root'});

      expect(user.businessName, isNull);
      expect(user.isSuperAdmin, isFalse);
      expect(user.permissions, isEmpty);
    });
  });

  group('HomeSections', () {
    const base = AuthUser(id: 1, name: 'A');

    test('a user with no permissions sees nothing', () {
      expect(HomeSections.visibleFor(base), isEmpty);
    });

    test('a section shows when any of its permissions is held', () {
      const rep = AuthUser(
        id: 1,
        name: 'A',
        permissions: ['sales.view_own', 'customers.view'],
      );

      expect(
        HomeSections.visibleFor(rep).map((s) => s.id),
        ['sales', 'customers'],
      );
    });

    test('every section is reachable with the full permission list', () {
      final everything = AuthUser(
        id: 1,
        name: 'Admin',
        permissions: [for (final s in HomeSections.all) ...s.anyOf],
      );

      expect(
        HomeSections.visibleFor(everything).length,
        HomeSections.all.length,
      );
    });
  });
}
