import 'package:esp_grabacion/devices/device_records.dart';

class InMemoryDeviceRecords implements DeviceRecords {
  InMemoryDeviceRecords([List<DeviceRecord> initial = const []]) {
    for (final r in initial) {
      byId[r.id] = r;
    }
  }

  final byId = <int, DeviceRecord>{};

  /// Cuántas de las próximas escrituras fallan, y si se guardan igual (respuesta perdida).
  int failWrites = 0;
  bool savesDespiteFailure = false;
  bool failNextId = false;

  void _write(DeviceRecord record) {
    if (failWrites > 0) {
      failWrites--;
      if (savesDespiteFailure) byId[record.id] = record;
      throw Exception('sin conexión');
    }
    byId[record.id] = record;
  }

  @override
  Future<int> nextId() async {
    if (failNextId) throw Exception('sin conexión');
    return byId.isEmpty ? 1 : byId.keys.reduce((a, b) => a > b ? a : b) + 1;
  }

  @override
  Future<DeviceRecord?> find(int id) async => byId[id];

  @override
  Future<List<DeviceRecord>> findByDate(DateTime date) async =>
      byId.values.where((r) => r.date == DateTime(date.year, date.month, date.day)).toList();

  @override
  Future<void> add(DeviceRecord record) async {
    if (byId.containsKey(record.id)) throw IdTakenException(record.id);
    _write(record);
  }

  @override
  Future<void> update(DeviceRecord record) async {
    if (!byId.containsKey(record.id)) throw RecordNotUpdatedException(record.id);
    _write(record);
  }
}
