import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Grabacion extends StatefulWidget{
  const Grabacion({super.key, required this.port});

  final String port;

  @override
  State<Grabacion> createState() => _GrabacionState();
  
}

class _GrabacionState extends State<Grabacion>{
  late String _port;
  
  @override

  void initState() {
    super.initState();
    // Use 'widget.' to initialize local state from the passed argument
    _port = widget.port;
    print(_port);
  }

  final TextEditingController _idStr = TextEditingController();
  final TextEditingController _cantStr = TextEditingController();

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
  String? selectedProd = '';
  final List<bool> _isSelected = [true, false];
  final List<bool> _marvaBoot = [true, false];
  final List<bool> _marvaMod = [true, false];

  bool error = false;
  final errStr = StringBuffer();

  Future<void> database(bool auto, String id, String? mod, String port, String? cant) async{
    String final_mod = mod ?? ' '; 
    if(auto){
      final newid = await Supabase.instance.client.from('Seguimiento').select('id').order('id', ascending: false).limit(1);
      final int final_id = newid[0]['id'] + 1;
      print(final_id);

      final process = await Process.start(
        'python',
        ['-u', './lib/script/grabar.py', final_mod, final_id.toString(), port, cant ?? '1'], // -u = unbuffered output (important, see below)
      );

      process.stdout //TODO progress indicator, center widget?
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) async {
        print('PY: $line');
        if (line.contains('continue?')) {       // match your script's prompt
          final answer = 'await askUserSomehow()';//TODO Popup  // e.g. showDialog in Flutter
          process.stdin.writeln(answer);
        }
        if(line.contains('True') && mounted){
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
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      // Perform action here
                      Navigator.of(context).pop();
                    },
                    child: const Text('Confirm'),
                  ),
                ],
              );
            },
          );
          error = false;
          errStr.clear();
        }
        if(error){
          errStr.write(line+"\n");
        }
        if(line.contains('False') && mounted){
          error = true;
        }
        });

      process.stderr.transform(utf8.decoder).listen((e) => print('ERR: $e'));

      final code = await process.exitCode;
      print(id);
    }
  }

  
  @override 

  Widget build(BuildContext context){ //TODO align texts? Popup
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Center(
        child: Row( //Row1 device settings, program, etc. Row2 output, id, progress bar, serial monitor, etc
          children: [
            Card(
              color: Color.fromARGB(255, 31, 78, 121),
              shape: RoundedRectangleBorder(borderRadius: BorderRadiusGeometry.circular(10)),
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
                          menuHeight: 500, //TODO make this adaptive to screen size?
                          dropdownMenuEntries: [
                            for (var prod in products)
                              DropdownMenuEntry(value: prod, label: prod)
                          ],
                          onSelected: (String? value){
                            setState(() => selectedProd = value);
                          },
                        ),
                      ],
                    ),

                    if(selectedProd != '' && selectedProd != 'Marva') Row(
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

                    if(selectedProd == 'Marva') Row(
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
                      onPressed: (){database(_isSelected[0], _idStr.text, modelos[selectedProd], _port, _cantStr.text);}, //TODO Grabar Id manual
                      child: Text('Grabar'),
                    )

                  ],
                ),
              )
            )
          ],
        )
      )
    );
  }
}