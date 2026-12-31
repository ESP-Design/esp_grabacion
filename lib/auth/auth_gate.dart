import 'package:flutter/material.dart';
import '../firmware/firmware_gate.dart';
import '../pages/homepage.dart';
import '../pages/login.dart';
import 'auth_service.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    this.authService,
    this.home = const FirmwareGate(child: MyHomePage(title: 'ESP Grabacion')),
  });

  final AuthService? authService;
  final Widget home;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  // Una sola suscripción: Supabase repite todos los eventos anteriores a cada nueva.
  late final Stream<bool> _signedIn = (widget.authService ?? AuthService()).signedInChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _signedIn,
      builder: (context, snapshot) => switch (snapshot.data) {
        null => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
        true => widget.home,
        false => const LoginPage(),
      },
    );
  }
}
