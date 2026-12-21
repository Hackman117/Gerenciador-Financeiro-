import 'dart:async';

import 'package:flutter/foundation.dart';

typedef StartupMeasurement = ({String step, Duration elapsed, Object? error});

typedef StartupMeasurementReporter = void Function(StartupMeasurement value);

Future<T> measureStartupStep<T>(
  String step,
  FutureOr<T> Function() operation, {
  required StartupMeasurementReporter report,
}) async {
  if (!kDebugMode) return await operation();

  final stopwatch = Stopwatch()..start();
  try {
    final result = await operation();
    stopwatch.stop();
    report((step: step, elapsed: stopwatch.elapsed, error: null));
    return result;
  } catch (error, stackTrace) {
    stopwatch.stop();
    report((step: step, elapsed: stopwatch.elapsed, error: error));
    Error.throwWithStackTrace(error, stackTrace);
  }
}

void reportStartupMeasurement(StartupMeasurement measurement) {
  if (!kDebugMode) return;

  final error = measurement.error;
  final errorSuffix = error == null ? '' : ' error=${error.runtimeType}';
  debugPrint(
    '[finamind-startup] ${measurement.step} '
    '${measurement.elapsed.inMilliseconds}ms$errorSuffix',
  );
}
