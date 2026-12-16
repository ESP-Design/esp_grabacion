import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<AuthResponse> signInWithEmailPass(String email, String pass) async {
    return await _supabase.auth.signInWithPassword(email: email, password: pass);
  }

  Future<AuthResponse> signUpWithEmailPass(String email, String pass) async {
    return await _supabase.auth.signUp(email:email, password: pass, emailRedirectTo: 'io.supabase.espgrabacion://login-callback/',);
  }

  Future<void> signOut() async {
    await _supabase.auth.signOut();
  }
}