import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/models/food_log.dart';
import 'package:gym_reach/models/measurements.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The nutrition records have to survive the app being closed, because the
/// person showing them hands the phone to someone else and that person taps
/// around. A second client stands in for the next launch: same device, same
/// store, new memory.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a food entry written before a restart is still there after it',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient first = MockApiClient(latency: Duration.zero);
    await first.addFoodLogEntry(
      day: 'السبت',
      meal: 'سناك',
      what: 'زبادي يوناني',
      portion: 'علبة',
      note: '',
      kcal: 120,
    );

    final MockApiClient afterRestart = MockApiClient(latency: Duration.zero);
    final FoodLog log = await afterRestart.foodLog();
    expect(
      log.entries.any((FoodLogEntry e) => e.what == 'زبادي يوناني'),
      isTrue,
      reason: 'the entry the member wrote is read back on the next launch',
    );
  });

  test('a measurement week survives the restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient first = MockApiClient(latency: Duration.zero);
    final MeasurementSheet before = await first.measurements();
    await first.saveMeasurements(<MeasurePoint, double>{
      MeasurePoint.weight: 81.4,
    });

    final MockApiClient afterRestart = MockApiClient(latency: Duration.zero);
    final MeasurementSheet after = await afterRestart.measurements();
    expect(after.weeks.length, before.weeks.length + 1);
    expect(after.weeks.last.of(MeasurePoint.weight), 81.4);
  });

  test('a nutritionist reminder survives the restart', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final MockApiClient first = MockApiClient(latency: Duration.zero);
    final List<MemberSheet> sheets = await first.memberSheets();
    await first.remindMeasurements(sheets.first.id);

    final MockApiClient afterRestart = MockApiClient(latency: Duration.zero);
    final List<MemberSheet> after = await afterRestart.memberSheets();
    expect(
      after.firstWhere((MemberSheet m) => m.id == sheets.first.id).reminded,
      isTrue,
    );
  });
}
