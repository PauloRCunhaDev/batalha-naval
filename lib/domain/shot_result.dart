/// Resultado de um tiro.
/// - [pending]: o tiro foi disparado e ainda não foi resolvido pelo defensor.
/// - [miss]: água.
/// - [hit]: acertou um navio.
/// - [sunk]: acertou e afundou o navio.
enum ShotResult { pending, miss, hit, sunk }

/// Converte o texto salvo no banco em [ShotResult].
ShotResult shotResultFromName(String? name) {
  return ShotResult.values.firstWhere(
    (r) => r.name == name,
    orElse: () => ShotResult.pending,
  );
}

/// Resposta completa do defensor para um tiro.
class ShotOutcome {
  final ShotResult result;

  /// Tamanho do navio afundado (só quando [result] == sunk).
  final int? sunkSize;

  /// Células do navio afundado (só quando [result] == sunk).
  final List<int> sunkCells;

  /// true quando o tiro afundou o último navio (fim de jogo).
  final bool gameOver;

  /// true quando a célula já tinha sido atingida antes (tiro repetido).
  final bool repeated;

  const ShotOutcome({
    required this.result,
    this.sunkSize,
    this.sunkCells = const [],
    this.gameOver = false,
    this.repeated = false,
  });
}
