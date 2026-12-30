
import 'package:flutter/material.dart';

bool inCenterPauseZone(Offset position, Size size) {
  if (size.isEmpty) return false;
  final center = Rect.fromCenter(
    center: size.center(Offset.zero),
    width: size.width * .5,
    height: size.height * .5,
  );
  return center.contains(position);
}

class PausedMark extends StatelessWidget {
  const PausedMark({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(0x59000000),
          shape: BoxShape.circle,
        ),
        child: SizedBox(
          width: 60,
          height: 60,
          child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
        ),
      ),
    ),
  );
}
