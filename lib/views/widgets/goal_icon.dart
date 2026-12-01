import 'package:flutter/material.dart';

import '../../models/user_profile.dart';

/// A goal pictogram for onboarding, profile, and recommendations.
class GoalIcon extends StatelessWidget {
  const GoalIcon(this.goal, {super.key});

  final FitnessGoal goal;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 42,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: switch (goal) {
              FitnessGoal.muscle => CustomPaint(
                size: const Size.square(24),
                painter: _FlexedArmPainter(colors.onPrimaryContainer),
              ),
              FitnessGoal.weightLoss => Icon(
                Icons.monitor_weight_outlined,
                color: colors.onPrimaryContainer,
              ),
              FitnessGoal.weightGain => Icon(
                Icons.trending_up_rounded,
                color: colors.onPrimaryContainer,
              ),
              FitnessGoal.balanced => Icon(
                Icons.restaurant_rounded,
                color: colors.onPrimaryContainer,
              ),
              FitnessGoal.fiber => Icon(
                Icons.grass_rounded,
                color: colors.onPrimaryContainer,
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _FlexedArmPainter extends CustomPainter {
  const _FlexedArmPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final outline = Path()
      ..moveTo(4, 19)
      ..cubicTo(3, 17, 3.5, 14, 4.3, 11.8)
      ..lineTo(6.2, 6.2)
      ..quadraticBezierTo(6.6, 5.1, 7.5, 4.6)
      ..lineTo(10.5, 3)
      ..quadraticBezierTo(11.4, 2.5, 12.2, 3.1)
      ..lineTo(14.1, 4.7)
      ..quadraticBezierTo(14.8, 5.3, 14.1, 6)
      ..lineTo(12.7, 7.4)
      ..quadraticBezierTo(12.2, 7.9, 11.5, 7.6)
      ..lineTo(9.7, 6.8)
      ..cubicTo(9.1, 9.2, 8.8, 11.6, 9.5, 13.3)
      ..cubicTo(11.6, 10.6, 14.5, 10.8, 16, 13)
      ..cubicTo(18.4, 12.1, 21, 13.8, 21, 16.4)
      ..cubicTo(21, 19.5, 18.4, 21, 15.3, 21)
      ..lineTo(8.4, 21)
      ..quadraticBezierTo(5.4, 21, 4, 19)
      ..close();
    final muscleLine = Path()
      ..moveTo(9.5, 13.3)
      ..quadraticBezierTo(8.8, 14.4, 9, 15.8)
      ..moveTo(16, 13)
      ..quadraticBezierTo(16.8, 14.1, 16.9, 15.2);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(outline, paint);
    canvas.drawPath(muscleLine, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FlexedArmPainter oldDelegate) =>
      color != oldDelegate.color;
}
