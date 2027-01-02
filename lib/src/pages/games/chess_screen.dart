import 'package:chess/chess.dart' as chess_lib;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:simple_chess_board/simple_chess_board.dart';

import '../posts/posts.dart' show LiveName;
import '../profile/user_profile_screen.dart' show LivePhoto;
import 'pool_screen.dart';

// Chess board: github.com/loloof64/Flutter-Simple-Chess-Board (MIT)
// Chess rules: github.com/davecom/chess.dart (MIT)

CollectionReference<Map<String, dynamic>> get _games =>
    FirebaseFirestore.instance.collection('games');

String get _me => FirebaseAuth.instance.currentUser!.uid;

// Makes a new room. The person who creates it plays white.
Future<String> createChessGame(String opponent) async {
  final game = _games.doc();
  await game.set({
    'type': 'chess',
    'players': [_me, opponent],
    'status': 'waiting',
    'moves': <String>[],
    'winner': '',
    'reason': '',
    'updatedAt': FieldValue.serverTimestamp(),
  });
  return game.id;
}

Map<String, String> _asMove(String move) => {
      'from': move.substring(0, 2),
      'to': move.substring(2, 4),
      'promotion': move.length > 4 ? move.substring(4) : 'q',
    };

// Builds the position again from the list of moves
chess_lib.Chess _replay(List<String> moves) {
  final board = chess_lib.Chess();
  for (final move in moves) {
    board.move(_asMove(move));
  }
  return board;
}

class ChessScreen extends StatefulWidget {
  final String gameId;

  const ChessScreen({super.key, required this.gameId});

  @override
  State<ChessScreen> createState() => _ChessScreenState();
}

class _ChessScreenState extends State<ChessScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      _games.doc(widget.gameId).snapshots();

  Future<void> _update(Map<String, dynamic> data) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _games.doc(widget.gameId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Chess: $e')));
    }
  }

  void _play(ShortMove move, List<String> moves) {
    final text = '${move.from}${move.to}${move.promotion?.name ?? ''}';
    final board = _replay(moves);
    if (!board.move(_asMove(text))) return; // not a legal move

    _update({
      'moves': [...moves, text],
      if (board.in_checkmate) ...{
        'status': 'over',
        'winner': _me,
        'reason': 'checkmate',
      } else if (board.in_draw) ...{
        'status': 'over',
        'winner': '',
        'reason': 'draw',
      },
    });
  }

  Future<PieceType?> _choosePiece() {
    Widget choice(BuildContext dialog, String label, PieceType type) {
      return SimpleDialogOption(
        onPressed: () => Navigator.pop(dialog, type),
        child: Text(label),
      );
    }

    return showDialog<PieceType>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Change pawn to'),
        children: [
          choice(dialog, 'Queen', PieceType.queen),
          choice(dialog, 'Rook', PieceType.rook),
          choice(dialog, 'Bishop', PieceType.bishop),
          choice(dialog, 'Knight', PieceType.knight),
        ],
      ),
    );
  }

  Future<void> _resign(String opponent) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Resign this game?'),
        content: const Text('It will count as a loss.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Resign'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _update({
      'status': 'over',
      'winner': opponent,
      'reason': 'resigned',
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: const Text('Chess'),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not open this game'));
          }
          final data = snapshot.data?.data();
          if (data == null) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.black),
            );
          }
          return SafeArea(child: _game(data));
        },
      ),
    );
  }

  Widget _game(Map<String, dynamic> data) {
    final players = List<String>.from(data['players'] as List);
    final moves = List<String>.from(data['moves'] as List);
    final status = data['status'] as String;
    final white = players[0] == _me;
    final opponent = white ? players[1] : players[0];
    final playing = status == 'playing';
    final myTurn = playing && players[moves.length % 2] == _me;
    final board = _replay(moves);

    String message;
    if (status == 'waiting') {
      message = white ? 'Waiting for your friend to join…' : 'You are invited';
    } else if (status == 'cancelled') {
      message = 'This game was cancelled';
    } else if (playing) {
      message = myTurn ? 'Your turn' : "Friend's turn";
      if (board.in_check) message = '$message · Check!';
    } else {
      final winner = data['winner'] as String? ?? '';
      final why = data['reason'] as String? ?? '';
      message = winner.isEmpty
          ? 'Draw'
          : winner == _me
              ? 'You won 🎉 ($why)'
              : 'You lost ($why)';
    }

    final last = moves.isEmpty ? null : moves.last;

    return Column(
      children: [
        ListTile(
          leading: LivePhoto(uid: opponent),
          title: LiveName(
            uid: opponent,
            fallback: 'Friend',
            builder: (name) => Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          subtitle: Text('You are ${white ? 'white' : 'black'}'),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: SimpleChessBoard(
                fen: board.fen,
                blackSideAtBottom: !white,
                whitePlayerType: playing && white
                    ? PlayerType.human
                    : PlayerType.computer,
                blackPlayerType: playing && !white
                    ? PlayerType.human
                    : PlayerType.computer,
                showPossibleMoves: true,
                chessBoardColors: ChessBoardColors()
                  ..lightSquaresColor = const Color(0xFFEDEDED)
                  ..darkSquaresColor = const Color(0xFF8A8A8A)
                  ..coordinatesZoneColor = Colors.black
                  ..coordinatesColor = Colors.white,
                cellHighlights: const <String, Color>{},
                lastMoveToHighlight: last == null
                    ? null
                    : BoardArrow(
                        from: last.substring(0, 2),
                        to: last.substring(2, 4),
                        color: Colors.amber,
                      ),
                highlightLastMoveSquares: true,
                onMove: ({required ShortMove move}) => _play(move, moves),
                onPromote: _choosePiece,
                onPromotionCommited: ({
                  required ShortMove moveDone,
                  required PieceType pieceType,
                }) {
                  moveDone.promotion = pieceType;
                  _play(moveDone, moves);
                },
                onTap: ({required String cellCoordinate}) {},
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            message,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        if (status == 'waiting' && !white)
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.black),
            onPressed: () => _update({'status': 'playing'}),
            child: const Text('Join game'),
          ),
        if (status == 'waiting')
          TextButton(
            onPressed: () => _update({'status': 'cancelled'}),
            child: Text(white ? 'Cancel room' : 'Decline'),
          ),
        if (playing)
          TextButton(
            onPressed: () => _resign(opponent),
            child: const Text('Resign', style: TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}

// ---------------- GAME RECORDS ----------------

class GameRecordsScreen extends StatefulWidget {
  const GameRecordsScreen({super.key});

  @override
  State<GameRecordsScreen> createState() => _GameRecordsScreenState();
}

class _GameRecordsScreenState extends State<GameRecordsScreen> {
  late final Future<QuerySnapshot<Map<String, dynamic>>> _load =
      _games.where('players', arrayContains: _me).get();

  Widget _total(String label, int number) {
    return Column(
      children: [
        Text(
          '$number',
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
        ),
        Text(label, style: const TextStyle(color: Colors.black54)),
      ],
    );
  }

  DateTime _when(Map<String, dynamic> data) =>
      (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: const Text('Game records'),
      ),
      body: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
        future: _load,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load records'));
          }
          final result = snapshot.data;
          if (result == null) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.black),
            );
          }

          final games = result.docs
              .where((doc) => doc.data()['status'] == 'over')
              .toList()
            ..sort((a, b) => _when(b.data()).compareTo(_when(a.data())));

          int count(bool Function(String winner) test) => games
              .where((doc) => test(doc.data()['winner'] as String? ?? ''))
              .length;

          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _total('Wins', count((w) => w == _me)),
                    _total('Losses', count((w) => w.isNotEmpty && w != _me)),
                    _total('Draws', count((w) => w.isEmpty)),
                  ],
                ),
              ),
              const Divider(),
              if (games.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Center(child: Text('No finished games yet')),
                ),
              for (final doc in games) _row(doc.id, doc.data()),
            ],
          );
        },
      ),
    );
  }

  Widget _row(String id, Map<String, dynamic> data) {
    final players = List<String>.from(data['players'] as List);
    final opponent = players[0] == _me ? players[1] : players[0];
    final winner = data['winner'] as String? ?? '';
    final date = _when(data);

    return ListTile(
      key: ValueKey(id),
      leading: LivePhoto(uid: opponent),
      title: LiveName(
        uid: opponent,
        fallback: 'Player',
        builder: (name) {
          final game = switch (data['type']) {
            'pool' => '8 Pool',
            'archery' => 'Archery',
            'basketball' => 'Basketball',
            'tictactoe' => 'Tic Tac Toe',
            'whot' => 'Whot',
            'crazy8' => 'Crazy Eights',
            'ludo' => 'Naija Ludo',
            'ayo' => 'Ayò',
            'draughts' => 'Draughts',
            'four' => 'Four in a Row',
            'penalty' => 'Penalty Shootout',
            'darts' => 'Darts',
            'golf' => 'Mini Golf',
            _ => 'Chess',
          };
          return Text('$game vs $name');
        },
      ),
      subtitle: Text('${date.day}/${date.month}/${date.year}'),
      trailing: Text(
        winner.isEmpty
            ? 'Draw'
            : winner == _me
                ? 'Won'
                : 'Lost',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: winner.isEmpty
              ? Colors.black54
              : winner == _me
                  ? Colors.green
                  : Colors.red,
        ),
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GameScreen(gameId: id)),
      ),
    );
  }
}
