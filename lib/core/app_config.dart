import 'package:flutter/foundation.dart';

/// A tela de testes do Crashlytics só aparece em ambiente de desenvolvimento:
/// - automaticamente em modo debug (`flutter run`);
/// - ou em release se compilado com `--dart-define=CRASH_TEST=true`
///   (útil para testar sem o depurador conectado).
const bool crashTestEnabled =
    kDebugMode || bool.fromEnvironment('CRASH_TEST');
