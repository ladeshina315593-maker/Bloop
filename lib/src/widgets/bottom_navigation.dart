import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../pages/chats/real_chat.dart' show ChatService;

class WayvBottomNavigation extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const WayvBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<WayvBottomNavigation> createState() => _WayvBottomNavigationState();
}

class _WayvBottomNavigationState extends State<WayvBottomNavigation> {
  static const List<String> _labels = ['Home', 'Chats', 'Map', 'Profile'];

  // Where the finger is while sliding (0 = Home, 3 = Profile)
  double? _drag;

  // My chats, to count the unread ones
  late final _me = ChatService.me;
  late final _chats = ChatService.myChats();

  double _positionFor(double x, double itemWidth) {
    return (x / itemWidth - 0.5).clamp(0.0, _labels.length - 1.0);
  }

  void _slide(double x, double itemWidth) {
    setState(() => _drag = _positionFor(x, itemWidth));
  }

  void _release() {
    final position = _drag;
    if (position == null) return;
    setState(() => _drag = null);
    widget.onTap(position.round());
  }

  @override
  Widget build(BuildContext context) {
    // Frosted glass bar: the page shows softly behind it
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: ColoredBox(
          color: const Color(0xBFFFFFFF),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 62,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = constraints.maxWidth / _labels.length;

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) {
                      final x = details.localPosition.dx;
                      widget.onTap(_positionFor(x, itemWidth).round());
                    },
                    onHorizontalDragStart: (d) =>
                        _slide(d.localPosition.dx, itemWidth),
                    onHorizontalDragUpdate: (d) =>
                        _slide(d.localPosition.dx, itemWidth),
                    onHorizontalDragEnd: (_) => _release(),
                    onHorizontalDragCancel: _release,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        end: _drag ?? widget.currentIndex.toDouble(),
                      ),
                      // Follow the finger at once, glide after a tap
                      duration: _drag != null
                          ? Duration.zero
                          : const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                      builder: (context, position, _) {
                        final pill = Rect.fromCenter(
                          center: Offset((position + 0.5) * itemWidth, 31),
                          width: itemWidth - (_drag != null ? 2 : 10),
                          height: _drag != null ? 48 : 42,
                        );

                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            Positioned.fromRect(
                              rect: pill,
                              child: const _GlassPill(),
                            ),
                            _words(position),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Red number beside "Chats": how many chats have unread messages
  Widget _badge(int index, Widget word) {
    if (_labels[index] != 'Chats') return word;

    return StreamBuilder(
      stream: _chats,
      builder: (context, snapshot) {
        var count = 0;
        for (final doc in snapshot.data?.docs ?? []) {
          final unread = doc.data()['unread'] as Map<String, dynamic>?;
          if (((unread?[_me] as num?) ?? 0) > 0) count++;
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            word,
            if (count > 0)
              Positioned(
                right: -20,
                top: -8,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _words(double position) {
    return Row(
      children: List.generate(_labels.length, (index) {
        // 1 when the pill is on this word, 0 when it is away
        final near = (1 - (position - index).abs()).clamp(0.0, 1.0);

        return Expanded(
          child: Semantics(
            button: true,
            selected: widget.currentIndex == index,
            onTap: () => widget.onTap(index),
            child: Center(
              child: _badge(index, Text(
                _labels[index],
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color.lerp(
                    const Color(0xFF606060),
                    const Color(0xFF111111),
                    near,
                  ),
                ),
              )),
            ),
          ),
        );
      }),
    );
  }
}

// See-through pill with an ash shade on the top left
class _GlassPill extends StatelessWidget {
  const _GlassPill();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.55, 1.0],
          colors: [
            Color(0xB3A9ABB0), // ash (where the pink was)
            Color(0x33B8BABF),
            Color(0x4DC9CBD0),
          ],
        ),
        border: Border.all(color: const Color(0x80909399)),
      ),
      // Light shine along the top, like glass
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          height: 1.5,
          margin: const EdgeInsets.fromLTRB(16, 2, 16, 0),
          color: const Color(0xCCFFFFFF),
        ),
      ),
    );
  }
}
