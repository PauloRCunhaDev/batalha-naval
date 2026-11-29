import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_config.dart';
import '../core/constants.dart';
import '../data/room_model.dart';
import '../data/room_service.dart';
import '../data/services.dart';
import 'debug_crashlytics_screen.dart';
import 'room_screen.dart';
import 'widgets/rules_dialog.dart';

/// Tela inicial: nome do jogador, "Criar sala" e "Entrar com código".
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  bool _busy = false;

  /// Partida em andamento salva no aparelho (para voltar a ela).
  Room? _activeRoom;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final name = await sessionStore.getName();
    if (name != null && _nameController.text.isEmpty) {
      _nameController.text = name;
    }
    await _checkActiveRoom();
  }

  /// Verifica se existe uma partida não encerrada da qual este jogador faz parte.
  Future<void> _checkActiveRoom() async {
    Room? active;
    try {
      final code = await sessionStore.getCurrentRoom();
      if (code != null) {
        final room = await roomService.getRoom(code);
        final stillActive = room != null &&
            room.isMember(authService.uid) &&
            (room.status == RoomStatus.waiting ||
                room.status == RoomStatus.placing ||
                room.status == RoomStatus.playing);
        if (stillActive) {
          active = room;
        } else {
          await sessionStore.clearCurrentRoom();
        }
      }
    } catch (_) {
      // Sem conexão: apenas não mostra o atalho.
    }
    if (mounted) setState(() => _activeRoom = active);
  }

  String? _validName() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showMessage('Digite seu nome primeiro.');
      return null;
    }
    return name;
  }

  Future<void> _createRoom() async {
    final name = _validName();
    if (name == null) return;
    await _run(() async {
      await sessionStore.saveName(name);
      final code = await roomService.createRoom(name);
      await _openRoom(code);
    });
  }

  Future<void> _joinRoom() async {
    final name = _validName();
    if (name == null) return;
    final code = RoomService.normalizeCode(_codeController.text);
    if (code.length != roomCodeLength) {
      _showMessage('O código da sala tem $roomCodeLength caracteres.');
      return;
    }
    await _run(() async {
      await sessionStore.saveName(name);
      final joined = await roomService.joinRoom(code, name);
      await _openRoom(joined);
    });
  }

  Future<void> _openRoom(String code) async {
    await sessionStore.saveCurrentRoom(code);
    if (!mounted) return;
    setState(() => _busy = false);
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => RoomScreen(code: code)),
    );
    _codeController.clear();
    await _checkActiveRoom();
  }

  /// Executa uma ação mostrando carregamento e mensagens de erro claras.
  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on RoomException catch (e) {
      _showMessage(e.message);
    } catch (e, s) {
      FirebaseCrashlytics.instance
          .recordError(e, s, reason: 'Erro na tela inicial', fatal: false);
      _showMessage('Erro inesperado. Tente novamente.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Batalha Naval'),
        actions: [
          IconButton(
            tooltip: 'Como jogar',
            icon: const Icon(Icons.help_outline),
            onPressed: () => showRulesDialog(context),
          ),
          if (crashTestEnabled)
            IconButton(
              tooltip: 'Testes do Crashlytics (desenvolvimento)',
              icon: const Icon(Icons.bug_report_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const DebugCrashlyticsScreen())),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Icon(Icons.directions_boat_filled,
                size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 8),
            Text('Batalha Naval Multiplayer',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text('Tabuleiro 6x6 • Frota 3-2-2 • 2 jogadores',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            if (_activeRoom != null) ...[
              Card(
                color: theme.colorScheme.tertiaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.sports_esports),
                  title: Text('Partida em andamento: ${_activeRoom!.code}'),
                  subtitle: const Text('Toque para voltar à partida.'),
                  trailing: const Icon(Icons.arrow_forward),
                  onTap: _busy ? null : () => _openRoom(_activeRoom!.code),
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _nameController,
              maxLength: 15,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Seu nome',
                prefixIcon: Icon(Icons.person),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _busy ? null : _createRoom,
              icon: const Icon(Icons.add),
              label: const Text('Criar sala'),
              style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
            ),
            const SizedBox(height: 24),
            Row(children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text('ou entre em uma sala',
                    style: theme.textTheme.bodySmall),
              ),
              const Expanded(child: Divider()),
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: _codeController,
              maxLength: roomCodeLength,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [_RoomCodeFormatter()],
              style: const TextStyle(letterSpacing: 4, fontSize: 20),
              decoration: const InputDecoration(
                labelText: 'Código da sala',
                hintText: 'EX.: K7QXM',
                prefixIcon: Icon(Icons.vpn_key),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _busy ? null : _joinRoom(),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _joinRoom,
              icon: const Icon(Icons.login),
              label: const Text('Entrar com código'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
            ),
            if (_busy) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}

/// Deixa o código em maiúsculas e só aceita os caracteres válidos.
class _RoomCodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final filtered = newValue.text
        .toUpperCase()
        .split('')
        .where(roomCodeChars.contains)
        .join();
    return TextEditingValue(
      text: filtered,
      selection: TextSelection.collapsed(offset: filtered.length),
    );
  }
}
