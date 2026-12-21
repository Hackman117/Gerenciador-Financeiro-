import 'package:finamind/data/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

void main() {
  test('modo demo tem tipo Drift próprio e continua compatível com AppDatabase', () async {
    final primary = AppDatabase.forTesting(NativeDatabase.memory());
    final demo = DemoDatabase.forTesting(NativeDatabase.memory());
    addTearDown(primary.close);
    addTearDown(demo.close);

    expect(demo, isA<AppDatabase>());
    expect(demo.runtimeType, isNot(primary.runtimeType));
  });
}
