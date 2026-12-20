import 'package:esp_grabacion/auth/auth_service.dart';
import 'package:esp_grabacion/pages/register.dart';
import 'package:flutter/material.dart';
import 'dart:async';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _loginPageState();
}

class _loginPageState extends State<LoginPage>{
  final authService = AuthService();

  final _emailController = TextEditingController();
  final _passController = TextEditingController();

  Timer? _emailDebounce;
  Timer? _passDebounce;

  bool _emailValid = true;
  bool _nEmailStartup = false;
  bool _nPassStartup = false;

  void login() async{
    final email = _emailController.text;
    final pass = _passController.text;

    try {
      await authService.signInWithEmailPass(email, pass);
    }
    catch(e){
      if(mounted){
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error:  $e")));
      }
    }
  }

  bool passHidden = true;

  void _onEmailChanged(String query) {
    // Cancel the previous timer if the user is still typing
    if (_emailDebounce?.isActive ?? false) _emailDebounce!.cancel();

    // Start a new timer (e.g., 500 milliseconds)
    _emailDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      // Your code here runs after the user stops typing
      setState(() {
      _emailValid = query.contains("@espdesign.com.ar");
      _nEmailStartup = query.isNotEmpty;
      });
    });
  }

  void _onPassChanged(String query) {
    setState(() {
      _nPassStartup = query.isNotEmpty;
    });
  }

  @override
  void dispose() {
    // Always cancel the timer and dispose of the controller to prevent memory leaks
    print("Disposing login");
    _emailDebounce?.cancel();
    _passDebounce?.cancel();
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                          errorText: _emailValid ? null : 'Use una dirección @espdesign.com.ar'
                        ),
                      ),

                      SizedBox(height: 12),
                  
                      TextField(
                        controller: _passController,
                        obscureText: passHidden,
                        onChanged: _onPassChanged,
                        onSubmitted:(value){login();},
                        decoration: InputDecoration(
                          labelText: "Contraseña",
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
                  
                      ElevatedButton(
                        onPressed: (_nPassStartup && _nEmailStartup && _emailValid) ? login : null, 
                        child: const Text("Iniciar sesión")
                      ),
                  
                      const SizedBox(height: 12),
                  
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context, 
                          MaterialPageRoute(builder: (context) => const RegisterPage(),
                        )),
                        child: Center(child: const Text("Registrarse")),
                      )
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