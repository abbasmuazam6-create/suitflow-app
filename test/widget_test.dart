import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/app/app.dart';
import 'package:suitflow_app/core/network/api_exception.dart';

import 'support/fakes.dart';

Future<void> pumpApp(
  WidgetTester tester,
  FakeAuthRepository repository,
  FakeTokenStorage tokens,
) async {
  // The sign-in page is taller than the default test screen: use a phone-like
  // tall one so every field and the button are in view.
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: fakeOverrides(repository, tokens),
      child: const SuitFlowApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> signIn(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'bilal@example.com');
  await tester.enterText(fields.at(1), 'secret-pass');
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the login screen when nobody is signed in', (tester) async {
    await pumpApp(tester, FakeAuthRepository(), FakeTokenStorage());

    expect(find.text('SuitFlow'), findsOneWidget);
    expect(find.text('Email or phone'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
  });

  testWidgets('the sign-in screen shows the logo and can reveal the password', (
    tester,
  ) async {
    await pumpApp(tester, FakeAuthRepository(), FakeTokenStorage());

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);

    final field = find.byType(EditableText).at(1);
    expect(tester.widget<EditableText>(field).obscureText, isTrue);
    await tester.tap(find.byKey(const Key('password-toggle')));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(field).obscureText, isFalse);
  });

  testWidgets('asks for both fields before signing in', (tester) async {
    await pumpApp(tester, FakeAuthRepository(), FakeTokenStorage());

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email or phone.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
  });

  testWidgets('signing in saves the token and opens home', (tester) async {
    final tokens = FakeTokenStorage();
    await pumpApp(tester, FakeAuthRepository(user: warehouseUser), tokens);

    await signIn(tester);

    expect(tokens.token, 'new-token');
    expect(find.text('Welcome, Bilal'), findsOneWidget);
    expect(find.text('Alpha Suits'), findsOneWidget);
    expect(find.text('Warehouse'), findsOneWidget);
  });

  testWidgets('home lists only what the permissions allow', (tester) async {
    await pumpApp(
      tester,
      FakeAuthRepository(user: warehouseUser),
      FakeTokenStorage('saved'),
    );

    expect(find.byKey(const Key('section-inventory')), findsOneWidget);
    expect(find.byKey(const Key('section-suppliers')), findsOneWidget);
    expect(find.byKey(const Key('section-accounts')), findsNothing);
    expect(find.byKey(const Key('section-users')), findsNothing);
  });

  testWidgets('shows the server message for wrong credentials', (tester) async {
    final repository = FakeAuthRepository(
      loginError: const ApiException(
        'These credentials do not match our records.',
        statusCode: 422,
      ),
    );
    final tokens = FakeTokenStorage();
    await pumpApp(tester, repository, tokens);

    await signIn(tester);

    expect(find.byKey(const Key('login-error')), findsOneWidget);
    expect(
      find.text('These credentials do not match our records.'),
      findsOneWidget,
    );
    expect(tokens.token, isNull);
  });

  testWidgets('a platform administrator is turned away from the app', (
    tester,
  ) async {
    final repository = FakeAuthRepository(user: platformAdmin);
    final tokens = FakeTokenStorage();
    await pumpApp(tester, repository, tokens);

    await signIn(tester);

    expect(
      find.text(
        'Platform administrators sign in on the web dashboard, not in the app.',
      ),
      findsOneWidget,
    );
    expect(tokens.token, isNull);
    expect(repository.logouts, 1);
  });

  testWidgets('a saved session opens home without signing in', (tester) async {
    await pumpApp(
      tester,
      FakeAuthRepository(user: warehouseUser),
      FakeTokenStorage('saved'),
    );

    expect(find.text('Welcome, Bilal'), findsOneWidget);
  });

  testWidgets('an expired token returns to the login screen', (tester) async {
    final tokens = FakeTokenStorage('old');
    await pumpApp(
      tester,
      FakeAuthRepository(
        meError: const ApiException('Unauthenticated.', statusCode: 401),
      ),
      tokens,
    );

    expect(find.text('Email or phone'), findsOneWidget);
    expect(tokens.token, isNull);
  });

  testWidgets('no connection shows a retry and keeps the token', (tester) async {
    final tokens = FakeTokenStorage('saved');
    final repository = FakeAuthRepository(
      user: warehouseUser,
      meError: const ApiException('Cannot reach the server.'),
    );
    await pumpApp(tester, repository, tokens);

    expect(find.text('Cannot reach the server.'), findsOneWidget);
    expect(tokens.token, 'saved');

    repository.meError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome, Bilal'), findsOneWidget);
  });

  testWidgets('signing out returns to the login screen', (tester) async {
    final tokens = FakeTokenStorage('saved');
    final repository = FakeAuthRepository(user: warehouseUser);
    await pumpApp(tester, repository, tokens);

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('Email or phone'), findsOneWidget);
    expect(tokens.token, isNull);
    expect(repository.logouts, 1);
  });

  testWidgets('the language button switches to Urdu and right-to-left', (
    tester,
  ) async {
    await pumpApp(tester, FakeAuthRepository(), FakeTokenStorage());

    await tester.tap(find.text('اردو'));
    await tester.pumpAndSettle();

    expect(find.text('ای میل یا فون نمبر'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(Form))),
      TextDirection.rtl,
    );
  });
}
