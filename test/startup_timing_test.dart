import 'package:finamind/core/startup_timing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reports the duration and preserves a successful result', () async {
    final measurements = <StartupMeasurement>[];

    final result = await measureStartupStep<String>(
      'database.primary',
      () async => 'ready',
      report: measurements.add,
    );

    expect(result, 'ready');
    expect(measurements, hasLength(1));
    expect(measurements.single.step, 'database.primary');
    expect(measurements.single.elapsed, greaterThanOrEqualTo(Duration.zero));
    expect(measurements.single.error, isNull);
  });

  test('reports and rethrows the original failure', () async {
    final measurements = <StartupMeasurement>[];
    final failure = StateError('falha de teste');

    await expectLater(
      measureStartupStep<void>(
        'database.demo',
        () async => throw failure,
        report: measurements.add,
      ),
      throwsA(same(failure)),
    );

    expect(measurements, hasLength(1));
    expect(measurements.single.step, 'database.demo');
    expect(measurements.single.error, same(failure));
  });
}
