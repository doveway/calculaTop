import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_theme.dart';
import 'calc_button.dart';
import 'calculator_engine.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen>
    with SingleTickerProviderStateMixin {
  final _engine = CalculatorEngine();

  String _expression = '';
  String _result = '0';
  String _historyExpr = '';
  bool _justCalculated = false;
  bool _isScientific = false;
  bool _isInverse = false;

  late final AnimationController _sciCtrl;
  late final Animation<double> _sciAnim;

  @override
  void initState() {
    super.initState();
    _sciCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _sciAnim = CurvedAnimation(
      parent: _sciCtrl,
      curve: Curves.easeInOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void dispose() {
    _sciCtrl.dispose();
    super.dispose();
  }

  // ── Logic ──────────────────────────────────────────────────────────────────

  void _onButton(String action) {
    setState(() {
      switch (action) {
        case 'C':
          _expression = '';
          _result = '0';
          _historyExpr = '';
          _justCalculated = false;
        case '⌫':
          if (_expression.isNotEmpty) {
            _expression = _expression.substring(0, _expression.length - 1);
            _result = _expression.isEmpty ? '0' : _expression;
            _historyExpr = '';
          }
        case '=':
          _evaluate();
        case '±':
          _negate();
        case '%':
          if (_expression.isNotEmpty) {
            _expression += '/100';
            _result = _expression;
            _historyExpr = '';
          }
        case 'TOGGLE_SCI':
          _isScientific = !_isScientific;
          _isScientific ? _sciCtrl.forward() : _sciCtrl.reverse();
        case 'TOGGLE_DEG':
          _engine.isDegrees = !_engine.isDegrees;
        case 'TOGGLE_2ND':
          _isInverse = !_isInverse;
        default:
          _append(action);
      }
    });
  }

  void _append(String text) {
    if (_justCalculated) {
      _justCalculated = false;
      if (!_isOp(text)) {
        _expression = '';
        _historyExpr = '';
      }
    }
    _expression += text;
    _result = _expression;
    _historyExpr = '';
  }

  bool _isOp(String s) =>
      s == '+' || s == '-' || s == '×' || s == '÷' || s == '^' || s == '−';

  void _evaluate() {
    if (_expression.isEmpty) return;
    final closed = _engine.autoClose(_expression);
    try {
      final val = _engine.evaluate(closed);
      final res = _engine.formatResult(val);
      _historyExpr = closed;
      _result = res;
      _expression = res;
      _justCalculated = true;
    } catch (_) {
      _historyExpr = _expression;
      _result = 'Error';
      _expression = '';
      _justCalculated = false;
    }
  }

  void _negate() {
    if (_expression.isEmpty) return;
    _expression = _expression.startsWith('-')
        ? _expression.substring(1)
        : '-$_expression';
    _result = _expression;
  }

  // ── Button definitions ─────────────────────────────────────────────────────

  List<List<CalcButtonData>> get _sciRows => [
        [
          CalcButtonData(
            label: _engine.isDegrees ? 'Deg' : 'Rad',
            action: 'TOGGLE_DEG',
            type: ButtonType.scientific,
          ),
          CalcButtonData(
            label: '2nd',
            action: 'TOGGLE_2ND',
            type: ButtonType.scientific,
          ),
          const CalcButtonData(label: '(', type: ButtonType.scientific),
          const CalcButtonData(label: ')', type: ButtonType.scientific),
        ],
        [
          CalcButtonData(
            label: _isInverse ? 'sin⁻¹' : 'sin',
            action: _isInverse ? 'asin(' : 'sin(',
            type: ButtonType.scientific,
          ),
          CalcButtonData(
            label: _isInverse ? 'cos⁻¹' : 'cos',
            action: _isInverse ? 'acos(' : 'cos(',
            type: ButtonType.scientific,
          ),
          CalcButtonData(
            label: _isInverse ? 'tan⁻¹' : 'tan',
            action: _isInverse ? 'atan(' : 'tan(',
            type: ButtonType.scientific,
          ),
          CalcButtonData(
            label: _isInverse ? 'eˣ' : 'ln',
            action: _isInverse ? 'exp(' : 'ln(',
            type: ButtonType.scientific,
          ),
        ],
        [
          CalcButtonData(
            label: _isInverse ? '10ˣ' : 'log',
            action: _isInverse ? '10^(' : 'log(',
            type: ButtonType.scientific,
          ),
          CalcButtonData(
            label: _isInverse ? 'x²' : '√',
            action: _isInverse ? '^2' : 'sqrt(',
            type: ButtonType.scientific,
          ),
          CalcButtonData(
            label: _isInverse ? 'xʸ' : 'π',
            action: _isInverse ? '^' : 'π',
            type: ButtonType.scientific,
          ),
          CalcButtonData(
            label: _isInverse ? 'n!' : 'e',
            action: _isInverse ? '!' : 'e',
            type: ButtonType.scientific,
          ),
        ],
      ];

  static const _basicRows = [
    [
      CalcButtonData(label: 'C', type: ButtonType.functionKey),
      CalcButtonData(label: '±', type: ButtonType.functionKey),
      CalcButtonData(label: '%', type: ButtonType.functionKey),
      CalcButtonData(label: '÷', type: ButtonType.operator),
    ],
    [
      CalcButtonData(label: '7'),
      CalcButtonData(label: '8'),
      CalcButtonData(label: '9'),
      CalcButtonData(label: '×', type: ButtonType.operator),
    ],
    [
      CalcButtonData(label: '4'),
      CalcButtonData(label: '5'),
      CalcButtonData(label: '6'),
      CalcButtonData(label: '−', action: '-', type: ButtonType.operator),
    ],
    [
      CalcButtonData(label: '1'),
      CalcButtonData(label: '2'),
      CalcButtonData(label: '3'),
      CalcButtonData(label: '+', type: ButtonType.operator),
    ],
  ];

  // ── UI builders ────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 18, 4),
      child: Row(
        children: [
          // Branding
          RichText(
            text: const TextSpan(
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w300,
                letterSpacing: 1.5,
              ),
              children: [
                TextSpan(
                  text: 'CALCULA',
                  style: TextStyle(color: AppColors.textDim),
                ),
                TextSpan(
                  text: 'TOP',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const Spacer(),
          // Scientific mode toggle
          _SciToggleButton(
            active: _isScientific,
            onTap: () => _onButton('TOGGLE_SCI'),
          ),
        ],
      ),
    );
  }

  Widget _buildDisplay() {
    final isError = _result == 'Error';
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.surface, AppColors.surfaceAlt],
        ),
      ),
      child: Stack(
        children: [
          // Subtle top fade from background
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 40,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.background.withAlpha(200),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Bottom border glow
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 1,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    AppColors.textDim.withAlpha(180),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Top row: DEG/RAD badge + backspace
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // DEG / RAD badge (scientific mode only)
                    AnimatedOpacity(
                      opacity: _isScientific ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 250),
                      child: _BadgeChip(
                        label: _engine.isDegrees ? 'DEG' : 'RAD',
                        onTap: () => _onButton('TOGGLE_DEG'),
                      ),
                    ),
                    _BackspaceBtn(onTap: () => _onButton('⌫')),
                  ],
                ),
                const Spacer(),
                // Expression history
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _historyExpr.isEmpty
                      ? const SizedBox.shrink()
                      : Align(
                          key: ValueKey(_historyExpr),
                          alignment: Alignment.centerRight,
                          child: Text(
                            _historyExpr,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 18,
                              fontWeight: FontWeight.w300,
                              letterSpacing: -0.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                          ),
                        ),
                ),
                const SizedBox(height: 2),
                // Main result number
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.15),
                        end: Offset.zero,
                      ).animate(CurvedAnimation(
                          parent: anim, curve: Curves.easeOut)),
                      child: child,
                    ),
                  ),
                  child: Align(
                    key: ValueKey(_result),
                    alignment: Alignment.centerRight,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        _result,
                        style: TextStyle(
                          color: isError
                              ? Colors.redAccent.shade200
                              : AppColors.textPrimary,
                          fontSize: 78,
                          fontWeight: FontWeight.w100,
                          letterSpacing: -4,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Returns a bare Row – caller wraps in SizedBox with the correct height.
  Widget _buildRowWidget(List<CalcButtonData> row, double fontSize) {
    return Row(
      children: row
          .map((btn) => CalcButtonWidget(
                data: btn,
                isActive: btn.action == 'TOGGLE_2ND' && _isInverse,
                fontSize: fontSize,
                onTap: () => _onButton(btn.action),
              ))
          .toList(),
    );
  }

  Widget _buildBottomWidget(double fontSize) {
    return Row(
      children: [
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.all(5.5),
            child: _WideZeroButton(
                fontSize: fontSize, onTap: () => _onButton('0')),
          ),
        ),
        CalcButtonWidget(
          data: const CalcButtonData(label: '.'),
          fontSize: fontSize,
          onTap: () => _onButton('.'),
        ),
        CalcButtonWidget(
          data: const CalcButtonData(label: '=', type: ButtonType.equals),
          fontSize: fontSize,
          onTap: () => _onButton('='),
        ),
      ],
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final usable = mq.size.height - mq.padding.top - mq.padding.bottom;

    // Button heights: large in basic mode, smaller in sci mode.
    // Calculated so 8 rows fit comfortably at the sci end.
    const headerH = 52.0;
    final pool = (usable - headerH) * 0.70;
    final basicBtnH = (pool / 5).clamp(60.0, 96.0);
    final sciBtnH   = (pool / 8).clamp(48.0, 72.0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0C0D1C), AppColors.background],
              stops: [0.0, 0.6],
            ),
          ),
          child: SafeArea(
            // AnimatedBuilder rebuilds every frame so button heights and font
            // sizes interpolate smoothly during the mode-switch animation.
            child: AnimatedBuilder(
              animation: _sciAnim,
              builder: (context, _) {
                final t      = _sciAnim.value;
                final btnH   = lerpDouble(basicBtnH, sciBtnH, t)!;
                final fs     = lerpDouble(24.0, 16.0, t)!;

                return Column(
                  children: [
                    // Header – fixed
                    SizedBox(height: headerH, child: _buildHeader()),

                    // Display – Expanded: absorbs whatever space the buttons
                    // don't need, so nothing ever overflows.
                    Expanded(child: _buildDisplay()),

                    // Scientific rows – height animates 0 → 3*btnH
                    ClipRect(
                      child: SizedBox(
                        height: t * btnH * 3,
                        child: Column(
                          children: _sciRows
                              .map((r) => SizedBox(
                                    height: btnH,
                                    child: _buildRowWidget(r, fs),
                                  ))
                              .toList(),
                        ),
                      ),
                    ),

                    // Basic rows – fixed height that shrinks with sci mode
                    ..._basicRows.map((r) => SizedBox(
                          height: btnH,
                          child: _buildRowWidget(r, fs),
                        )),
                    SizedBox(
                      height: btnH,
                      child: _buildBottomWidget(fs),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ── Small helper widgets ───────────────────────────────────────────────────

class _SciToggleButton extends StatelessWidget {
  final bool active;
  final VoidCallback onTap;
  const _SciToggleButton({required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          gradient: active
              ? const LinearGradient(
                  colors: [Color(0xFF7048F0), Color(0xFF5030C8)],
                )
              : const LinearGradient(
                  colors: [Color(0xFF252540), Color(0xFF1C1C38)],
                ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? const Color(0xFF7048F0).withAlpha(160)
                : const Color(0xFF6060B0).withAlpha(180),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: active
                  ? const Color(0xFF6040E0).withAlpha(90)
                  : Colors.black.withAlpha(60),
              blurRadius: active ? 14 : 6,
            ),
          ],
        ),
        child: Text(
          'SCI',
          style: TextStyle(
            color: active
                ? Colors.white
                : const Color(0xFFAAAAAA),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _BadgeChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.textDim.withAlpha(140), width: 1),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.0,
          ),
        ),
      ),
    );
  }
}

class _BackspaceBtn extends StatefulWidget {
  final VoidCallback onTap;
  const _BackspaceBtn({required this.onTap});

  @override
  State<_BackspaceBtn> createState() => _BackspaceBtnState();
}

class _BackspaceBtnState extends State<_BackspaceBtn> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _pressed = true);
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.82 : 1.0,
        duration: const Duration(milliseconds: 80),
        child: Container(
          width: 44,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.surface.withAlpha(_pressed ? 200 : 100),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: AppColors.textDim.withAlpha(120),
              width: 0.8,
            ),
          ),
          child: const Icon(
            Icons.backspace_outlined,
            color: AppColors.textMuted,
            size: 17,
          ),
        ),
      ),
    );
  }
}

class _WideZeroButton extends StatefulWidget {
  final double fontSize;
  final VoidCallback onTap;
  const _WideZeroButton({required this.fontSize, required this.onTap});

  @override
  State<_WideZeroButton> createState() => _WideZeroButtonState();
}

class _WideZeroButtonState extends State<_WideZeroButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.lightImpact();
        setState(() => _pressed = true);
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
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
                      AppColors.numTop.withAlpha(160),
                      AppColors.numBot.withAlpha(160),
                    ]
                  : [AppColors.numTop, AppColors.numBot],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: Colors.white.withAlpha(12),
              width: 0.6,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(_pressed ? 60 : 130),
                blurRadius: _pressed ? 4 : 14,
                offset: Offset(0, _pressed ? 2 : 7),
                spreadRadius: _pressed ? 0 : -1,
              ),
            ],
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 26),
          child: Text(
            '0',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w400,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
