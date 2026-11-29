import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

/// Login anônimo: cada instalação do app recebe um `uid` próprio,
/// sem pedir e-mail ou senha. O uid continua o mesmo ao reabrir o app.
class AuthService {
  final FirebaseAuth _auth;

  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  /// uid do usuário logado. Só use depois de [signIn].
  String get uid {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Usuário não autenticado.');
    return user.uid;
  }

  /// Faz o login anônimo (se ainda não houver usuário) e devolve o uid.
  Future<String> signIn() async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
    if (user == null) throw StateError('Falha no login anônimo.');
    // Identifica o usuário nos relatórios do Crashlytics (uid anônimo,
    // sem dados pessoais).
    await FirebaseCrashlytics.instance.setUserIdentifier(user.uid);
    return user.uid;
  }
}
