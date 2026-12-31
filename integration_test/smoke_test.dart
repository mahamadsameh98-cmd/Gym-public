// The smallest possible device test: does the harness itself run on this
// emulator? If this fails, the problem is the runner or the app's launch, not
// the reader.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the device runs a test at all', (WidgetTester tester) async {
    expect(1 + 1, 2);
  });
}
