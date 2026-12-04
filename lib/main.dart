import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_libserialport/flutter_libserialport.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        // This is the theme of your application.
        //
        // TRY THIS: Try running your application with "flutter run". You'll see
        // the application has a purple toolbar. Then, without quitting the app,
        // try changing the seedColor in the colorScheme below to Colors.green
        // and then invoke "hot reload" (save your changes or press the "hot
        // reload" button in a Flutter-supported IDE, or press "r" if you used
        // the command line to start the app).
        //
        // Notice that the counter didn't reset back to zero; the application
        // state is not lost during the reload. To reset the state, use hot
        // restart instead.
        //
        // This works for code too, not just values: Most code changes can be
        // tested with just a hot reload.
        colorScheme: .fromSeed(seedColor: Color.fromARGB(255, 31, 78, 121), brightness: Brightness.dark),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: const MyHomePage(title: '(Logo ESP) Grabacion de equipos? Nombre?'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  static const Duration _autoRefreshInterval = Duration(seconds: 3);

  List<SerialPort> _ports = [];
  final List<String> _devices = ["ESP8266", "ESP32", "AT", "Bridge"];
  bool _isLoading = true;
  String? _error;
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _refreshPorts(showLoading: true);

    // Poll available serial ports so plugging/unplugging devices updates the UI.
    _autoRefreshTimer =
        Timer.periodic(_autoRefreshInterval, (_) => _refreshPorts());
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  void _refreshPorts({bool showLoading = false}) {
    if (!mounted) {
      return;
    }

    if (showLoading) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final ports = SerialPort.availablePorts;
      List<SerialPort> usb = [];
      for(int i = 0; i<ports.length;i++){
        var testing = SerialPort(ports[i]);
        if(testing.transport == 1){
          usb.add(testing);
        }
      }
      setState(() {
        _ports = usb;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _ports = [];
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Keep state handling in one place: loading, error, empty, and list.
    final body = switch ((_isLoading, _error, _ports.isEmpty)) {
      (true, _, _) => const Center(child: CircularProgressIndicator()),
      (_, String error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Could not read serial ports.\n$error',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      (_, _, true) => const Center(
        child: Text('No hay micros conectados :('),
      ),
      _ => ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _ports.length,
        itemBuilder: (context, index) {
          final portName = _devices.contains(_ports[index].productName) ? (_ports[index].productName ?? 'Unknown') : "Unknown";
          final logo = _devices.contains(portName) ? portName : "Default";
          return Center(
            child: Card( 
              color: Color.fromARGB(255, 31, 78, 121),
              shape: RoundedRectangleBorder(borderRadius: BorderRadiusGeometry.circular(10)),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context, 
                    MaterialPageRoute(
                      builder: (context) => const Grabacion(title: "Grabacion"),
                    )
                  );
                },
                child: SizedBox(
                  width: 200,
                  height: 300,
                    child:
                    Column(
                      children: [
                        Image.asset('assets/$logo.png', height: 200, width: 150),
                        Text(portName, 
                        style: TextStyle(
                            fontSize: 16, 
                            fontWeight: FontWeight.bold
                          ),
                        ),
                        Text(_ports[index].name ?? 'null'),
                      ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
      ),
      body: body,
    );
  }
}


class Grabacion extends StatefulWidget{
  const Grabacion({super.key, required this.title});

  final String title;

  @override
  State<Grabacion> createState() => _GrabacionState();
  
}

class _GrabacionState extends State<Grabacion>{

  static const List<String> products = ['1720', '1720P', '2311', '2412F', '2412P', '2141', '2140', '1721H', '1723', 'Termostato 4133', 'Termostato 2560', 'Marva'];
  static const double textSize = 16;
  String? selectedProd = '';
  final List<bool> _isSelected = [true, false];
  final List<bool> _marvaBoot = [true, false];
  final List<bool> _marvaMod = [true, false];
  final List<bool> _espPg = [true, false];

  
  @override 

  Widget build(BuildContext context){ //TODO align texts? Popup
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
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

                    if(selectedProd == '2141')  if(selectedProd != '' && selectedProd != 'Marva') Row( //TODO make this work with every 2 mcu device (using classes)
                      spacing: 50,
                      children: [
                        ToggleButtons(
                          isSelected: _espPg,
                          borderRadius: BorderRadius.circular(10),
                          onPressed: (int index){
                            setState(() {
                              for (int i = 0; i < _espPg.length; i++) {
                                _espPg[i] = i == index;
                              }
                            });
                          },
                          constraints: const BoxConstraints(
                            minHeight: 40.0,
                            minWidth: 80.0,
                          ),
                          children: <Widget>[
                            Text('Placa'),
                            Text('Pantalla'),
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
                            enabled: _isSelected[0],
                            decoration: InputDecoration(
                              border: OutlineInputBorder(),
                            ),
                          ), 
                        ),
                      ],
                    ),

                    OutlinedButton(
                      onPressed: (){}, 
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