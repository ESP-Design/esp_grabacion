import 'package:esp_grabacion/devices/device_records.dart';
import 'package:esp_grabacion/flashing/flash_batch.dart';
import 'package:flutter_test/flutter_test.dart';

import 'in_memory_device_records.dart';

/// Acepta todo salvo lo indicado, y anota lo que pasó en orden.
class ScriptedOperator implements FlashOperator {
  final log = <String>[];
  int confirmations = 1000;
  int retries = 1000;
  bool acceptReflash = true;

  @override
  Future<bool> confirmFlash(int id, {required bool warnOthers}) async {
    log.add('confirm $id${warnOthers ? ' warn' : ''}');
    return confirmations-- > 0;
  }

  @override
  Future<bool> confirmReflash(DeviceRecord existing) async {
    log.add('reflash ${existing.id}');
    return acceptReflash;
  }

  @override
  Future<void> flashFailed(int id, String error) async => log.add('failed $id');

  @override
  Future<void> idTaken(int id) async => log.add('taken $id');

  @override
  Future<bool> registrationFailed(DeviceRecord r, Object error, {required bool reflash}) async {
    log.add('unregistered ${r.id}');
    return retries-- > 0;
  }

  @override
  void registered(DeviceRecord record) => log.add('registered ${record.id}');
}

void main() {
  final today = DateTime(2026, 12, 31, 15, 30);
  DeviceRecord record(int id, {String version = 'v2.0.0'}) =>
      DeviceRecord(id: id, model: 'DXT-2140', version: version, date: today);

  late InMemoryDeviceRecords records;
  late ScriptedOperator operator;
  late List<int> flashed;
  late List<String?> results; // resultado de cada grabación; vacío = bien
  void Function()? whileFlashing;

  setUp(() {
    records = InMemoryDeviceRecords([record(10, version: 'v1.0.0')]);
    operator = ScriptedOperator();
    flashed = [];
    results = [];
    whileFlashing = null;
  });

  FlashBatch batch() => FlashBatch(
        records: records,
        operator: operator,
        model: 'DXT-2140',
        version: 'v2.0.0',
        port: 'COM9',
        now: () => today,
        flash: ({required model, required id, required port}) async {
          flashed.add(id);
          whileFlashing?.call();
          return results.isEmpty ? null : results.removeAt(0);
        },
      );

  group('automatic', () {
    test('registers each device before the next, warning only once', () async {
      await batch().runAutomatic(2);
      expect(operator.log, ['confirm 11 warn', 'registered 11', 'confirm 12', 'registered 12']);
      expect(records.byId[12], record(12));
    });

    test('offers the same ID after a failure, without using up a device', () async {
      results = ['error', null, null];
      await batch().runAutomatic(2);
      expect(flashed, [11, 11, 12]);
    });

    test('cancelling ends the batch', () async {
      operator.confirmations = 1;
      await batch().runAutomatic(5);
      expect(flashed, [11]);
      expect(records.byId.keys, [10, 11]);
    });

    test('does not flash the next device until the previous one is registered', () async {
      records.failWrites = 2;
      await batch().runAutomatic(2);
      expect(operator.log, [
        'confirm 11 warn', 'unregistered 11', 'unregistered 11', 'registered 11',
        'confirm 12', 'registered 12',
      ]);
    });

    test('a lost response is not an ID conflict', () async {
      records
        ..failWrites = 1
        ..savesDespiteFailure = true;
      await batch().runAutomatic(1);
      expect(operator.log, ['confirm 11 warn', 'unregistered 11', 'registered 11']);
    });

    test('an identical record from another PC is a conflict', () async {
      whileFlashing = () => records.byId[11] = record(11);
      await batch().runAutomatic(1);
      expect(operator.log, ['confirm 11 warn', 'taken 11']);
    });
  });

  group('manual', () {
    test('a free ID is registered without extra confirmation', () async {
      await batch().runManual(500);
      expect(operator.log, ['confirm 500', 'registered 500']);
    });

    test('an existing ID is confirmed first and its record updated', () async {
      await batch().runManual(10);
      expect(operator.log, ['reflash 10', 'confirm 10', 'registered 10']);
      expect(records.byId, {10: record(10)});
    });

    test('rejecting the reflash changes nothing', () async {
      operator.acceptReflash = false;
      await batch().runManual(10);
      expect(flashed, isEmpty);
      expect(records.byId[10]!.version, 'v1.0.0');
    });

    test('a failed reflash keeps the old record', () async {
      results = ['error'];
      operator.confirmations = 1;
      await batch().runManual(10);
      expect(operator.log, ['reflash 10', 'confirm 10', 'failed 10', 'confirm 10']);
      expect(records.byId[10]!.version, 'v1.0.0');
    });

    test('the operator can leave when the record cannot be updated', () async {
      records.failWrites = 1000;
      operator.retries = 1;
      await batch().runManual(10);
      expect(operator.log.skip(2), ['unregistered 10', 'unregistered 10']);
    });
  });

  test('parsePositive accepts only whole numbers above zero', () {
    expect([' 12 ', '007'].map(parsePositive), [12, 7]);
    expect(['', '0', '-5', '1.5', '0x10', 'abc'].map(parsePositive), everyElement(isNull));
  });
}
