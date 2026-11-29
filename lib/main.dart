import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';

import 'data/services.dart';
import 'firebase_options.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Firebase ainda não configurado (falta rodar flutterfire configure).
    runApp(_SetupErrorApp(message: e.toString()));
    return;
  }

  // ---- Crashlytics -----------------------------------------------------------
  // Erros do framework Flutter (build, layout, gestos) => registrados como FATAIS.
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;

  // Erros assíncronos não tratados (fora do framework) => também FATAIS.
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  // Coleta ligada inclusive em debug, para a demonstração.
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);

  runApp(const BatalhaNavalApp());
}

class BatalhaNavalApp extends StatelessWidget {
  const BatalhaNavalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Batalha Naval',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E3A8A)),
        useMaterial3: true,
      ),
      home: const AuthGate(),
    );
  }
}

/// Faz o login anônimo antes de mostrar a tela inicial.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<String> _login = authService.signIn();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: _login,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off, size: 48),
                    const SizedBox(height: 12),
                    const Text(
                      'Não foi possível entrar.\nVerifique a internet e se o '
                      'login anônimo está ativado no Firebase.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () =>
                          setState(() => _login = authService.signIn()),
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return const HomeScreen();
      },
    );
  }
}

/// Mostrada apenas se o Firebase não estiver configurado.
class _SetupErrorApp extends StatelessWidget {
  final String message;
  const _SetupErrorApp({required this.message});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Erro ao iniciar o Firebase:\n\n$message',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
