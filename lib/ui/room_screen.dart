import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';

import '../data/room_model.dart';
import '../data/services.dart';
import 'game_screen.dart';
import 'lobby_screen.dart';
import 'placement_screen.dart';
import 'result_screen.dart';

/// Tela "controladora" da partida.
///
/// Escuta o documento da sala no Firestore e mostra a etapa certa conforme
/// o `status`: lobby -> posicionamento -> jogo -> resultado.
/// Como as duas instâncias escutam o MESMO documento, elas trocam de etapa
/// juntas, sem precisar trocar mensagens diretamente.
class RoomScreen extends StatefulWidget {
  final String code;
  const RoomScreen({super.key, required this.code});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  late Stream<RoomSnapshot> _stream;
  final String _uid = authService.uid;
  RoomStatus? _lastStatus;
  Room? _lastRoom;

  // "Vigia" da sincronização (ver _checkSync).
  Timer? _watchdog;
  bool _checking = false;
  String? _staleServerKey;

  @override
  void initState() {
    super.initState();
    _stream = roomService.watchRoom(widget.code);
    FirebaseCrashlytics.instance.setCustomKey('roomCode', widget.code);
    _watchdog =
        Timer.periodic(const Duration(seconds: 6), (_) => _checkSync());
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    super.dispose();
  }

  void _reconnect() {
    setState(() => _stream = roomService.watchRoom(widget.code));
  }

  /// Em algumas redes a conexão em tempo real "morre" sem avisar e a tela
  /// para de receber atualizações. A cada 6 s comparamos a sala do servidor
  /// com a da tela; se o mesmo estado novo do servidor continuar sem chegar
  /// na verificação seguinte, reiniciamos a conexão do Firestore.
  Future<void> _checkSync() async {
    final local = _lastRoom;
    if (_checking || local == null || !local.isActive) return;
    _checking = true;
    try {
      final server = await roomService.fetchRoomFromServer(widget.code);
      if (!mounted || server == null) return;
      final serverKey = server.syncKey;
      if (serverKey == _lastRoom?.syncKey) {
        _staleServerKey = null; // tela em dia
      } else if (serverKey == _staleServerKey) {
        _staleServerKey = null;
        await roomService.restartConnection();
      } else {
        _staleServerKey = serverKey; // confere de novo na próxima rodada
      }
    } catch (_) {
      // Sem conexão: o próprio Firestore tenta reconectar.
    } finally {
      _checking = false;
    }
  }

  /// Atualiza as chaves do Crashlytics quando o status muda, para que
  /// qualquer erro registrado mostre em que etapa da partida ocorreu.
  void _trackStatus(Room room) {
    if (room.status == _lastStatus) return;
    _lastStatus = room.status;
    FirebaseCrashlytics.instance.setCustomKey('statusSala', room.status.name);
    FirebaseCrashlytics.instance.log('Sala ${room.code}: ${room.status.name}');
    if (room.status == RoomStatus.finished ||
        room.status == RoomStatus.abandoned) {
      sessionStore.clearCurrentRoom();
    }
  }

  bool get _matchOver {
    final status = _lastRoom?.status;
    return status == null ||
        status == RoomStatus.finished ||
        status == RoomStatus.abandoned;
  }

  /// Botão voltar: pede confirmação se a partida ainda está valendo.
  Future<void> _onBack() async {
    if (_matchOver) {
      _goHome();
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sair da partida?'),
        content: const Text(
            'Se você sair, a partida será encerrada para os dois jogadores.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Continuar jogando'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await roomService.leaveRoom(widget.code);
    await sessionStore.clearCurrentRoom();
    _goHome();
  }

  void _goHome() {
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Sala ${widget.code}'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _onBack,
          ),
        ),
        body: SafeArea(
          child: StreamBuilder<RoomSnapshot>(
            stream: _stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                FirebaseCrashlytics.instance.recordError(
                    snapshot.error, snapshot.stackTrace,
                    reason: 'Erro no stream da sala', fatal: false);
                return _Message(
                  icon: Icons.cloud_off,
                  text: 'Erro de conexão com a sala.\n${snapshot.error}',
                  buttonText: 'Tentar novamente',
                  onPressed: _reconnect,
                );
              }
              final data = snapshot.data;
              if (data == null || (data.room == null && data.fromCache)) {
                return const Center(child: CircularProgressIndicator());
              }
              final room = data.room;
              if (room == null) {
                return _Message(
                  icon: Icons.search_off,
                  text: 'Sala não encontrada.',
                  buttonText: 'Voltar ao início',
                  onPressed: _goHome,
                );
              }
              _lastRoom = room;
              _trackStatus(room);
              return Column(
                children: [
                  if (data.fromCache) const _OfflineBanner(),
                  Expanded(child: _buildStage(room)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStage(Room room) {
    switch (room.status) {
      case RoomStatus.waiting:
        return LobbyView(room: room);
      case RoomStatus.placing:
        return PlacementView(room: room, uid: _uid);
      case RoomStatus.playing:
        return GameView(room: room, uid: _uid);
      case RoomStatus.finished:
        return ResultView(room: room, uid: _uid, onHome: _goHome);
      case RoomStatus.abandoned:
        final iLeft = room.leftBy == _uid;
        return _Message(
          icon: Icons.exit_to_app,
          text: iLeft
              ? 'Você saiu da partida.'
              : 'O adversário saiu da partida.\nA partida foi encerrada.',
          buttonText: 'Voltar ao início',
          onPressed: _goHome,
        );
    }
  }
}

/// Aviso exibido quando o app está sem conexão com o servidor.
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.orange.shade700,
      padding: const EdgeInsets.all(8),
      child: const Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          ),
          SizedBox(width: 8),
          Expanded(
            child: Text('Sem conexão. Tentando reconectar...',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final String buttonText;
  final VoidCallback onPressed;

  const _Message({
    required this.icon,
    required this.text,
    required this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64),
            const SizedBox(height: 16),
            Text(text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 24),
            FilledButton(onPressed: onPressed, child: Text(buttonText)),
          ],
        ),
      ),
    );
  }
}
