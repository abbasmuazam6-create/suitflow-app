import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/data/offline_read_repository.dart';
import 'package:suitflow_app/core/data/resource_repository.dart';
import 'package:suitflow_app/core/l10n/app_strings.dart';
import 'package:suitflow_app/core/network/api_exception.dart';
import 'package:suitflow_app/core/storage/offline_store.dart';
import 'package:suitflow_app/features/auth/domain/auth_user.dart';
import 'package:suitflow_app/features/auth/presentation/auth_controller.dart';
import 'package:suitflow_app/features/modules/domain/field_spec.dart';
import 'package:suitflow_app/features/modules/presentation/module_form_screen.dart';
import 'package:suitflow_app/features/offline/data/outbox_controller.dart';
import 'package:suitflow_app/features/offline/domain/outbox_item.dart';
import 'package:suitflow_app/features/offline/presentation/outbox_screen.dart';

import 'support/fakes.dart';

const _noSignal = ApiException('Cannot reach the server.');

OutboxItem _item(String id, {String path = 'recoveries'}) => OutboxItem(
      id: id,
      method: 'POST',
      path: path,
      body: {'client_uuid': id, 'amount': 500},
      label: 'Recovery  2026-12-11',
      createdAt: DateTime(2026, 12, 11),
    );

AuthUser _rep({Map<String, bool> features = const {}}) =>
    userWith(const ['recoveries.create'], representativeId: 9, features: features);

/// A signed-in representative with a fake server.
Future<ProviderContainer> _container(
  FakeResourceRepository server, {
  AuthUser? user,
}) async {
  final container = ProviderContainer(
    overrides: [
      ...fakeOverrides(
        FakeAuthRepository(user: user ?? _rep()),
        FakeTokenStorage('t'),
        server,
      ),
    ],
  );
  addTearDown(container.dispose);
  await container.read(authControllerProvider.future);
  await container.read(outboxProvider.future);
  return container;
}

void main() {
  test('only a representative with the option on gets the queue', () {
    expect(_rep().offlineQueueEnabled, isTrue);
    expect(_rep(features: {'offline_sync': false}).offlineQueueEnabled, isFalse);
    expect(userWith(const []).offlineQueueEnabled, isFalse);
  });

  test('waiting records upload in order and leave the queue', () async {
    final server = FakeResourceRepository();
    final container = await _container(server);
    final outbox = container.read(outboxProvider.notifier);

    await outbox.enqueue(_item('a'));
    await outbox.enqueue(_item('b'));
    await outbox.flush();

    expect(server.sent.map((s) => s.body['client_uuid']), ['a', 'b']);
    expect(container.read(outboxProvider).value, isEmpty);
  });

  test('no signal keeps everything waiting', () async {
    final server = FakeResourceRepository()..error = _noSignal;
    final container = await _container(server);
    final outbox = container.read(outboxProvider.notifier);

    await outbox.enqueue(_item('a'));
    await outbox.flush();

    final items = container.read(outboxProvider).value!;
    expect(items.single.state, OutboxState.waiting);
  });

  test('a refused record is marked failed with the reason; others go on', () async {
    final server = FakeResourceRepository();
    final container = await _container(server);
    final outbox = container.read(outboxProvider.notifier);
    await outbox.enqueue(_item('bad'));
    await outbox.enqueue(_item('good'));

    server.error = const ApiException(
      'The given data was invalid.',
      statusCode: 422,
      errors: {'amount': ['The customer owes nothing.']},
    );
    await outbox.flush();
    // The first was refused; the second got the same answer here, so clear the
    // error and let the second upload on the next run.
    server.error = null;
    await outbox.retry('good');

    final items = container.read(outboxProvider).value!;
    expect(items.single.id, 'bad');
    expect(items.single.state, OutboxState.failed);
    expect(items.single.error, 'The customer owes nothing.');
    expect(server.sent.single.body['client_uuid'], 'good');
  });

  test('a failed record can be deleted', () async {
    final server = FakeResourceRepository()
      ..error = const ApiException('No.', statusCode: 422);
    final container = await _container(server);
    final outbox = container.read(outboxProvider.notifier);
    await outbox.enqueue(_item('a'));
    await outbox.flush();

    await outbox.delete('a');

    expect(container.read(outboxProvider).value, isEmpty);
  });

  test('the queue survives closing the app', () async {
    final server = FakeResourceRepository();
    final first = await _container(server);
    await first.read(outboxProvider.notifier).enqueue(_item('kept'));
    final store = first.read(offlineStoreProvider) as MemoryOfflineStore;

    expect(store.values.values.any((v) => v.contains('kept')), isTrue);
  });

  test('saved lists answer when there is no signal', () async {
    final store = MemoryOfflineStore()..owner = 5;
    final online = FakeResourceRepository(
      lists: {
        'products': [
          {'id': 1, 'name': 'Two piece'},
        ],
      },
    );
    await OfflineReadRepository(online, store).list('products');

    final offline = _FailingList();
    final result = await OfflineReadRepository(offline, store).list('products');

    expect(result.items.single['name'], 'Two piece');
    // A list that was never saved is still an error.
    expect(
      OfflineReadRepository(offline, store).list('villages'),
      throwsA(isA<ApiException>()),
    );
  });

  test('a refusal from the server is not answered from the saved copy', () async {
    final store = MemoryOfflineStore()..owner = 5;
    await OfflineReadRepository(
      FakeResourceRepository(
        lists: {
          'customers': [
            {'id': 1},
          ],
        },
      ),
      store,
    ).list('customers');

    expect(
      OfflineReadRepository(_FailingList(statusCode: 403), store).list('customers'),
      throwsA(isA<ApiException>()),
    );
  });

  testWidgets('a save with no signal is kept on the phone', (tester) async {
    final server = FakeResourceRepository();
    final container = await _container(server);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppStrings.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const Key('open'),
                onPressed: () => Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => ModuleFormScreen(
                      title: 'Recoveries',
                      fields: const [
                        FieldSpec('amount', type: FieldType.money, required: true),
                      ],
                      autoUuid: true,
                      offlinePath: 'recoveries',
                      submit: (_, _) async => throw _noSignal,
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('field-amount')), '700');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();

    final items = container.read(outboxProvider).value!;
    expect(items, hasLength(1));
    expect(items.single.path, 'recoveries');
    expect(items.single.body['amount'], 700);
    expect(items.single.body['client_uuid'], isNotNull);
    expect(find.byKey(const Key('saved-offline')), findsOneWidget);
  });

  testWidgets('failed records show their reason and can be deleted', (
    tester,
  ) async {
    final server = FakeResourceRepository();
    final container = await _container(server);
    final outbox = container.read(outboxProvider.notifier);
    await outbox.enqueue(_item('x'));
    server.error = const ApiException(
      'Invalid.',
      statusCode: 422,
      errors: {'customer_id': ['This suit was already sold.']},
    );
    await outbox.flush();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppStrings.supportedLocales,
          home: const OutboxScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('This suit was already sold.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('outbox-delete-x')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('outbox-x')), findsNothing);
    expect(find.text('Everything is uploaded.'), findsOneWidget);
  });
}

class _FailingList extends FakeResourceRepository {
  _FailingList({this.statusCode});

  final int? statusCode;

  @override
  Future<PagedResult> list(
    String path, {
    Map<String, dynamic> query = const {},
    int page = 1,
  }) async =>
      throw ApiException('down', statusCode: statusCode);
}
