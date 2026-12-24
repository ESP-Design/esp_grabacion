import 'package:flutter/material.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class Buscar extends StatefulWidget {
  const Buscar({super.key});

  @override
  State<Buscar> createState() => _BuscarState();
}

class _BuscarState extends State<Buscar> {
  String _selectedDate = DateFormat('dd/MM/yyyy').format(DateTime.now());
  DateTime? _selectedDateFormatted;
  final List<bool> _isSelected = [true, false];

  final _idController = TextEditingController();
  bool _idValid = true;
  bool _nIdStartup = false;

  Timer? _idDebounce;

  List<Map<String, dynamic>> _items = [];
  bool _isLoading = false;

  void _onIdChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_idDebounce?.isActive ?? false) _idDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _idDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Your code here runs after the user stops typing
      setState(() {
      _idValid = (num.tryParse(query) != null);
      _nIdStartup = query.isNotEmpty;
      });
    });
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
        _selectedDate = DateFormat('dd/MM/yyyy').format(pickedDate);
      });
      _selectedDateFormatted = pickedDate;
    }
  }

  Future<void> retrieveEntries() async {
    setState(() => _isLoading = true);

    try {
      // Replace 'instruments' with your table name
      final data;
      if(_isSelected[0]){
        data = await Supabase.instance.client
            .from('Seguimiento')
            .select('Modelo, "Fecha de grabado", Versión')
            .eq('id', int.tryParse(_idController.text)!);
      }
      else{
        data = await Supabase.instance.client
            .from('Seguimiento')
            .select('id, Modelo, Versión')
            .eq('"Fecha de grabado"', DateFormat('yyyy-MM-dd').format(_selectedDateFormatted!));
      }

      setState(() {
        _items = List<Map<String, dynamic>>.from(data);
      });
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Database error: ${error.message}')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unexpected error occurred')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  } 

  @override

  void dispose() {
    // Always cancel the timer and dispose of the controller to prevent memory leaks
    print("Disposing buscar");
    _idDebounce?.cancel();
    _idController.dispose();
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
            Text('Búsqueda de equipos')]),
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
                ToggleButtons(
                  isSelected: _isSelected,
                  borderRadius: BorderRadius.circular(10),
                  onPressed: (int index){
                    setState(() {
                      for (int i = 0; i < _isSelected.length; i++) {
                        _isSelected[i] = i == index;
                      }
                      _items.clear();
                    });
                  },
                  constraints: const BoxConstraints(
                    minHeight: 40.0,
                    minWidth: 80.0,
                  ),
                  children: <Widget>[
                    Text('Por ID'),
                    Text('Por Fecha'),
                  ], 
                ),

                const SizedBox(height: 12),

                if(_isSelected[0])
                  TextField(
                    controller: _idController,
                    onChanged: _onIdChanged,
                    decoration: InputDecoration(
                      labelText: "ID",
                      alignLabelWithHint: false,
                      filled: true,
                      errorText: _idValid ? null : 'Ingrese solo números'
                    ),
                  ),
                if(!_isSelected[0])    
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
                  onPressed: ((_nIdStartup && _idValid) || !_isSelected[0]) && !_isLoading ? retrieveEntries : null, 
                  child: _isLoading ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ) : const Text("Buscar")
                ),
            
                const SizedBox(height: 12),

                ListView.builder(
                  shrinkWrap: true, // Sizes the list to fit its children
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _items.length,
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Value 1
                            Text(
                              _isSelected[0] ? item['Modelo'] : item['id']?.toString()??'null',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            // Value 2
                            Text(_isSelected[0] ? (item["Fecha de grabado"]?.toString() != null ? DateFormat('dd/MM/yyyy').format(DateTime.parse(item["Fecha de grabado"].toString()).toLocal()) : 'Sin fecha')  : item['Modelo']),
                            const SizedBox(height: 4),
                            // Value 3
                            Text(
                              item['Versión'] ?? 'Sin versión guardada',
                              style: TextStyle(color: Colors.grey[600], fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}