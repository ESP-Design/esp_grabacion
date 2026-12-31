import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'firmware_store.dart';

class FirmwareException implements Exception {
  const FirmwareException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Descarga desde GitHub el firmware cuya última versión publicada es distinta a la local.
class FirmwareUpdater {
  FirmwareUpdater({
    required this.store,
    required this.token,
    required this.client,
    this.baseUrl = 'https://api.github.com',
    this.timeout = const Duration(seconds: 10),
  });

  static const owner = 'ESP-Design';
  static const assetName = 'firmware.bin';

  final FirmwareStore store;
  final String token;
  final http.Client client;
  final String baseUrl;

  /// Tiempo máximo sin recibir respuesta, no duración total de la descarga.
  final Duration timeout;

  /// Devuelve los modelos que fallaron con su motivo. Un fallo no detiene a los demás.
  Future<Map<String, String>> update(
    Iterable<String> models, {
    void Function(String model)? onDownload,
  }) async {
    final failures = <String, String>{};
    final outdated = <String, ({String tag, Uri url, String sha256})>{};

    await Future.wait(models.toSet().map((model) async {
      try {
        final release = await _latestRelease(model);
        // Se compara por diferencia y no por mayor, para poder volver a una versión anterior.
        if (store.installedVersion(model) != release.tag) {
          outdated[model] = release;
        }
      } catch (e) {
        failures[model] = _describe(e);
      }
    }));

    for (final MapEntry(key: model, value: release) in outdated.entries) {
      onDownload?.call(model);
      try {
        final bytes = await _get(release.url, 'application/octet-stream');
        if (sha256.convert(bytes).toString() != release.sha256) {
          throw const FirmwareException('La descarga no coincide con el archivo publicado');
        }
        await store.save(model, release.tag, bytes);
      } catch (e) {
        failures[model] = _describe(e);
      }
    }
    return failures;
  }

  Future<({String tag, Uri url, String sha256})> _latestRelease(String model) async {
    // "latest" excluye borradores y versiones preliminares.
    final body = await _get(
      Uri.parse('$baseUrl/repos/$owner/$model/releases/latest'),
      'application/vnd.github+json',
    );
    final json = jsonDecode(utf8.decode(body)) as Map<String, dynamic>;
    final asset = (json['assets'] as List)
        .cast<Map<String, dynamic>>()
        .where((a) => a['name'] == assetName)
        .firstOrNull;
    if (asset == null) {
      throw const FirmwareException('La versión publicada no incluye $assetName');
    }
    final digest = asset['digest'] as String?;
    if (digest == null || !digest.startsWith('sha256:')) {
      throw const FirmwareException('GitHub no informó el SHA-256 del archivo');
    }
    return (
      tag: json['tag_name'] as String,
      url: Uri.parse(asset['url'] as String),
      sha256: digest.substring('sha256:'.length),
    );
  }

  Future<List<int>> _get(Uri url, String accept) async {
    final request = http.Request('GET', url)
      ..headers.addAll({
        'Accept': accept,
        'Authorization': 'Bearer $token',
        'X-GitHub-Api-Version': '2022-11-28',
      });
    final response = await client.send(request).timeout(timeout);
    final bytes = <int>[];
    await for (final chunk in response.stream.timeout(timeout)) {
      bytes.addAll(chunk);
    }
    switch (response.statusCode) {
      case 200:
        return bytes;
      case 401:
        throw const FirmwareException('GitHub rechazó el token (vencido o inválido)');
      case 403 || 429:
        throw const FirmwareException('GitHub denegó el acceso (permisos o límite de consultas)');
      case 404:
        throw const FirmwareException('Sin versión publicada, o el token no tiene acceso al repositorio');
      default:
        throw FirmwareException('GitHub respondió con el error ${response.statusCode}');
    }
  }

  String _describe(Object error) => switch (error) {
    FirmwareException(:final message) => message,
    TimeoutException() => 'GitHub no respondió a tiempo',
    SocketException() || http.ClientException() => 'Sin conexión con GitHub',
    FileSystemException() => 'No se pudo guardar el firmware en esta PC',
    _ => 'Respuesta inesperada de GitHub',
  };
}
