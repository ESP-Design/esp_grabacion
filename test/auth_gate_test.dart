import 'dart:async';

import 'package:esp_grabacion/auth/auth_gate.dart';
import 'package:esp_grabacion/auth/auth_service.dart';
import 'package:esp_grabacion/pages/login.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakeAuth implements GoTrueClient {
  final events = StreamController<AuthState>();

  @override
  Session? currentSession;

  @override
  Stream<AuthState> get onAuthStateChange => events.stream;

  void emit(AuthChangeEvent event, {required bool signedIn}) {
    currentSession = signedIn
        ? Session(
            accessToken: 'x',
            tokenType: 'bearer',
            user: const User(
              id: '1', appMetadata: {}, userMetadata: {}, aud: '', createdAt: '',
            ),
          )
        : null;
    events.add(AuthState(event, currentSession));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Cuenta cuántas veces se crea, como la búsqueda de firmware.
class CountingHome extends StatefulWidget {
  const CountingHome({super.key, required this.onCreate});
  final VoidCallback onCreate;

  @override
  State<CountingHome> createState() => _CountingHomeState();
}

class _CountingHomeState extends State<CountingHome> {
  @override
  void initState() {
    super.initState();
    widget.onCreate();
  }

  @override
  Widget build(BuildContext context) => const Text('home');
}

void main() {
  late FakeAuth auth;
  late int created;

  setUp(() {
    auth = FakeAuth();
    created = 0;
  });

  Future<void> open(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        home: AuthGate(
          authService: AuthService(auth: auth),
          home: CountingHome(onCreate: () => created++),
        ),
      ));

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  testWidgets('a dropped connection does not restart the firmware check', (tester) async {
    await open(tester);
    auth.emit(AuthChangeEvent.initialSession, signedIn: true);
    await settle(tester);
    expect(find.text('home'), findsOneWidget);

    auth.events.addError(AuthRetryableFetchException());
    await settle(tester);
    expect(find.text('home'), findsOneWidget);

    auth.emit(AuthChangeEvent.tokenRefreshed, signedIn: true);
    await settle(tester);
    expect(created, 1);
  });

  testWidgets('a real sign-out shows the login, and signing in checks again', (tester) async {
    await open(tester);
    auth.emit(AuthChangeEvent.signedIn, signedIn: true);
    await settle(tester);
    auth.emit(AuthChangeEvent.signedOut, signedIn: false);
    await settle(tester);
    expect(find.byType(LoginPage), findsOneWidget);
    auth.emit(AuthChangeEvent.signedIn, signedIn: true);
    await settle(tester);
    expect(created, 2);
  });

  testWidgets('an error without a session shows the login', (tester) async {
    await open(tester);
    auth.events.addError(AuthRetryableFetchException());
    await settle(tester);
    expect(find.byType(LoginPage), findsOneWidget);
  });
}
