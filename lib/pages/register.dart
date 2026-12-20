import 'package:esp_grabacion/auth/auth_service.dart';
import 'package:flutter/material.dart';
import 'dart:async';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  
  final authService = AuthService();

  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  final _confirmPassController = TextEditingController();

  Timer? _regEmailDebounce;
  Timer? _regPassDebounce;
  Timer? _confDebounce;

  bool _regEmailValid = true;
  bool _regPassValid = true;
  bool _confValid = true;

  bool _nEmailEmpty = false;
  bool _nPassEmpty = false;
  bool _nConfEmpty = false;


  void signUp() async{
    final email = _emailController.text;
    final pass = _passController.text;

    try {
      await authService.signUpWithEmailPass(email, pass);

      Navigator.pop(context);
    }
    catch(e){
      if(mounted){
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error:  $e")));
      }
    }
  }

  bool passHidden = true;
  bool confHidden = true;

  void _onEmailChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_regEmailDebounce?.isActive ?? false) _regEmailDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _regEmailDebounce = Timer(const Duration(milliseconds: 500), () {
      // Your code here runs after the user stops typing
      if (!mounted) return;

      setState(() {
        _regEmailValid = query.contains("@espdesign.com.ar");
        _nEmailEmpty = query.isNotEmpty;
      });
    });
  }

  void _onPassChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_regPassDebounce?.isActive ?? false) _regPassDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _regPassDebounce = Timer(const Duration(milliseconds: 500), () {
      // Your code here runs after the user stops typing
      if (!mounted) return;

      setState(() {
        _regPassValid = query.length >= 6;
        _nPassEmpty = query.isNotEmpty;
      });
    });
  }

  void _onConfChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_confDebounce?.isActive ?? false) _confDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _confDebounce = Timer(const Duration(milliseconds: 500), () {
      // Your code here runs after the user stops typing
      if (!mounted) return;
      setState(() {
        _confValid = query == _passController.text;
        _nConfEmpty = query.isNotEmpty;
      });
    });
  }

  @override
  void dispose() {
    // Always cancel the timer and dispose of the controller to prevent memory leaks
    print("Disposing register");
    _regEmailDebounce?.cancel();
    _regPassDebounce?.cancel();
    _confDebounce?.cancel();
    _emailController.dispose();
    _passController.dispose();
    _confirmPassController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    
    return Scaffold(
      appBar: AppBar(title: const Text("Registrarse")),
      body: Center(
        child: SizedBox(
          width: 450,
          height: 600,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Color.fromARGB(255, 31, 78, 121),
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                  child: SizedBox(
                    height: 200,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: Color.fromARGB(255, 243, 244, 245),
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      child: Image.asset('assets/esp1.png')
                    )
                  ),
                ),
                
                SizedBox(
                  height: 300,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 50),
                    children: [
                      TextField(
                        controller: _emailController,
                        onChanged: _onEmailChanged,
                        decoration: InputDecoration(
                          labelText: "Email",
                          alignLabelWithHint: false,
                          filled: true,
                          errorText: _regEmailValid ? null : 'Use una dirección @espdesign.com.ar'
                        ),
                      ),

                      const SizedBox(height: 12),
                  
                      TextField(
                        controller: _passController,
                        obscureText: passHidden,
                        onChanged: _onPassChanged,
                        decoration: InputDecoration(
                          labelText: "Contraseña",
                          errorText: _regPassValid ? null : 'La contraseña debe tener 6 dígitos o más',
                          suffixIcon: IconButton(
                            icon: Icon(passHidden
                                ? Icons.visibility
                                : Icons.visibility_off),
                            onPressed: () {
                              setState(
                                () {
                                  passHidden = !passHidden;
                                },
                              );
                            },
                          ),
                          alignLabelWithHint: false,
                          filled: true,
                        ),
                        keyboardType: TextInputType.visiblePassword,
                      ),

                      const SizedBox(height: 12),
                  
                      TextField(
                        controller: _confirmPassController,
                        obscureText: confHidden,
                        onChanged: _onConfChanged,
                        decoration: InputDecoration(
                          labelText: "Confirmar Contraseña",
                          errorText: _confValid ? null : 'Las contraseñas no coinciden',
                          suffixIcon: IconButton(
                            icon: Icon(confHidden
                                ? Icons.visibility
                                : Icons.visibility_off),
                            onPressed: () {
                              setState(
                                () {
                                  confHidden = !confHidden;
                                },
                              );
                            },
                          ),
                          alignLabelWithHint: false,
                          filled: true,
                        ),
                        keyboardType: TextInputType.visiblePassword,
                      ),
                  
                      const SizedBox(height: 12),
                  
                      ElevatedButton(
                        onPressed: (_nEmailEmpty && _nPassEmpty && _nConfEmpty && _regEmailValid && _regPassValid && _confValid) ? signUp : null,
                        child: const Text("Registrarse")
                      ),
                  
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}