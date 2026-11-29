/// Constantes do jogo, em um único lugar para facilitar mudanças.
library;

/// Tamanho do tabuleiro (boardSize x boardSize).
const int boardSize = 6;

/// Frota de cada jogador: um navio de 3 células e dois de 2 células.
const List<int> fleet = [3, 2, 2];

/// Quantidade de caracteres do código da sala.
const int roomCodeLength = 5;

/// Caracteres permitidos no código da sala (sem I, O, 0, 1 e L,
/// que são fáceis de confundir).
const String roomCodeChars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

/// Converte (linha, coluna) no id da célula.
int cellIdOf(int row, int col) => row * boardSize + col;

/// Linha de uma célula a partir do id.
int rowOf(int cellId) => cellId ~/ boardSize;

/// Coluna de uma célula a partir do id.
int colOf(int cellId) => cellId % boardSize;

/// Nome da coordenada no formato "B4" (letra = linha, número = coluna).
String cellLabel(int cellId) =>
    '${String.fromCharCode(65 + rowOf(cellId))}${colOf(cellId) + 1}';
