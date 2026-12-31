import 'dart:async';
import 'package:flutter/material.dart';
import '../devices/device_records.dart';
import '../firmware/firmware_store.dart';
import '../flashing/flash_batch.dart';
import '../flashing/script_flasher.dart';
import '../modelos.dart';
import 'dialogs.dart';

class Grabacion extends StatefulWidget{
  const Grabacion({
    super.key,
    required this.port,
    this.records = const SupabaseDeviceRecords(),
    this.store,
    this.flash,
  });

  final String port;
  final DeviceRecords records;

  final FirmwareStore? store;
  final FlashDevice? flash;

  @override
  State<Grabacion> createState() => _GrabacionState();
  
}

class _GrabacionState extends State<Grabacion> implements FlashOperator{
  late String _port;

  bool _isLoading = false;
  bool _anyRegistered = false;
  String _flashingName = '';
  String _flashingModel = '';
  
  
  @override

  void initState() {
    super.initState();
    _port = widget.port;
  }

  final TextEditingController _idStr = TextEditingController();
  final TextEditingController _cantStr = TextEditingController();
  final TextEditingController _prodController = TextEditingController();

  static const double textSize = 16;
  String? _selectedProd = '';
  final List<bool> _isSelected = [true, false];
  final List<bool> _marvaBoot = [true, false];
  final List<bool> _marvaMod = [true, false];

  String? get _model => modelos[_selectedProd];
  bool get _auto => _isSelected[0];
  int? get _manualId => parsePositive(_idStr.text);
  int? get _count => _cantStr.text.trim().isEmpty ? null : parsePositive(_cantStr.text);
  bool get _canFlash => !_isLoading && _model != null && (_auto ? _count : _manualId) != null;

  Timer? _cantDebounce;
  bool _nCantInit = false;


  void _onCantChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_cantDebounce?.isActive ?? false) _cantDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _cantDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Your code here runs after the user stops typing
      setState(() {
      _nCantInit = query.isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    _idStr.dispose();
    _cantStr.dispose();
    _prodController.dispose();
    _cantDebounce?.cancel();
    super.dispose();
  }

  @override
  Future<bool> confirmFlash(int id, {required bool warnOthers}) async{
    if(!mounted) return false;
    return showChoice(
      context,
      title: 'Grabar $_flashingName id $id?',
      message: 'Si el micro es esp8266, mantenga presionado el botón de configuración'
        '${warnOthers ? '\n\n⚠ Asegúrese de que nadie más esté grabando equipos al mismo tiempo: dos equipos podrían quedar con el mismo ID.' : ''}',
      accept: 'Ok',
      cancel: 'Cancelar',
    );
  }

  @override
  Future<bool> confirmReflash(DeviceRecord existing) async{
    if(!mounted) return false;
    return confirmExistingId(context, existing, newModel: _flashingModel, accept: 'Regrabar');
  }

  @override
  Future<void> flashFailed(int id, String error) => _showMessage('Error al grabar el id $id', error);

  @override
  Future<void> idTaken(int id) => _showMessage('ID $id ya registrado',
    'Otro equipo se registró con este ID mientras se grababa este. El registro existente no se modificó. Vuelva a grabar este equipo con otro ID.');

  @override
  Future<bool> registrationFailed(DeviceRecord record, Object error, {required bool reflash}) async{
    if(!mounted) return false;
    return showChoice(
      context,
      title: reflash ? 'Equipo regrabado sin actualizar el registro' : 'Equipo grabado sin registrar',
      message: 'ID: ${record.id}\nModelo: ${record.model}\nVersión: ${record.versionText}\nFecha: ${record.dateText}\n\n$error'
        '${reflash ? '\n\nSi sale, anote estos datos para corregir el registro a mano.' : ''}',
      accept: 'Reintentar',
      // Un equipo nuevo sin registrar dejaría su ID libre para otro: solo se puede reintentar.
      cancel: reflash ? 'Salir' : null,
    );
  }

  @override
  void registered(DeviceRecord record){
    _anyRegistered = true;
    if(mounted) showSuccess(context, 'Equipo grabado y registrado: ID ${record.id}');
  }

  Future<void> _showMessage(String title, String message) async{
    if(mounted) await showChoice(context, title: title, message: message, accept: 'Ok');
  }

  Future<void> _startFlashing() async{
    final model = _model!;
    final auto = _auto;
    final count = _count;
    final id = _manualId;
    _flashingName = _selectedProd!;
    _flashingModel = model;
    _anyRegistered = false;

    setState(() => _isLoading = true);
    try {
      final store = widget.store ?? FirmwareStore.local();
      final version = store.installedVersion(model);
      if(version == null){
        return await _showMessage('Error', 'No hay firmware descargado para este modelo');
      }
      final batch = FlashBatch(
        records: widget.records,
        flash: widget.flash ?? ({required model, required id, required port}) =>
          flashWithScript(dataDir: store.dir, model: model, id: id, port: port),
        operator: this,
        model: model,
        version: version,
        port: _port,
      );
      auto ? await batch.runAutomatic(count!) : await batch.runManual(id!);
    } catch (e) {
      await _showMessage('Error', e.toString());
    } finally {
      if(mounted){
        setState(() {
          _isLoading = false;
          if(_anyRegistered){
            _idStr.clear();
            _cantStr.clear();
            _nCantInit = false;
            _prodController.clear();
            _selectedProd = null;
          }
        });
      }
    }
  }

  
  @override 

  Widget build(BuildContext context){
    return PopScope(
      canPop: !_isLoading,
      child: Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Row(
          spacing: 10,
          children:[
            Image.asset('assets/esp.png', height: 40, width: 200),
            Text('Grabación de equipos')]),
      ),
      body: Center(
        child: SizedBox(
          height: 600,
          width: 450,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color.fromARGB(255, 31, 78, 121),
              borderRadius: BorderRadiusGeometry.circular(10)
            ),
            child: Padding(
              padding: const EdgeInsets.all(25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 25,
                children: [
                  Row(
                    spacing: 50,
                    children: [
                      Text(
                        "Modelo:",
                        style: TextStyle(
                          fontSize: textSize,
                          fontWeight: FontWeight.bold
                        ),
                      ),
                      DropdownMenu(
                        controller: _prodController,
                        menuHeight: 500,
                        dropdownMenuEntries: [
                          for (var prod in modelos.keys)
                            DropdownMenuEntry(value: prod, label: prod)
                        ],
                        onSelected: (String? value){
                          setState(() => _selectedProd = value);
                        },
                      ),
                    ],
                  ),
          
                  if(_selectedProd != '' && _selectedProd != 'Marva') Row(
                    spacing: 50,
          
                    children: [
                      Text(
                        'ID',
                        style: TextStyle(
                          fontSize: textSize,
                          fontWeight: FontWeight.bold
                        ),
                      ),
          
                      ToggleButtons(
                        isSelected: _isSelected,
                        borderRadius: BorderRadius.circular(10),
                        onPressed: (int index){
                          setState(() {
                            for (int i = 0; i < _isSelected.length; i++) {
                              _isSelected[i] = i == index;
                            }
                          });
                        },
                        constraints: const BoxConstraints(
                          minHeight: 40.0,
                          minWidth: 80.0,
                        ),
                        children: <Widget>[
                          Text('Automática'),
                          Text('Manual'),
                        ], 
                      ),
          
                      SizedBox(
                        width: 100,
                        child: TextField(
                          controller: _idStr,
                          enabled: _isSelected[1],
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            border: OutlineInputBorder(),
                            labelText: 'ID',
                            errorText: !_auto && _idStr.text.isNotEmpty && _manualId == null ? 'Id inválida' : null
                          ),
                        ), 
                      ),
                    ],
                  ),
          
                  if(_selectedProd == 'Marva') Row(
                    spacing: 25,
                    children: [
                      ToggleButtons(
                        isSelected: _marvaBoot,
                        borderRadius: BorderRadius.circular(10),
                        onPressed: (int index){
                          setState(() {
                            for (int i = 0; i < _marvaBoot.length; i++) {
                              _marvaBoot[i] = i == index;
                            }
                          });
                        },
                        constraints: const BoxConstraints(
                          minHeight: 40.0,
                          minWidth: 80.0,
                        ),
                        children: <Widget>[
                          Text('Bootloader'),
                          Text('Programa'),
                        ], 
                      ),
          
                      if (_marvaBoot[1]) ToggleButtons(
                        isSelected: _marvaMod,
                        borderRadius: BorderRadius.circular(10),
                        onPressed: (int index){
                          setState(() {
                            for (int i = 0; i < _marvaMod.length; i++) {
                              _marvaMod[i] = i == index;
                            }
                          });
                        },
                        constraints: const BoxConstraints(
                          minHeight: 40.0,
                          minWidth: 80.0,
                        ),
                        children: <Widget>[
                          Text('Bomba'),
                          Text('Guillotina'),
                        ], 
                      ),
                    ],
                  ), 
          
                  Row(
                    spacing: 25,
                    children: [
                      Text(
                        'Cantidad a grabar',
                        style: TextStyle(
                          fontSize: textSize,
                          fontWeight: FontWeight.bold
                        ),
                      ),
          
                      SizedBox(
                        width: 200,
                        child: TextField(
                          controller: _cantStr,
                          enabled: _isSelected[0],
                          onChanged: _onCantChanged,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(),
                            errorText: _auto && _count == null && _nCantInit ? 'Ingrese una cantidad > a 0' : null
                          ),
                        ), 
                      ),
                    ],
                  ),
          
                  OutlinedButton(
                    onPressed: _canFlash ? _startFlashing : null,
                    child: _isLoading ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ) : Text('Grabar'),
                  )
          
                ],
              ),
            )
          ),
        )
      )
    ));
  }
}