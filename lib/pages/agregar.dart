import 'package:flutter/material.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import '../devices/device_records.dart';
import '../flashing/flash_batch.dart' show parsePositive;
import 'dialogs.dart';

class Agregar extends StatefulWidget {
  const Agregar({super.key, this.records = const SupabaseDeviceRecords()});

  final DeviceRecords records;

  @override
  State<Agregar> createState() => _AgregarState();
}

class _AgregarState extends State<Agregar> {
  String _selectedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());

  Timer? _idDebounce;
  Timer? _modDebounce;
  Timer? _versionDebounce;

  final _idController = TextEditingController();
  final _modController = TextEditingController();
  final _versionController = TextEditingController();

  bool _idValid = true;
  bool _modValid = true;
  bool _versionValid = true;

  bool _nIdStartup = false;
  bool _saving = false;
  bool _loadingId = false;

  void _onIdChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_idDebounce?.isActive ?? false) _idDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _idDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Your code here runs after the user stops typing
      setState(() {
      _idValid = (parsePositive(query) != null);
      _nIdStartup = query.isNotEmpty;
      });
    });
  }

  /// Carga el próximo ID libre, el mismo que usaría la grabación automática.
  Future<void> _loadNewId() async{
    setState(() => _loadingId = true);
    try {
      final id = await widget.records.nextId();
      if(!mounted) return;
      _idDebounce?.cancel(); // una validación pendiente sería del texto anterior
      setState(() {
        _idController.text = id.toString();
        _idValid = true;
        _nIdStartup = true;
      });
    } catch (e) {
      if(mounted) await showChoice(context, title: 'No se pudo obtener un ID nuevo', message: e.toString(), accept: 'Ok');
    } finally {
      if(mounted) setState(() => _loadingId = false);
    }
  }

  void _onModChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_modDebounce?.isActive ?? false) _modDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _modDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Your code here runs after the user stops typing
      setState(() {
      _modValid = query.isNotEmpty;
      });
    });
  }

  void _onVersionChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_versionDebounce?.isActive ?? false) _versionDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _versionDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Your code here runs after the user stops typing
      setState(() {
      _versionValid = query.isNotEmpty;
      });
    });
  }

  /// Falso si el operador decidió no modificar un equipo que ya estaba registrado.
  Future<bool> _save(DeviceRecord record) async{
    final existing = await widget.records.find(record.id);
    if(existing == null){
      await widget.records.add(record);
      return true;
    }
    if(!mounted || !await confirmExistingId(context, existing, newModel: record.model, accept: 'Actualizar')) return false;
    await widget.records.update(record);
    return true;
  }

  Future <void> registerDevice() async{
    // Los campos se validan con demora: el texto pudo cambiar después de habilitar el botón
    final id = parsePositive(_idController.text);
    if(id == null){
      setState(() => _idValid = false);
      return;
    }

    setState(() => _saving = true);
    try {
      final saved = await _save(DeviceRecord(
        id: id,
        model: _modController.text,
        version: _versionController.text,
        date: DateTime.parse(_selectedDate),
      ));
      if(saved && mounted){
        showSuccess(context, "Equipo registrado");
        _idController.clear();
        _modController.clear();
        _versionController.clear();
      }
    } catch (e) {
      if(mounted) await showChoice(context, title: 'No se pudo registrar el equipo', message: e.toString(), accept: 'Ok');
    } finally {
      if(mounted) setState(() => _saving = false);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2025),
      lastDate: DateTime.now(),
    );

    if (pickedDate != null){ //if the user has selected a date
      setState(() {
        // we format the selected date and assign it to the state variable
        _selectedDate = DateFormat('yyyy-MM-dd').format(pickedDate);
      });
    }
  }

  @override

  void dispose() {
    // Always cancel the timer and dispose of the controller to prevent memory leaks
    print("Disposing agregar");
    _idDebounce?.cancel();
    _modDebounce?.cancel();
    _versionDebounce?.cancel();
    _idController.dispose();
    _modController.dispose();
    _versionController.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Row(
          spacing: 10,
          children:[
            Image.asset('assets/esp.png', height: 40, width: 200),
            Text('Registro manual de equipos')]),
      ),
      body: Center(
        child: SizedBox(
          width: 450,
          height: 600,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color.fromARGB(255, 31, 78, 121),
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 50),
              children: [
                TextField(
                  controller: _idController,
                  onChanged: _onIdChanged,
                  decoration: InputDecoration(
                    labelText: "ID",
                    alignLabelWithHint: false,
                    filled: true,
                    errorText: _idValid ? null : 'Ingrese solo números',
                    suffixIcon: TextButton.icon(
                      onPressed: (_loadingId || _saving) ? null : _loadNewId,
                      icon: const Icon(Icons.add),
                      label: const Text('Nuevo ID'),
                    ),
                  ),
                ),
                        
                const SizedBox(height: 12),
                        
                TextField(
                  controller: _modController,
                  onChanged: _onModChanged,
                  decoration: InputDecoration(
                    labelText: "Modelo",
                    alignLabelWithHint: false,
                    filled: true,
                    errorText: _modValid ? null : 'Ingrese un modelo'
                  ),
                ),
            
                const SizedBox(height: 12),
                        
                TextField(
                  controller: _versionController,
                  onChanged: _onVersionChanged,
                  decoration: InputDecoration(
                    labelText: "Versión",
                    alignLabelWithHint: false,
                    filled: true,
                    errorText: _versionValid ? null : 'Ingrese una versión'
                  ),
                ),
                        
                const SizedBox(height: 12),
                        
                Row(
                  children: [
                    const Text("Fecha de Grabación:"),
                        
                    SizedBox(width: 40),
                        
                    SizedBox(
                      width: 150,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            border: Border(
                              top: BorderSide(width: 1.5, color: colorScheme.outline),
                              left: BorderSide(width: 1.5, color: colorScheme.outline),
                              right: BorderSide(width: 1.5, color: colorScheme.outline),
                              bottom: BorderSide(width: 1.5, color: colorScheme.outline),
                            ),
                            borderRadius: BorderRadius.all(Radius.circular(5))
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: <Widget>[
                              InkWell(
                                child: Text(
                                    _selectedDate,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Color(0xFFFFFFFF))
                                ),
                                onTap: (){
                                  _selectDate(context);
                                },
                              ),
                              IconButton(
                                icon: Icon(Icons.calendar_today),
                                tooltip: 'Tap to open date picker',
                                onPressed: () {
                                  _selectDate(context);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                        
                SizedBox(height: 12),
                        
                ElevatedButton(
                  onPressed: (!_saving && _modValid && _nIdStartup && _idValid && _versionValid) ? registerDevice : null, 
                  child: const Text("Registrar dispositivo")
                ),
            
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}