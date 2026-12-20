import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_libserialport/flutter_libserialport.dart';
import 'package:esp_grabacion/auth/auth_service.dart';
import '../pages/grabacion.dart';
import '../pages/agregar.dart';


class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final authService = AuthService();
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

  

  void logout() async{
    await authService.signOut();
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
        if(testing.transport == 0){ // Change this to 0 if there are no available com ports to use for testing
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
      _ => Center(
        child:ListView.builder(
          shrinkWrap: true,
          scrollDirection: Axis.horizontal,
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
                        builder: (context) => Grabacion(port: _ports[index].name ?? 'null'),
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
      )
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Row(
          spacing: 10,
          children:[
            Image.asset('assets/esp.png', height: 40, width: 200),
            Text('Grabación de equipos')]),
      ),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero, // Removes default top status bar padding
          children: [
            DrawerHeader(
            decoration: BoxDecoration(color: Color.fromARGB(255, 31, 78, 121)),
              child: SizedBox(
                width: 100,
                height: 50,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color.fromARGB(255, 243, 244, 245),
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  child: Image.asset('assets/esp1.png')
                ),
              )
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text("Registrar dispositivo"),
              onTap: () {
                Navigator.push(
                  context, 
                  MaterialPageRoute(
                    builder: (context) => Agregar(),
                  )
                );
              }, //TODO agregar dispositivo
            ),

            ListTile(
              leading: const Icon(Icons.search),
              title: const Text("Buscar dispositivo"),
              onTap: null, //TODO buscar id
            ),

            ListTile(
              leading: const Icon(Icons.line_axis_rounded),
              title: const Text("Estadísiticas de grabción"),
              onTap: null, //TODO stats
            ),

            ListTile(
              leading: const Icon(Icons.exit_to_app),
              title: const Text('Cerrar Sesión'),
              onTap: logout,
            ),
          ],
        ),
      ),
      body: body,
    );
  }
}