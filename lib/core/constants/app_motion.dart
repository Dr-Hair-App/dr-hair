import 'package:material_ui/material_ui.dart';

/// Shared motion values for the calm, clinical patient experience.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 120);
  static const Duration standard = Duration(milliseconds: 180);
  static const Duration entrance = Duration(milliseconds: 220);
  static const Curve easeOut = Curves.easeOutCubic;

  static Duration duration(BuildContext context, Duration preferred) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : preferred;
}
