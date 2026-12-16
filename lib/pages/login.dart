import 'package:esp_grabacion/auth/auth_service.dart';
import 'package:esp_grabacion/pages/register.dart';
import 'package:flutter/material.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _loginPageState();
}

class _loginPageState extends State<LoginPage>{
  final authService = AuthService();

  final _emailController = TextEditingController();
  final _passController = TextEditingController();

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 50),
        children: [
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(
              labelText: "Email",
              alignLabelWithHint: false,
              filled: true,
            ),
          ),

          TextField(
            controller: _passController,
            obscureText: passHidden,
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
            onPressed: login, 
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
    );
  }
}