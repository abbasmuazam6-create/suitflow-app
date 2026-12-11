import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/core/l10n/app_strings.dart';
import 'package:suitflow_app/features/auth/domain/auth_user.dart';
import 'package:suitflow_app/features/auth/presentation/auth_controller.dart';
import 'package:suitflow_app/features/business/data/business_repository.dart';
import 'package:suitflow_app/features/business/presentation/business_logo.dart';
import 'package:suitflow_app/features/business/presentation/business_profile_screen.dart';

import 'support/fakes.dart';

AuthUser adminWith({bool manage = true, bool logo = false}) => AuthUser.fromJson({
      'id': 5,
      'name': 'Ayesha',
      'business': {
        'id': 1,
        'name': 'Alpha Suits',
        'phone': '0300 1234567',
        'city': 'Multan',
        'has_logo': logo,
        'logo_version': logo ? 1 : null,
        'features': <String, bool>{},
      },
      'roles': ['Business admin'],
      'permissions': [
        'settings.view',
        if (manage) 'settings.manage',
      ],
    });

Future<(FakeBusinessRepository, FakeAuthRepository)> pumpScreen(
  WidgetTester tester, {
  required AuthUser user,
  Widget screen = const BusinessProfileScreen(),
  FakeLogoPicker? picker,
  FakePdfOutput? pdf,
}) async {
  final business = FakeBusinessRepository();
  final auth = FakeAuthRepository(user: user);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...fakeOverrides(auth, FakeTokenStorage('t'), null, pdf),
        businessRepositoryProvider.overrideWithValue(business),
        logoPickerProvider.overrideWithValue(picker ?? FakeLogoPicker()),
      ],
      child: MaterialApp(
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppStrings.supportedLocales,
        // The real app shows a screen only once the person is signed in.
        home: Consumer(
          builder: (context, ref, _) =>
              ref.watch(authControllerProvider).hasValue
                  ? screen
                  : const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (business, auth);
}

void main() {
  test('the profile is read from the business block', () {
    final user = adminWith(logo: true);
    expect(user.profile?.name, 'Alpha Suits');
    expect(user.profile?.hasLogo, isTrue);
    expect(user.profile?.contactLine, '0300 1234567');
    expect(user.profile?.addressLine, 'Multan');
  });

  testWidgets('the page header carries the business name', (tester) async {
    await pumpScreen(
      tester,
      user: adminWith(),
      screen: Scaffold(appBar: const BrandedAppBar(title: 'Sales')),
    );
    // The auth state loads on first read; give it a frame.
    await tester.pumpAndSettle();

    expect(find.text('Sales'), findsOneWidget);
    expect(find.byKey(const Key('brand-name')), findsOneWidget);
    expect(find.text('Alpha Suits'), findsOneWidget);
    expect(find.byKey(const Key('business-logo')), findsOneWidget);
  });

  testWidgets('an admin saves the profile', (tester) async {
    final (business, _) = await pumpScreen(tester, user: adminWith());

    await tester.enterText(find.byKey(const Key('profile-city')), 'Lahore');
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();

    expect(business.updates.single['city'], 'Lahore');
    expect(business.updates.single['name'], 'Alpha Suits');
  });

  testWidgets('the name cannot be empty', (tester) async {
    final (business, _) = await pumpScreen(tester, user: adminWith());

    await tester.enterText(find.byKey(const Key('profile-name')), '');
    await tester.tap(find.byKey(const Key('profile-save')));
    await tester.pumpAndSettle();

    expect(business.updates, isEmpty);
  });

  testWidgets('someone without settings.manage can only read it', (tester) async {
    await pumpScreen(tester, user: adminWith(manage: false));

    expect(find.byKey(const Key('profile-save')), findsNothing);
    expect(find.byKey(const Key('logo-change')), findsNothing);
  });

  testWidgets('choosing a logo uploads it', (tester) async {
    final picker = FakeLogoPicker(
      PickedLogo(Uint8List.fromList([1, 2, 3]), 'logo.png'),
    );
    final (business, _) = await pumpScreen(
      tester,
      user: adminWith(),
      picker: picker,
    );

    await tester.tap(find.byKey(const Key('logo-change')));
    await tester.pumpAndSettle();

    expect(business.uploads, ['logo.png']);
  });
}
