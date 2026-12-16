import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  Future<void> database() async{
    final newid = await Supabase.instance.client.from('Seguimiento').select('id').order('id', ascending: false).limit(1);
    final int id = newid[0]['id'];
    print(id);
  }

  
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
                      onPressed: database, //TODO Grabar 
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