import 'package:esp_grabacion/auth/auth_service.dart';
import 'package:flutter/material.dart';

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

  void signUp() async{
    final email = _emailController.text;
    final pass = _passController.text;
    final conf = _confirmPassController.text;

    if(!email.contains("@espdesign.com.ar")){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Email no permitido, por favor use una dirección @espdesign.com.ar")));
      return;
    }

    if(pass != conf){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Las contraseñas no coinciden")));
      return;
    }

    if(pass.isEmpty){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Ingrese una contraseña")));
    }

    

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

  @override
  Widget build(BuildContext context) {
    
    return Scaffold(
      appBar: AppBar(title: const Text("Registrarse")),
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

          TextField(
            controller: _confirmPassController,
            obscureText: confHidden,
            decoration: InputDecoration(
              labelText: "Confirmar Contraseña",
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
            onPressed: signUp, 
            child: const Text("Registrarse")
          ),

        ],
      ),
    );
  }
}