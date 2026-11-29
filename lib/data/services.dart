import 'auth_service.dart';
import 'room_service.dart';
import 'session_store.dart';

// Instâncias únicas dos serviços. Em Dart, variáveis globais são criadas
// só no primeiro uso, ou seja, depois do Firebase.initializeApp().
final AuthService authService = AuthService();
final RoomService roomService = RoomService(authService);
final SessionStore sessionStore = SessionStore();
