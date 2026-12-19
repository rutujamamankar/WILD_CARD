
import 'package:flutter/material.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({
    super.key,
    this.size = 80,
    this.showText = true,
  });

  final double size;
  final bool showText;

  // Premium Dark Theme Colors
  static const Color gold = Color(0xFFE2B653);
  static const Color goldLight = Color(0xFFF9DFA5);
  static const Color darkBg = Color(0xFF162A20);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: darkBg,
            borderRadius: BorderRadius.circular(size * 0.28),
            boxShadow: [
              BoxShadow(
                color: gold.withValues(alpha: 0.25),
                blurRadius: 15,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Center(
            child: Icon(
              Icons.pets_rounded,
              color: gold,
              size: size * 0.55,
            ),
          ),
        ),
        if (showText) ...[
          const SizedBox(height: 14),
          const Text(
            'WILDCARD',
            style: TextStyle(
              color: goldLight,
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 2.0,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'RANGER FIELD COMPANION',
            style: TextStyle(
              color: Color(0xFFA3A39B),
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
        ],
      ],
    );
  }
}