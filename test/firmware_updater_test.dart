import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:esp_grabacion/firmware/firmware_gate.dart';
import 'package:esp_grabacion/firmware/firmware_store.dart';
import 'package:esp_grabacion/firmware/firmware_updater.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Servidor local con la misma forma de respuesta que GitHub. Los archivos se
/// sirven con una redirección a otro host, como en los repositorios privados.
class FakeGitHub {
  final tags = <String, String>{};
  final files = <String, List<int>>{};
  final badDigest = <String>{};
  final silent = <String>{};
  int downloads = 0;
  String? authAtStorage;
  late HttpServer server;

  String get baseUrl => 'http://127.0.0.1:${server.port}';

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final path = request.uri.pathSegments;
      final response = request.response;
      if (path.first == 'storage') {
        downloads++;
        authAtStorage = request.headers.value('authorization');
        response.add(files[path[1]]!);
      } else if (request.headers.value('authorization') != 'Bearer good') {
        response.statusCode = 401;
      } else if (path.first == 'assets') {
        response.statusCode = 302;
        response.headers.set('location', 'http://localhost:${server.port}/storage/${path[1]}');
      } else {
        final model = path[2];
        if (silent.contains(model)) return;
        if (!tags.containsKey(model)) {
          response.statusCode = 404;
        } else {
          final digest = badDigest.contains(model) ? '0' * 64 : '${sha256.convert(files[model]!)}';
          response.write(jsonEncode({
            'tag_name': tags[model],
            'assets': [
              {'name': 'firmware.bin', 'url': '$baseUrl/assets/$model', 'digest': 'sha256:$digest'},
            ],
          }));
        }
      }
      await response.close();
    });
  }
}

void main() {
  group('FirmwareUpdater', () {
    late Directory temp;
    late FirmwareStore store;
    late FakeGitHub github;
    File firmwareOf(String model) => File('${temp.path}/$model/firmware.bin');
    late http.Client client;

    setUp(() async {
      HttpOverrides.global = null; // testWidgets bloquea el HTTP real
      temp = await Directory.systemTemp.createTemp('firmware_test');
      store = FirmwareStore(temp);
      github = FakeGitHub();
      await github.start();
      client = http.Client();
      github.tags['A'] = 'v1.0.0';
      github.files['A'] = [1, 2, 3];
    });

    tearDown(() async {
      client.close();
      await github.server.close(force: true);
      await temp.delete(recursive: true);
    });

    Future<Map<String, String>> update(List<String> models, {String token = 'good'}) =>
        FirmwareUpdater(
          store: store,
          token: token,
          client: client,
          baseUrl: github.baseUrl,
          timeout: const Duration(seconds: 1),
        ).update(models);

    test('downloads once, without sending the token to the storage host', () async {
      expect(await update(['A', 'A']), isEmpty);
      expect(await update(['A']), isEmpty);
      expect(github.downloads, 1);
      expect(github.authAtStorage, isNull);
      expect(firmwareOf('A').readAsBytesSync(), [1, 2, 3]);
      expect(store.installedVersion('A'), 'v1.0.0');
    });

    test('follows the latest tag even when it goes back', () async {
      await update(['A']);
      github.tags['A'] = 'v0.9.0';
      github.files['A'] = [9];
      expect(await update(['A']), isEmpty);
      expect(firmwareOf('A').readAsBytesSync(), [9]);
      expect(store.installedVersion('A'), 'v0.9.0');
    });

    test('downloads again when the file is missing', () async {
      await update(['A']);
      firmwareOf('A').deleteSync();
      await update(['A']);
      expect(firmwareOf('A').existsSync(), isTrue);
    });

    test('keeps the old firmware when the hash does not match', () async {
      await update(['A']);
      github.tags['A'] = 'v2.0.0';
      github.files['A'] = [6, 6, 6];
      github.badDigest.add('A');
      expect((await update(['A'])).keys, ['A']);
      expect(firmwareOf('A').readAsBytesSync(), [1, 2, 3]);
      expect(store.installedVersion('A'), 'v1.0.0');
    });

    test('one missing and one silent repo do not stop the others', () async {
      github.silent.add('Silent');
      final failures = await update(['Missing', 'Silent', 'A']);
      expect(failures.keys, unorderedEquals(['Missing', 'Silent']));
      expect(failures['Silent'], contains('a tiempo'));
      expect(store.installedVersion('A'), 'v1.0.0');
    });

    test('reports a rejected token', () async {
      expect((await update(['A'], token: 'bad'))['A'], contains('token'));
    });

    test('without firmware there is no version', () {
      expect(store.installedVersion('A'), isNull);
    });

    test('a damaged JSON leaves the version unknown until the next update', () async {
      await update(['A']);
      File('${temp.path}/firmware_versions.json').writeAsStringSync('{oops');
      expect(store.installedVersion('A'), 'desconocida');
      await update(['A']);
      expect(store.installedVersion('A'), 'v1.0.0');
    });

    test('firmware replaced by hand does not keep the old version', () async {
      await update(['A']);
      firmwareOf('A').writeAsBytesSync([7, 7, 7]);
      expect(store.installedVersion('A'), 'desconocida');
    });

    test('an interrupted save never labels new firmware with the old version', () async {
      await update(['A']);
      github.tags['A'] = 'v2.0.0';
      github.files['A'] = [4, 5, 6];
      // Una carpeta con el nombre del archivo temporal impide escribir el JSON.
      final block = Directory('${temp.path}/firmware_versions.json.part')..createSync();
      expect((await update(['A'])).keys, ['A']);
      expect(firmwareOf('A').readAsBytesSync(), [4, 5, 6]);
      expect(store.installedVersion('A'), 'desconocida');

      // Volver a v1 descarga v1 de nuevo en vez de dar por buena la etiqueta vieja.
      block.deleteSync();
      github.tags['A'] = 'v1.0.0';
      github.files['A'] = [1, 2, 3];
      expect(await update(['A']), isEmpty);
      expect(firmwareOf('A').readAsBytesSync(), [1, 2, 3]);
      expect(store.installedVersion('A'), 'v1.0.0');
    });
  });

  group('FirmwareGate', () {
    testWidgets('blocks the app, then lists the failures', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: FirmwareGate(
          update: (onDownload) async {
            await Future<void>.delayed(const Duration(seconds: 1));
            onDownload('DXT-2140');
            await Future<void>.delayed(const Duration(seconds: 1));
            return {'DXT-2311': 'Sin conexión con GitHub'};
          },
          child: const Text('home'),
        ),
      ));
      expect(find.text('Buscando firmware desactualizado…'), findsOneWidget);
      expect(find.text('home'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Descargando firmware de DXT-2140…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.textContaining('DXT-2311: Sin conexión con GitHub'), findsOneWidget);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('opens the app directly when nothing fails', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: FirmwareGate(update: (_) async => {}, child: const Text('home')),
      ));
      await tester.pump();
      expect(find.text('home'), findsOneWidget);
    });
  });
}
