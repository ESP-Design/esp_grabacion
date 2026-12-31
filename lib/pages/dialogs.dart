import 'package:flutter/material.dart';

import '../devices/device_records.dart';

/// Muestra un diálogo que solo se cierra con sus botones. El primero devuelve true.
Future<bool> showChoice(
  BuildContext context, {
  required String title,
  required String message,
  required String accept,
  String? cancel,
}) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: Text(message)),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(accept),
              ),
              if (cancel != null)
                ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(cancel),
                ),
            ],
          ),
        ),
      ) ??
      false;
}

/// Pide confirmación antes de modificar un equipo que ya está registrado.
Future<bool> confirmExistingId(
  BuildContext context,
  DeviceRecord existing, {
  required String newModel,
  required String accept,
}) {
  final otherModel = existing.model != newModel;
  return showChoice(
    context,
    title: 'El ID ${existing.id} ya está registrado',
    message: 'Modelo: ${existing.model}\n'
        'Versión: ${existing.versionText}\n'
        'Fecha: ${existing.dateText}\n\n'
        '${otherModel ? '⚠ El modelo seleccionado es distinto: $newModel. Verifique que el ID sea correcto.\n\n' : ''}'
        'Si continúa, se reemplazarán estos datos.',
    accept: accept,
    cancel: 'Cancelar',
  );
}

void showSuccess(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    duration: const Duration(seconds: 2),
    behavior: SnackBarBehavior.floating,
    backgroundColor: const Color.fromARGB(255, 76, 175, 79),
  ));
}
