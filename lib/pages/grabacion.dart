import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class Grabacion extends StatefulWidget{
  const Grabacion({super.key, required this.port});

  final String port;

  @override
  State<Grabacion> createState() => _GrabacionState();
  
}

class _GrabacionState extends State<Grabacion>{
  late String _port;

  bool _isLoading = false;
  bool _done = false;
  int _flashedId = 0;
  
  
  @override

  void initState() {
    super.initState();
    // Use 'widget.' to initialize local state from the passed argument
    _port = widget.port;
    print(_port);
  }

  final TextEditingController _idStr = TextEditingController();
  final TextEditingController _cantStr = TextEditingController();
  final TextEditingController _prodController = TextEditingController();

  static const List<String> products = [
  '0401',
  '0902',
  '1720',
  '1720K',
  '1720P',
  '1721',
  '1723',
  '2140',
  '2141',
  '2311',
  '2311PA',
  '2408',
  '2412',
  '2412F',
  '2412P',
  'Combistato',
  'Contador',
  'Monofasico',
  'PT100',
  'Termohigrostato',
  'Termostato 2560',
  'Termostato 4133',
  'Trifásico',
  ];

  final Map<String, String> modelos = {
    '0401':'CXDA-0401',
    '0902':'DXT-0902',
    '1720':'DXT-1720',
    '1720K':'DXT-1720K',
    '1720P':'DXT-1720',
    '1721':'DXT-1721',
    '1723':'DXT-1723',
    '2140':'DXT-2140',
    '2141':'DXT-2141',
    '2311':'DXT-2311',
    '2311PA':'DXT-2311PA',
    '2408':'DXT-2408',
    '2412':'DXT-2412',
    '2412F':'DXT-2412F',
    '2412P':'DXT-2412P',
    'Combistato':'CXM-2560',
    'Contador':'Contador',
    'Monofasico':'Monofasico',
    'PT100':'DXT-1101',
    'Termohigrostato':'THW-0404',
    'Termostato 2560':'TXRW-2560',
    'Termostato 4133':'TXRW-4133',
    'Trifásico':'Trifasico',
  };

  static const double textSize = 16;
  String? _selectedProd = '';
  final List<bool> _isSelected = [true, false];
  final List<bool> _marvaBoot = [true, false];
  final List<bool> _marvaMod = [true, false];

  bool error = false;
  final errStr = StringBuffer();

  Future <void> registerDevice(String id, String mod, String fec, String ver) async{
    await Supabase.instance.client.from('Seguimiento').insert(
      {
        'id' : int.tryParse(id)!, 
        'Modelo' : mod,
        'Fecha de grabado' : fec,
        'Versión': ver
      }
    );

    if(mounted){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text("Equipo registrado"),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Color.fromARGB(255, 76, 175, 79)
      ));
    }
  }

  Future<void> database(bool auto, String id, String? mod, String port, String? cant) async{
    final newId;
    setState(() => _isLoading = true);
    String finalMod = mod ?? ' '; 
    if(auto){
      newId = await Supabase.instance.client.from('Seguimiento').select('id').order('id', ascending: false).limit(1);
      final int finalId = newId[0]['id'] + 1;

      final process = await Process.start(
        'python',
        ['-u', './lib/script/grabar.py', finalMod, finalId.toString(), port, cant ?? '1'], // -u = unbuffered output (important, see below)
      );

      process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) async {
        print('PY: $line');
        if (line.contains('continue?') && mounted) {
          int nextId = _flashedId == 0 ? newId[0]['id'] + 1 : _flashedId + 1;       // match your script's prompt
          showDialog(
            context: context,
            barrierDismissible: true, // Tap outside to close
            builder: (BuildContext context) {
              return AlertDialog(
                title: Text('Grabar $finalMod id $nextId?'),
                content: Text("Si el micro es esp8266, mantenga presionado el botón de configuración"),
                actions: [
                  ElevatedButton(
                    onPressed: () {
                      process.stdin.writeln('');
                      Navigator.of(context).pop();
                    },
                    child: const Text('Ok'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      process.stdin.writeln('exit');
                      Navigator.of(context).pop();
                    },
                    child: const Text('Cancelar'),
                  ),
                ],
              );
            },
          );
        }
        if(_done){
          _flashedId = int.tryParse(line) ?? -1;
          (_flashedId != -1) ? registerDevice(_flashedId.toString(), finalMod, DateFormat('yyyy-MM-dd').format(DateTime.now()), null) : null; //! version number
          _done = false;
          setState(() {
            _idStr.clear();
            _cantStr.clear();
            _prodController.clear();
            _selectedProd = null;
            
          });
        }
        if(line.contains('True') && mounted){
          _done = true;
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Equipo grabado"),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            backgroundColor: Color.fromARGB(255, 76, 175, 79)
          ));
        }
        if(error && line.contains('???') && mounted){
          String code = errStr.toString();
          showDialog(
            context: context,
            barrierDismissible: true, // Tap outside to close
            builder: (BuildContext context) {
              return AlertDialog(
                title: const Text('Error'),
                content: Text(code),
                actions: [
                  ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    child: const Text('Ok'),
                  ),
                ],
              );
            },
          );
          error = false;
          errStr.clear();
        }
        if(error){
          errStr.write('$line\n');
        }
        if(line.contains('False') && mounted){
          error = true;
        }
        });

      final code = await process.exitCode;
      if(!code.isNaN){
        _flashedId = 0;
        setState(() => _isLoading = false);
      }
    }
  }

  
  @override 

  Widget build(BuildContext context){
    return Scaffold(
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
                        menuHeight: 500, //TODO make this adaptive to screen size?
                        dropdownMenuEntries: [
                          for (var prod in products)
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
                          decoration: InputDecoration(
                            border: OutlineInputBorder(),
                            labelText: 'ID'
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
                        width: 50,
                        child: TextField(
                          controller: _cantStr,
                          enabled: _isSelected[0],
                          decoration: InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                        ), 
                      ),
                    ],
                  ),
          
                  OutlinedButton(
                    onPressed: (){database(_isSelected[0], _idStr.text, modelos[_selectedProd], _port, _cantStr.text);}, //TODO Grabar Id manual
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
    );
  }
}