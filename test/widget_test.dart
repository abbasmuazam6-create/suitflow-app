import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suitflow_app/app/app.dart';

void main() {
  testWidgets('shows the login screen on launch', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SuitFlowApp()));
    await tester.pumpAndSettle();

    expect(find.text('SuitFlow'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
