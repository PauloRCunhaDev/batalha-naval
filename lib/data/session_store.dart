import 'package:shared_preferences/shared_preferences.dart';

/// Guarda no aparelho o nome do jogador e a sala atual, para
/// permitir voltar a uma partida em andamento ao reabrir o app.
class SessionStore {
  static const _nameKey = 'playerName';
  static const _roomKey = 'currentRoom';

  Future<String?> getName() async =>
      (await SharedPreferences.getInstance()).getString(_nameKey);

  Future<void> saveName(String name) async =>
      (await SharedPreferences.getInstance()).setString(_nameKey, name);

  Future<String?> getCurrentRoom() async =>
      (await SharedPreferences.getInstance()).getString(_roomKey);

  Future<void> saveCurrentRoom(String code) async =>
      (await SharedPreferences.getInstance()).setString(_roomKey, code);

  Future<void> clearCurrentRoom() async =>
      (await SharedPreferences.getInstance()).remove(_roomKey);
}
