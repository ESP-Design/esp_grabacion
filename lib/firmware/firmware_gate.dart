import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../modelos.dart';
import 'firmware_store.dart';
import 'firmware_updater.dart';

/// Bloquea la app después del login mientras busca y descarga firmware nuevo.
class FirmwareGate extends StatefulWidget {
  const FirmwareGate({super.key, required this.child, this.update = updateFirmware});

  final Widget child;
  final Future<Map<String, String>> Function(void Function(String model) onDownload) update;

  @override
  State<FirmwareGate> createState() => _FirmwareGateState();
}

/// El token se guarda en Supabase y solo pueden leerlo usuarios con sesión iniciada.
Future<String> _loadToken() async {
  try {
    final row = await Supabase.instance.client
        .from('Configuracion')
        .select('valor')
        .eq('clave', 'github_token')
        .maybeSingle()
        .timeout(const Duration(seconds: 10));
    final token = (row?['valor'] as String?)?.trim() ?? '';
    if (token.isNotEmpty) return token;
  } catch (_) {
    throw const FirmwareException('No se pudo leer el token de GitHub desde Supabase');
  }
  throw const FirmwareException('El token de GitHub no está cargado en Supabase');
}

Future<Map<String, String>> updateFirmware(void Function(String model) onDownload) async {
  final token = await _loadToken();
  final client = http.Client();
  try {
    return await FirmwareUpdater(store: FirmwareStore.local(), token: token, client: client)
        .update(modelos.values, onDownload: onDownload);
  } finally {
    client.close();
  }
}

class _FirmwareGateState extends State<FirmwareGate> {
  bool _ready = false;
  String? _downloading;
  List<String> _warnings = [];

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    List<String> warnings;
    try {
      final failures = await widget.update((model) {
        if (mounted) setState(() => _downloading = model);
      });
      warnings = [
        for (final MapEntry(key: model, value: reason) in failures.entries) '$model: $reason',
      ]..sort();
    } catch (e) {
      warnings = [e is FirmwareException ? e.message : 'No se pudo buscar firmware: $e'];
    }
    if (!mounted) return;
    setState(() {
      _warnings = warnings;
      _ready = warnings.isEmpty;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.child;

    return Scaffold(
      body: Center(
        child: SizedBox(
          width: 550,
          child: _warnings.isEmpty
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 25,
                  children: [
                    const CircularProgressIndicator(),
                    Text(_downloading == null
                        ? 'Buscando firmware desactualizado…'
                        : 'Descargando firmware de $_downloading…'),
                  ],
                )
              : AlertDialog(
                  title: const Text('Puede haber firmware desactualizado'),
                  content: SingleChildScrollView(
                    child: Text(
                      'Se usará el firmware que ya está en esta PC.\n\n${_warnings.join('\n')}',
                    ),
                  ),
                  actions: [
                    ElevatedButton(
                      onPressed: () => setState(() => _ready = true),
                      child: const Text('Continuar'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
