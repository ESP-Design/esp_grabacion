import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  AuthService({GoTrueClient? auth}) : _override = auth;

  final GoTrueClient? _override;
  GoTrueClient get _auth => _override ?? Supabase.instance.client.auth;

  /// Si hay una sesión iniciada. Solo emite cuando eso cambia.
  ///
  /// Supabase informa un corte de conexión al renovar el token como un error, pero la
  /// sesión sigue abierta; si la sesión realmente terminó, lo avisa con otro evento.
  Stream<bool> signedInChanges() => _auth.onAuthStateChange
      .transform(StreamTransformer<AuthState, bool>.fromHandlers(
        handleData: (state, sink) => sink.add(state.session != null),
        handleError: (_, _, sink) => sink.add(_auth.currentSession != null),
      ))
      .distinct();

  Future<AuthResponse> signInWithEmailPass(String email, String pass) async {
    return await _auth.signInWithPassword(email: email, password: pass);
  }

  Future<AuthResponse> signUpWithEmailPass(String email, String pass) async {
    return await _auth.signUp(email:email, password: pass, emailRedirectTo: 'io.supabase.espgrabacion://login-callback/',);
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}
