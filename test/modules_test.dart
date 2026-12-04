import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/features/dashboard/domain/home_sections.dart';
import 'package:suitflow_app/features/modules/domain/modules.dart';

import 'support/fakes.dart';

void main() {
  test('every module a tile opens exists', () {
    for (final section in HomeSections.all) {
      for (final id in section.modules) {
        expect(Modules.byId(id), isNotNull, reason: 'missing module $id');
      }
    }
  });

  test('a module needs its permission and its business option', () {
    final customers = Modules.byId('customers')!;
    expect(customers.visibleTo(userWith(const [])), isFalse);
    expect(customers.visibleTo(userWith(const ['customers.view'])), isTrue);

    final batches = Modules.byId('batches')!;
    final production = userWith(const ['production.view']);
    expect(batches.visibleTo(production), isTrue);
    expect(
      batches.visibleTo(
        userWith(const ['production.view'], features: const {'manufacturing': false}),
      ),
      isFalse,
    );
  });

  test('only people with the manage permission may add or edit', () {
    final customers = Modules.byId('customers')!;
    final viewer = userWith(const ['customers.view']);
    final manager = userWith(const ['customers.view', 'customers.manage']);
    expect(customers.mayCreate(viewer), isFalse);
    expect(customers.mayCreate(manager), isTrue);
    expect(customers.mayEdit(manager), isTrue);
  });

  test('actions follow permissions and options', () {
    final sales = Modules.byId('sales')!;
    final returnAction = sales.actions.firstWhere((a) => a.id == 'return_suits');
    expect(returnAction.allowedFor(userWith(const ['sales.return'])), isTrue);
    expect(
      returnAction.allowedFor(
        userWith(const ['sales.return'], features: const {'sale_returns': false}),
      ),
      isFalse,
    );
    expect(returnAction.allowedFor(userWith(const [])), isFalse);
  });

  test('a tile for a switched-off area is hidden', () {
    final user = userWith(
      const ['production.view', 'commission.view'],
      features: const {'manufacturing': false, 'commission': false},
    );
    expect(HomeSections.visibleFor(user), isEmpty);
  });
}
