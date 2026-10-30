import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pace/main.dart';
import 'package:pace/core/constants/app_strings.dart';
import 'package:pace/config/di/injection.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Splash screen smoke test', (WidgetTester tester) async {
    await setupDependencies();

    // Build our app and trigger a frame.
    await tester.pumpWidget(const ProviderScope(child: PaceApp()));

    // Verify that the splash screen shows the app name.
    expect(find.text(AppStrings.appName), findsOneWidget);
  });
}

