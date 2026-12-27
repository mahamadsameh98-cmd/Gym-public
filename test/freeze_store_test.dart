import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/freeze_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));
  test('a gym with no saved policy offers no freeze, and the cap round-trips',
      () async {
    final store = FreezeStore();
    expect((await store.read('g1')).offered, isFalse);
    await store.write('g1', 7);
    final saved = await store.read('g1');
    expect(saved.offered, isTrue);
    expect(saved.maxDays, 7);
    expect((await store.read('g2')).offered, isFalse);
    await store.write('g1', null);
    expect((await store.read('g1')).offered, isFalse);
  });
}
