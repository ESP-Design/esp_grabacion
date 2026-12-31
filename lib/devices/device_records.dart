import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lo registrado sobre un equipo grabado. Hay a lo sumo uno por ID.
class DeviceRecord {
  DeviceRecord({required this.id, required this.model, required this.version, DateTime? date})
      : date = date == null ? null : DateTime(date.year, date.month, date.day);

  final int id;
  final String model;

  /// Los registros viejos pueden no tener versión o fecha.
  final String? version;
  final DateTime? date;

  String get dateText => date == null ? 'Sin fecha' : DateFormat('dd/MM/yyyy').format(date!);
  String get versionText => version ?? 'Sin versión guardada';

  @override
  bool operator ==(Object other) =>
      other is DeviceRecord &&
      other.id == id &&
      other.model == model &&
      other.version == version &&
      other.date == date;

  @override
  int get hashCode => Object.hash(id, model, version, date);
}

/// Se intentó agregar un ID que ya tiene registro.
class IdTakenException implements Exception {
  const IdTakenException(this.id);
  final int id;

  @override
  String toString() => 'El ID $id ya está registrado';
}

/// Se intentó actualizar un registro que no existe o que no se puede modificar.
class RecordNotUpdatedException implements Exception {
  const RecordNotUpdatedException(this.id);
  final int id;

  @override
  String toString() => 'El registro del ID $id no existe o no hay permiso para modificarlo';
}

/// Único lugar que conoce la tabla de equipos.
abstract interface class DeviceRecords {
  /// El ID más alto registrado más uno. No lo reserva: ver docs/adr/0001.
  Future<int> nextId();

  Future<DeviceRecord?> find(int id);

  Future<List<DeviceRecord>> findByDate(DateTime date);

  /// Lanza [IdTakenException] si el ID ya tiene registro.
  Future<void> add(DeviceRecord record);

  /// Lanza [RecordNotUpdatedException] si no se modificó nada.
  Future<void> update(DeviceRecord record);
}

class SupabaseDeviceRecords implements DeviceRecords {
  const SupabaseDeviceRecords();

  static const _table = 'Seguimiento';
  static const _columns = 'id, Modelo, "Fecha de grabado", Versión';
  static const _timeout = Duration(seconds: 10);
  static const _uniqueViolation = '23505';

  SupabaseQueryBuilder get _records => Supabase.instance.client.from(_table);

  @override
  Future<int> nextId() async {
    final last =
        await _records.select('id').order('id', ascending: false).limit(1).timeout(_timeout);
    return last.isEmpty ? 1 : (last.first['id'] as int) + 1;
  }

  @override
  Future<DeviceRecord?> find(int id) async {
    final row = await _records.select(_columns).eq('id', id).maybeSingle().timeout(_timeout);
    return row == null ? null : _fromRow(row);
  }

  @override
  Future<List<DeviceRecord>> findByDate(DateTime date) async {
    final rows = await _records
        .select(_columns)
        .eq('"Fecha de grabado"', _day(date))
        .timeout(_timeout);
    return rows.map(_fromRow).toList();
  }

  @override
  Future<void> add(DeviceRecord record) async {
    try {
      await _records.insert({'id': record.id, ..._values(record)}).timeout(_timeout);
    } on PostgrestException catch (e) {
      if (e.code == _uniqueViolation) throw IdTakenException(record.id);
      rethrow;
    }
  }

  @override
  Future<void> update(DeviceRecord record) async {
    // Sin permiso, Supabase no da error: solo devuelve cero filas modificadas.
    final updated = await _records
        .update(_values(record))
        .eq('id', record.id)
        .select('id')
        .timeout(_timeout);
    if (updated.isEmpty) throw RecordNotUpdatedException(record.id);
  }

  static String _day(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  static Map<String, Object?> _values(DeviceRecord record) => {
        'Modelo': record.model,
        'Fecha de grabado': record.date == null ? null : _day(record.date!),
        'Versión': record.version,
      };

  static DeviceRecord _fromRow(Map<String, dynamic> row) => DeviceRecord(
        id: row['id'] as int,
        model: row['Modelo']?.toString() ?? 'Sin modelo',
        version: row['Versión']?.toString(),
        date: DateTime.tryParse(row['Fecha de grabado']?.toString() ?? '')?.toLocal(),
      );
}
