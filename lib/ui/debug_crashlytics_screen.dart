import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';

import '../data/services.dart';

/// Tela de TESTES do Crashlytics. Aparece só em ambiente de desenvolvimento
/// (modo debug ou compilado com --dart-define=CRASH_TEST=true).
///
/// Serve para gerar as ocorrências de teste exigidas no trabalho.
class DebugCrashlyticsScreen extends StatefulWidget {
  const DebugCrashlyticsScreen({super.key});

  @override
  State<DebugCrashlyticsScreen> createState() => _DebugCrashlyticsScreenState();
}

class _DebugCrashlyticsScreenState extends State<DebugCrashlyticsScreen> {
  final _crashlytics = FirebaseCrashlytics.instance;
  bool? _crashedLastTime;

  @override
  void initState() {
    super.initState();
    _crashlytics.didCrashOnPreviousExecution().then((value) {
      if (mounted) setState(() => _crashedLastTime = value);
    });
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// 1) Chaves personalizadas + log: dão contexto aos próximos relatórios.
  Future<void> _setKeysAndLog() async {
    await _crashlytics.setUserIdentifier(authService.uid);
    await _crashlytics.setCustomKey('roomCode', 'TESTE');
    await _crashlytics.setCustomKey('statusSala', 'debug');
    await _crashlytics.setCustomKey('tela', 'DebugCrashlyticsScreen');
    await _crashlytics.log('Log de teste: chaves definidas na tela de debug');
    _snack('Chaves e log definidos. Eles aparecem junto do próximo erro.');
  }

  /// 2) Erro NÃO FATAL: exceção capturada e registrada; o app continua.
  Future<void> _recordNonFatal() async {
    await _crashlytics.log('Antes do erro não fatal de teste');
    try {
      throw const FormatException('Teste não fatal: código de sala inválido');
    } catch (e, s) {
      await _crashlytics.recordError(
        e,
        s,
        reason: 'Teste manual de erro não fatal (tela de debug)',
        fatal: false,
      );
    }
    _snack('Erro não fatal registrado. Pode levar alguns minutos para '
        'aparecer no console.');
  }

  /// 3) Erro Dart NÃO TRATADO: cai no FlutterError.onError configurado no
  /// main.dart e é registrado como FATAL (o app continua aberto).
  void _throwUnhandledDartError() {
    _crashlytics.log('Antes do erro Dart não tratado de teste');
    throw StateError('Teste: erro Dart não tratado (botão de debug)');
  }

  /// 4) CRASH controlado: encerra o app. O relatório é enviado quando o app
  /// for aberto de novo.
  Future<void> _forceCrash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Gerar crash?'),
        content: const Text(
            'O app vai FECHAR agora. Depois, abra o app de novo para o '
            'relatório ser enviado ao Firebase.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Gerar crash')),
        ],
      ),
    );
    if (ok != true) return;
    await _crashlytics.log('Crash controlado disparado pela tela de debug');
    _crashlytics.crash();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Testes do Crashlytics')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: theme.colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Tela disponível apenas em ambiente de desenvolvimento.\n'
                'uid: ${authService.uid}\n'
                'O app travou na execução anterior? '
                '${_crashedLastTime == null ? '...' : (_crashedLastTime! ? 'SIM' : 'não')}',
              ),
            ),
          ),
          const SizedBox(height: 16),
          _TestButton(
            number: 1,
            title: 'Definir chaves personalizadas e log',
            subtitle: 'roomCode, statusSala, tela + setUserIdentifier',
            icon: Icons.key,
            onPressed: _setKeysAndLog,
          ),
          _TestButton(
            number: 2,
            title: 'Registrar erro NÃO FATAL',
            subtitle: 'recordError(..., fatal: false). O app continua.',
            icon: Icons.warning_amber,
            onPressed: _recordNonFatal,
          ),
          _TestButton(
            number: 3,
            title: 'Erro Dart NÃO TRATADO',
            subtitle: 'Exceção sem try/catch → FlutterError.onError (fatal)',
            icon: Icons.error_outline,
            onPressed: _throwUnhandledDartError,
          ),
          _TestButton(
            number: 4,
            title: 'CRASH controlado (fecha o app)',
            subtitle: 'FirebaseCrashlytics.instance.crash()',
            icon: Icons.dangerous,
            color: Colors.red,
            onPressed: _forceCrash,
          ),
          const SizedBox(height: 16),
          const Text(
            'Depois dos testes: feche e abra o app de novo e aguarde alguns '
            'minutos. No console do Firebase: Crashlytics > Problemas.',
          ),
        ],
      ),
    );
  }
}

class _TestButton extends StatelessWidget {
  final int number;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color? color;
  final VoidCallback onPressed;

  const _TestButton({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text('$number')),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Icon(icon, color: color),
        onTap: onPressed,
      ),
    );
  }
}
