import 'dart:io';

import 'package:esp_grabacion/devices/device_records.dart';
import 'package:esp_grabacion/firmware/firmware_store.dart';
import 'package:esp_grabacion/pages/agregar.dart';
import 'package:esp_grabacion/pages/buscar.dart';
import 'package:esp_grabacion/pages/grabacion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'in_memory_device_records.dart';

void main() {
  late InMemoryDeviceRecords records;
  late Directory temp;
  late List<int> flashed;

  setUpAll(() async {
    // La fuente de los tests es mucho más ancha que la real y desborda las filas.
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    final loader = FontLoader('Roboto');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      final bytes = File('$fonts/Roboto-$weight.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  setUp(() async {
    records = InMemoryDeviceRecords([
      DeviceRecord(id: 10, model: 'DXT-2311', version: null, date: DateTime(2026, 12, 24)),
    ]);
    flashed = [];
    temp = Directory.systemTemp.createTempSync('pages_test');
    await FirmwareStore(temp).save('DXT-2140', 'v2.0.0', [1, 2, 3]);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<void> open(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: page));
  }

  Future<void> openFlashing(WidgetTester tester) async {
    await open(
      tester,
      Grabacion(
        port: 'COM9',
        records: records,
        store: FirmwareStore(temp),
        flash: ({required model, required id, required port}) async {
          flashed.add(id);
          return null;
        },
      ),
    );
    tester.widget<DropdownMenu<String>>(find.byType(DropdownMenu<String>)).onSelected!('2140');
    await tester.pumpAndSettle();
  }

  Finder field(int i) => find.byType(TextField).at(i); // 0 modelo, 1 ID, 2 cantidad
  bool canFlash(WidgetTester tester) =>
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed != null;

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    // No pumpAndSettle: el indicador de carga detrás del diálogo nunca se detiene.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('automatic: warns, flashes and registers', (tester) async {
    await openFlashing(tester);
    expect(canFlash(tester), isFalse); // la cantidad es obligatoria
    await tester.enterText(field(2), '1');
    await tester.pump(const Duration(milliseconds: 600));
    await tap(tester, 'Grabar');
    expect(find.text('Grabar 2140 id 11?'), findsOneWidget);
    expect(find.textContaining('nadie más esté grabando'), findsOneWidget);
    await tap(tester, 'Ok');
    expect(records.byId[11]!.version, 'v2.0.0');
    expect(canFlash(tester), isFalse); // el formulario quedó vacío
    final quantity = tester.widgetList<TextField>(find.byType(TextField)).last;
    expect(quantity.controller!.text, isEmpty);
    expect(quantity.decoration!.errorText, isNull);
  });

  testWidgets('manual: ignores the leftover quantity and confirms an existing ID', (tester) async {
    await openFlashing(tester);
    await tester.enterText(field(2), '5');
    await tap(tester, 'Manual');
    expect(canFlash(tester), isFalse);
    await tester.enterText(field(1), '-5');
    await tester.pump();
    expect(canFlash(tester), isFalse);
    expect(tester.widget<TextField>(field(1)).decoration!.errorText, isNotNull);
    await tester.enterText(field(1), '10');
    await tester.pump();
    await tap(tester, 'Grabar');
    expect(find.textContaining('El modelo seleccionado es distinto: DXT-2140'), findsOneWidget);
    await tap(tester, 'Regrabar');
    await tap(tester, 'Ok');
    expect(flashed, [10]);
    expect(records.byId.length, 1);
    expect(records.byId[10]!.model, 'DXT-2140');
  });

  testWidgets('automatic: an invalid quantity disables the button', (tester) async {
    await openFlashing(tester);
    await tester.enterText(field(2), 'abc');
    await tester.pump();
    expect(canFlash(tester), isFalse);
  });

  testWidgets('manual entry: confirms before updating an existing ID', (tester) async {
    await open(tester, Agregar(records: records));
    for (final (i, text) in ['10', 'DXT-2140', 'v3.0.0'].indexed) {
      await tester.enterText(field(i), text);
    }
    await tester.pump(const Duration(milliseconds: 600));
    await tap(tester, 'Registrar dispositivo');
    await tap(tester, 'Cancelar');
    expect(records.byId[10]!.model, 'DXT-2311');
    await tap(tester, 'Registrar dispositivo');
    await tap(tester, 'Actualizar');
    expect(records.byId[10]!.version, 'v3.0.0');
  });

  testWidgets('manual entry: loads the next free ID', (tester) async {
    await open(tester, Agregar(records: records));
    await tester.enterText(field(0), 'abc'); // su validación pendiente no debe pisar el ID nuevo
    await tap(tester, 'Nuevo ID');
    expect(find.text('11'), findsOneWidget);
    expect(find.text('Ingrese solo números'), findsNothing);
    await tester.enterText(field(1), 'DXT-2140');
    await tester.enterText(field(2), 'v2.0.0');
    await tester.pump(const Duration(milliseconds: 600));
    await tap(tester, 'Registrar dispositivo');
    expect(records.byId[11]!.model, 'DXT-2140');
  });

  testWidgets('manual entry: shows when a new ID cannot be loaded', (tester) async {
    records.failNextId = true;
    await open(tester, Agregar(records: records));
    await tap(tester, 'Nuevo ID');
    expect(find.text('No se pudo obtener un ID nuevo'), findsOneWidget);
  });

  testWidgets('manual entry: shows a failed registration', (tester) async {
    records.failWrites = 1;
    await open(tester, Agregar(records: records));
    await tester.enterText(field(0), '99');
    await tester.enterText(field(1), 'X');
    await tester.pump(const Duration(milliseconds: 600));
    await tap(tester, 'Registrar dispositivo');
    expect(find.text('No se pudo registrar el equipo'), findsOneWidget);
  });

  testWidgets('search by ID', (tester) async {
    await open(tester, Buscar(records: records));
    await tester.enterText(field(0), '10');
    await tester.pump(const Duration(milliseconds: 600));
    await tap(tester, 'Buscar');
    expect(find.text('DXT-2311'), findsOneWidget);
    expect(find.text('24/12/2026'), findsOneWidget);
    expect(find.text('Sin versión guardada'), findsOneWidget);
  });
}
