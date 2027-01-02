import 'package:flutter/material.dart';

// The "How to play" text for every game. Add new games here.
const Map<String, (String, List<String>)> _help = {
  'chess': (
    'Chess',
    [
      'The person who makes the room plays white and moves first.',
      'Tap your piece, then tap a dot to move it.',
      'Pawns go forward and capture diagonally. Rooks go straight. Bishops go diagonally. The queen does both. Knights jump in an L shape. The king moves one step.',
      'Check means your king is attacked and you must save it.',
      'Checkmate means the king cannot escape. That wins the game.',
    ]
  ),
  'pool': (
    '8 Pool',
    [
      'Touch or drag on the table to aim. Set the power, then tap Shoot.',
      'The first ball you pot decides your group: solids (1-7) or stripes (9-15).',
      'Pot a ball of your group and you shoot again.',
      'It is a foul if the white ball goes in, misses every ball, or hits the wrong group first. Your friend can then place the white ball.',
      'Clear your group, then pot the black ball to win. Potting it too early loses.',
    ]
  ),
  'archery': (
    'Archery',
    [
      'Hold on the screen and drag to move your sight, then let go.',
      'The sight shakes, so time your release.',
      'The wind pushes the arrow. Aim the opposite way.',
      'The centre scores 10. Each player shoots 5 arrows.',
    ]
  ),
  'four': (
    'Four in a Row',
    [
      'Tap a column to drop your disc.',
      'Line up 4 of your colour: across, down or slanted.',
    ]
  ),
  'penalty': (
    'Penalty Shootout',
    [
      'When you shoot, tap a spot in the goal.',
      'When you are the keeper, tap left, middle or right of the goal.',
      'The keeper saves if they dive to the same side.',
      '5 kicks each, then sudden death.',
    ]
  ),
  'darts': (
    'Darts',
    [
      'Hold and drag to move your sight, then let go.',
      'Each turn is 3 darts. You get 4 turns.',
      'The thin outer ring doubles, the inner ring triples.',
      'The middle is worth 25 or 50. Highest total wins.',
    ]
  ),
  'golf': (
    'Mini Golf',
    [
      'Touch, pull back away from where you want to go, then let go.',
      'Pull farther to hit harder.',
      'A ball going too fast will jump over the hole.',
      '5 holes. The fewest strokes wins.',
    ]
  ),
  'basketball': (
    'Basketball',
    [
      'Swipe up towards the hoop, then let go.',
      'A longer swipe throws harder. The yellow bar shows your power.',
      'A basket is 2 points, or 3 from the far sides.',
      'Each player gets 5 shots.',
    ]
  ),
  'tictactoe': (
    'Tic Tac Toe',
    [
      'Take turns putting X or O in a box.',
      'Get three in a row: across, down or diagonal.',
      'If the board fills up with no line, it is a draw.',
    ]
  ),
  'whot': (
    'Whot',
    [
      'Play a card with the same shape or number as the top card.',
      'If you cannot play, tap Market to pick one.',
      '1 (Hold on) and 8 (Suspension): you play again.',
      '2: your friend picks two. 5: your friend picks three. Then you play again.',
      '14 (General market): your friend picks one and you play again.',
      '20 (Whot): play it on anything and call a shape.',
      'The first person to finish their cards wins.',
    ]
  ),
  'crazy8': (
    'Crazy Eights',
    [
      'Play a card with the same suit or number as the top card.',
      'An 8 can go on anything. Then you choose the suit.',
      'If you cannot play, tap Draw.',
      'The first person to finish their cards wins.',
    ]
  ),
  'ludo': (
    'Naija Ludo',
    [
      'Tap Roll to throw two dice.',
      'You need a 6 to bring a seed out of your house.',
      'Tap a die, then tap the seed you want to move. You can use both dice on one seed or on two seeds.',
      'Land on your friend’s seed to send it home. Seeds on a starting box are safe.',
      'Double six gives you another turn.',
      'You need the exact number to enter the centre. Get all 4 seeds there to win.',
    ]
  ),
  'ayo': (
    'Ayò Ọlọ́pọ́n',
    [
      'Your six holes are at the bottom. Each hole starts with 4 seeds.',
      'Tap one of your holes. Its seeds are dropped one by one, going round the board.',
      'If the last seed makes 2 or 3 in your friend’s hole, you take them, plus any holes just before it with 2 or 3.',
      'If your friend has no seeds, you must give them some if you can.',
      'Take more than 24 seeds to win.',
    ]
  ),
  'draughts': (
    'Draughts',
    [
      'Played on a 10 by 10 board. The person who makes the room moves first.',
      'Tap your piece, then tap a green box.',
      'Pieces move one step diagonally forward.',
      'You capture by jumping over your friend’s piece, forward or backward. If you can capture, you must, and you keep jumping while you can.',
      'Reach the far side to get a king. A king can move any distance diagonally.',
      'Win by taking all your friend’s pieces or leaving them no move.',
    ]
  ),
};

void showHowToPlay(BuildContext context, String type) {
  final help = _help[type];
  if (help == null) return;
  final (title, steps) = help;

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'How to play $title',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 12),
            for (final step in steps)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('•  $step', style: const TextStyle(height: 1.4)),
              ),
          ],
        ),
      ),
    ),
  );
}
