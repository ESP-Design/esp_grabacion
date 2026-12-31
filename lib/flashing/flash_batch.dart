import '../devices/device_records.dart';

/// Graba un equipo. Devuelve null si salió bien, o el texto del error.
typedef FlashDevice = Future<String?> Function({
  required String model,
  required int id,
  required String port,
});

/// Lee un ID o una cantidad: solo dígitos y mayor a cero. Null si no es válido.
int? parsePositive(String text) {
  final digits = text.trim();
  if (!RegExp(r'^[0-9]+$').hasMatch(digits)) return null;
  final value = int.tryParse(digits);
  return value == null || value < 1 ? null : value;
}

/// Lo que la tanda le pregunta o informa al operador.
abstract interface class FlashOperator {
  /// Falso cancela el resto de la tanda. [warnOthers]: recordar que nadie más debe estar grabando.
  Future<bool> confirmFlash(int id, {required bool warnOthers});

  Future<bool> confirmReflash(DeviceRecord existing);

  Future<void> flashFailed(int id, String error);

  /// Otro equipo tomó el ID mientras se grababa este.
  Future<void> idTaken(int id);

  /// El equipo quedó grabado pero no registrado. Verdadero reintenta el registro.
  Future<bool> registrationFailed(DeviceRecord record, Object error, {required bool reflash});

  void registered(DeviceRecord record);
}

/// Graba y registra equipos de un modelo, de a uno.
///
/// Se graba primero y se registra después; el motivo está en docs/adr/0001.
class FlashBatch {
  FlashBatch({
    required this.records,
    required this.flash,
    required this.operator,
    required this.model,
    required this.version,
    required this.port,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DeviceRecords records;
  final FlashDevice flash;
  final FlashOperator operator;
  final String model;
  final String version;
  final String port;
  final DateTime Function() _now;

  /// Asigna IDs nuevos a [count] equipos. Si uno falla se ofrece el mismo ID de nuevo.
  Future<void> runAutomatic(int count) async {
    var warnOthers = true;
    for (var done = 0; done < count;) {
      // Se consulta para cada equipo: si uno falló no quedó registrado y su ID sigue libre.
      final id = await records.nextId();
      if (!await operator.confirmFlash(id, warnOthers: warnOthers)) return;
      warnOthers = false;
      if (await _flash(id)) {
        await _register(_record(id), reflash: false);
        done++;
      }
    }
  }

  /// Graba un solo equipo con el ID elegido. Si ya tenía registro, lo actualiza.
  Future<void> runManual(int id) async {
    final existing = await records.find(id);
    if (existing != null && !await operator.confirmReflash(existing)) return;

    while (await operator.confirmFlash(id, warnOthers: false)) {
      if (await _flash(id)) {
        await _register(_record(id), reflash: existing != null);
        return;
      }
    }
  }

  DeviceRecord _record(int id) =>
      DeviceRecord(id: id, model: model, version: version, date: _now());

  Future<bool> _flash(int id) async {
    final error = await flash(model: model, id: id, port: port);
    if (error != null) await operator.flashFailed(id, error);
    return error == null;
  }

  Future<void> _register(DeviceRecord record, {required bool reflash}) async {
    var retrying = false;
    while (true) {
      Object failure;
      try {
        final saved = reflash ? await _update(record) : await _add(record, retrying: retrying);
        saved ? operator.registered(record) : await operator.idTaken(record.id);
        return;
      } catch (e) {
        failure = e;
      }
      if (!await operator.registrationFailed(record, failure, reflash: reflash)) return;
      retrying = true;
    }
  }

  Future<bool> _update(DeviceRecord record) async {
    await records.update(record);
    return true;
  }

  /// Falso si el ID pertenece a otro equipo.
  Future<bool> _add(DeviceRecord record, {required bool retrying}) async {
    try {
      await records.add(record);
      return true;
    } on IdTakenException {
      // Un intento anterior pudo guardarse aunque la respuesta no haya llegado. En el
      // primer intento no hay duda: el ID lo tomó otra PC, aunque los datos coincidan.
      return retrying && await records.find(record.id) == record;
    }
  }
}
