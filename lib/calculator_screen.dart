import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_theme.dart';
import 'calc_button.dart';
import 'calculator_engine.dart';

// ── History entry ──────────────────────────────────────────────────────────
class _HistoryEntry {
  final String expression;
  final String result;
  const _HistoryEntry(this.expression, this.result);
}

// ── Main screen ────────────────────────────────────────────────────────────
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
  String _liveResult = '';       // real-time evaluation while typing
  bool _justCalculated = false;
  bool _isScientific = false;
  bool _isInverse = false;

  final List<_HistoryEntry> _history = [];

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

  // ── Display helpers ────────────────────────────────────────────────────────

  // While typing, if the expression already evaluates to something useful,
  // show that as the main number and move the raw expression to the top line.
  bool get _showingLive => !_justCalculated && _liveResult.isNotEmpty;

  String get _topText => _showingLive ? _expression : _historyExpr;
  String get _mainText => _showingLive ? _liveResult : _result;

  void _updateLiveResult() {
    if (_expression.isEmpty || _expression == '-') {
      _liveResult = '';
      return;
    }
    try {
      final val = _engine.evaluate(_engine.autoClose(_expression));
      final res = _engine.formatResult(val);
      // Only show if it's different from what the user is currently typing
      // (e.g. suppress when expression is just "5" — live result "5" adds nothing)
      _liveResult = (res != _expression) ? res : '';
    } catch (_) {
      _liveResult = '';
    }
  }

  // ── Logic ──────────────────────────────────────────────────────────────────

  void _onButton(String action) {
    setState(() {
      switch (action) {
        case 'C':
          _expression = '';
          _result = '0';
          _historyExpr = '';
          _liveResult = '';
          _justCalculated = false;
        case '⌫':
          if (_expression.isNotEmpty) {
            _expression = _expression.substring(0, _expression.length - 1);
            _historyExpr = '';
            _result = _expression.isEmpty ? '0' : _expression;
            _updateLiveResult();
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
            _updateLiveResult();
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
      _historyExpr = '';
      if (!_isOp(text)) _expression = '';
    }
    _expression += text;
    _result = _expression;
    _historyExpr = '';
    _updateLiveResult();
  }

  bool _isOp(String s) =>
      s == '+' || s == '-' || s == '×' || s == '÷' || s == '^' || s == '−';

  void _evaluate() {
    if (_expression.isEmpty) return;
    final closed = _engine.autoClose(_expression);
    try {
      final val = _engine.evaluate(closed);
      final res = _engine.formatResult(val);
      // Save to history
      _history.insert(0, _HistoryEntry(closed, res));
      if (_history.length > 200) _history.removeLast();
      _historyExpr = closed;
      _result = res;
      _liveResult = '';
      _expression = res;
      _justCalculated = true;
    } catch (_) {
      _historyExpr = _expression;
      _result = 'Error';
      _liveResult = '';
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
    _historyExpr = '';
    _updateLiveResult();
  }

  void _restoreFromHistory(_HistoryEntry entry) {
    setState(() {
      _expression = entry.result;
      _result = entry.result;
      _historyExpr = entry.expression;
      _liveResult = '';
      _justCalculated = true;
    });
  }

  void _showHistory() {
    if (_history.isEmpty) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _HistorySheet(
        history: _history,
        onSelect: (entry) {
          Navigator.pop(context);
          _restoreFromHistory(entry);
        },
        onClear: () {
          Navigator.pop(context);
          setState(() => _history.clear());
        },
      ),
    );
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
                    style: TextStyle(color: AppColors.textDim)),
                TextSpan(
                    text: 'TOP',
                    style: TextStyle(color: AppColors.textMuted)),
              ],
            ),
          ),
          const Spacer(),
          _SciToggleButton(
            active: _isScientific,
            onTap: () => _onButton('TOGGLE_SCI'),
          ),
        ],
      ),
    );
  }

  Widget _buildDisplay() {
    final isError = _mainText == 'Error';
    return GestureDetector(
      // Swipe up to open history
      onVerticalDragEnd: (d) {
        if ((d.primaryVelocity ?? 0) < -400) _showHistory();
      },
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.surface, AppColors.surfaceAlt],
          ),
        ),
        child: Stack(
          children: [
            // Top fade
            Positioned(
              top: 0, left: 0, right: 0, height: 40,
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
            // Bottom divider
            Positioned(
              bottom: 0, left: 0, right: 0, height: 1,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Top bar: DEG/RAD badge  |  history + backspace
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      AnimatedOpacity(
                        opacity: _isScientific ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 250),
                        child: _BadgeChip(
                          label: _engine.isDegrees ? 'DEG' : 'RAD',
                          onTap: () => _onButton('TOGGLE_DEG'),
                        ),
                      ),
                      Row(
                        children: [
                          _HistoryIconBtn(
                            hasHistory: _history.isNotEmpty,
                            onTap: _showHistory,
                          ),
                          const SizedBox(width: 8),
                          _BackspaceBtn(onTap: () => _onButton('⌫')),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),

                  // Top expression line (history expr or raw expression during live)
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: _topText.isEmpty
                        ? const SizedBox.shrink()
                        : Align(
                            key: ValueKey(_topText),
                            alignment: Alignment.centerRight,
                            child: Text(
                              _topText,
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

                  // Main number — live result or final result
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.12),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(
                            parent: anim, curve: Curves.easeOut)),
                        child: child,
                      ),
                    ),
                    child: Align(
                      key: ValueKey(_mainText),
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          _mainText,
                          style: TextStyle(
                            color: isError
                                ? Colors.redAccent.shade200
                                : _showingLive
                                    // live preview: slightly muted orange tint
                                    ? const Color(0xFFFFD0A0)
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
      ),
    );
  }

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
    const headerH = 52.0;
    final pool = (usable - headerH) * 0.70;
    final basicBtnH = (pool / 5).clamp(60.0, 96.0);
    final sciBtnH = (pool / 8).clamp(48.0, 72.0);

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
            child: AnimatedBuilder(
              animation: _sciAnim,
              builder: (context, _) {
                final t = _sciAnim.value;
                final btnH = lerpDouble(basicBtnH, sciBtnH, t)!;
                final fs = lerpDouble(24.0, 16.0, t)!;
                return Column(
                  children: [
                    SizedBox(height: headerH, child: _buildHeader()),
                    Expanded(child: _buildDisplay()),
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
                    ..._basicRows.map((r) =>
                        SizedBox(height: btnH, child: _buildRowWidget(r, fs))),
                    SizedBox(height: btnH, child: _buildBottomWidget(fs)),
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
                  colors: [Color(0xFF7048F0), Color(0xFF5030C8)])
              : const LinearGradient(
                  colors: [Color(0xFF252540), Color(0xFF1C1C38)]),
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
            color: active ? Colors.white : const Color(0xFFAAAAAA),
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
          border:
              Border.all(color: AppColors.textDim.withAlpha(140), width: 1),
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

class _HistoryIconBtn extends StatelessWidget {
  final bool hasHistory;
  final VoidCallback onTap;
  const _HistoryIconBtn({required this.hasHistory, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (hasHistory) {
          HapticFeedback.lightImpact();
          onTap();
        }
      },
      child: Container(
        width: 44,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.surface.withAlpha(hasHistory ? 120 : 60),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppColors.textDim.withAlpha(hasHistory ? 140 : 60),
            width: 0.8,
          ),
        ),
        child: Icon(
          Icons.history_rounded,
          color: hasHistory ? AppColors.textMuted : AppColors.textDim,
          size: 18,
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
                  ? [AppColors.numTop.withAlpha(160), AppColors.numBot.withAlpha(160)]
                  : [AppColors.numTop, AppColors.numBot],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withAlpha(12), width: 0.6),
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

// ── History bottom sheet ───────────────────────────────────────────────────

class _HistorySheet extends StatelessWidget {
  final List<_HistoryEntry> history;
  final void Function(_HistoryEntry) onSelect;
  final VoidCallback onClear;

  const _HistorySheet({
    required this.history,
    required this.onSelect,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.58,
      minChildSize: 0.30,
      maxChildSize: 0.92,
      snap: true,
      snapSizes: const [0.58, 0.92],
      builder: (context, scrollCtrl) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 12, bottom: 4),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.textDim,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.history_rounded,
                        color: AppColors.textMuted, size: 20),
                    const SizedBox(width: 10),
                    const Text(
                      'History',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: onClear,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withAlpha(25),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: Colors.redAccent.withAlpha(60), width: 1),
                        ),
                        child: const Text(
                          'Clear',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Divider
              Container(
                height: 1,
                color: AppColors.textDim.withAlpha(80),
              ),
              // List
              Expanded(
                child: ListView.separated(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: history.length,
                  separatorBuilder: (context, index) => Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    color: AppColors.textDim.withAlpha(50),
                  ),
                  itemBuilder: (_, i) => _HistoryItem(
                    entry: history[i],
                    onTap: () => onSelect(history[i]),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryItem extends StatefulWidget {
  final _HistoryEntry entry;
  final VoidCallback onTap;
  const _HistoryItem({required this.entry, required this.onTap});

  @override
  State<_HistoryItem> createState() => _HistoryItemState();
}

class _HistoryItemState extends State<_HistoryItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.selectionClick();
        setState(() => _pressed = true);
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        color: _pressed
            ? Colors.white.withAlpha(12)
            : Colors.transparent,
        padding:
            const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Expression
            Expanded(
              child: Text(
                widget.entry.expression,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 15,
                  fontWeight: FontWeight.w300,
                  letterSpacing: -0.2,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 16),
            // Result
            Text(
              widget.entry.result,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 26,
                fontWeight: FontWeight.w200,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(width: 4),
            // Restore arrow
            const Icon(Icons.north_west_rounded,
                color: AppColors.textDim, size: 14),
          ],
        ),
      ),
    );
  }
}
