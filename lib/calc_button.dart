import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_theme.dart';

enum ButtonType { number, operator, equals, functionKey, scientific }

class CalcButtonData {
  final String label;
  final String action;
  final ButtonType type;
  final int flex;

  const CalcButtonData({
    required this.label,
    String? action,
    this.type = ButtonType.number,
    this.flex = 1,
  }) : action = action ?? label;
}

class CalcButtonWidget extends StatefulWidget {
  final CalcButtonData data;
  final bool isActive;
  final double fontSize;
  final VoidCallback onTap;

  const CalcButtonWidget({
    super.key,
    required this.data,
    required this.onTap,
    this.isActive = false,
    this.fontSize = 24,
  });

  @override
  State<CalcButtonWidget> createState() => _CalcButtonWidgetState();
}

class _CalcButtonWidgetState extends State<CalcButtonWidget>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;

  void _onDown(TapDownDetails _) {
    HapticFeedback.lightImpact();
    setState(() => _pressed = true);
  }

  void _onUp(TapUpDetails _) {
    setState(() => _pressed = false);
    widget.onTap();
  }

  void _onCancel() => setState(() => _pressed = false);

  (Color, Color) get _colors {
    final is2nd = widget.isActive && widget.data.action == 'TOGGLE_2ND';
    if (is2nd) return (const Color(0xFF7048F0), const Color(0xFF5030C8));
    switch (widget.data.type) {
      case ButtonType.operator:
        return (AppColors.opTop, AppColors.opBot);
      case ButtonType.equals:
        return (AppColors.eqTop, AppColors.eqBot);
      case ButtonType.functionKey:
        return (AppColors.fnTop, AppColors.fnBot);
      case ButtonType.scientific:
        return (AppColors.sciTop, AppColors.sciBot);
      case ButtonType.number:
        return (AppColors.numTop, AppColors.numBot);
    }
  }

  bool get _hasGlow =>
      widget.data.type == ButtonType.operator ||
      widget.data.type == ButtonType.equals ||
      (widget.isActive && widget.data.action == 'TOGGLE_2ND');

  Color get _glowColor {
    if (widget.isActive && widget.data.action == 'TOGGLE_2ND') {
      return const Color(0xFF6040E0);
    }
    return AppColors.accentGlow;
  }

  @override
  Widget build(BuildContext context) {
    final (top, bot) = _colors;

    return Expanded(
      flex: widget.data.flex,
      child: Padding(
        padding: const EdgeInsets.all(5.5),
        child: GestureDetector(
          onTapDown: _onDown,
          onTapUp: _onUp,
          onTapCancel: _onCancel,
          child: AnimatedScale(
            scale: _pressed ? 0.88 : 1.0,
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: const Alignment(-1, -1),
                  end: const Alignment(0.6, 1),
                  colors: _pressed
                      ? [
                          top.withAlpha(160),
                          bot.withAlpha(160),
                        ]
                      : [top, bot],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.white.withAlpha(
                    widget.data.type == ButtonType.operator ||
                            widget.data.type == ButtonType.equals
                        ? 25
                        : 12,
                  ),
                  width: 0.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(_pressed ? 60 : 130),
                    blurRadius: _pressed ? 4 : 14,
                    offset: Offset(0, _pressed ? 2 : 7),
                    spreadRadius: _pressed ? 0 : -1,
                  ),
                  if (_hasGlow && !_pressed)
                    BoxShadow(
                      color: _glowColor.withAlpha(90),
                      blurRadius: 20,
                      spreadRadius: 1,
                    ),
                ],
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      widget.data.label,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: widget.fontSize,
                        fontWeight:
                            widget.data.type == ButtonType.operator ||
                                    widget.data.type == ButtonType.equals
                                ? FontWeight.w500
                                : FontWeight.w400,
                        height: 1,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
