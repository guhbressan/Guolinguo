import 'package:flutter/material.dart';

class ProgressAvatar extends StatelessWidget {
  const ProgressAvatar({
    required this.index,
    this.size = 48,
    this.selected = false,
    super.key,
  });

  final int index;
  final double size;
  final bool selected;

  static const icons = <IconData>[
    Icons.record_voice_over_rounded,
    Icons.public_rounded,
    Icons.auto_awesome_rounded,
    Icons.flight_takeoff_rounded,
    Icons.psychology_rounded,
    Icons.rocket_launch_rounded,
  ];
  static const colors = <Color>[
    Color(0xFF5B5CE2),
    Color(0xFF19B394),
    Color(0xFFF59E0B),
    Color(0xFF2E8BCE),
    Color(0xFFE05263),
    Color(0xFF7C3AED),
  ];

  @override
  Widget build(BuildContext context) {
    final safeIndex = index.clamp(0, icons.length - 1);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colors[safeIndex],
        border: Border.all(
          color: selected ? Colors.white : Colors.transparent,
          width: selected ? 3 : 0,
        ),
        boxShadow: selected
            ? const <BoxShadow>[
                BoxShadow(color: Color(0x445B5CE2), blurRadius: 8)
              ]
            : null,
      ),
      child: Icon(icons[safeIndex], color: Colors.white, size: size * .52),
    );
  }
}
