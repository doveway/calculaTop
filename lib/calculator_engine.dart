import 'dart:math' as math;

class CalculatorEngine {
  bool isDegrees = true;

  double _toRad(double x) => isDegrees ? x * math.pi / 180.0 : x;
  double _fromRad(double x) => isDegrees ? x * 180.0 / math.pi : x;

  String formatResult(double value) {
    if (value.isNaN) return 'Error';
    if (value.isInfinite) return value > 0 ? '∞' : '-∞';
    if (value == value.truncateToDouble() && value.abs() < 1e15) {
      return value.toInt().toString();
    }
    String s = value.toStringAsPrecision(10);
    if (s.contains('.') && !s.contains('e')) {
      s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return s;
  }

  late String _src;
  late int _pos;

  double evaluate(String expression) {
    _src = _preprocess(expression);
    _pos = 0;
    if (_src.isEmpty) return 0;
    final result = _parseExpr();
    if (_pos < _src.length) {
      throw Exception('Unexpected: ${_src[_pos]}');
    }
    return result;
  }

  String _preprocess(String expr) {
    String s = expr
        .replaceAll(' ', '')
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll('π', 'pi');
    return _insertImplicitMultiply(s);
  }

  String _insertImplicitMultiply(String s) {
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      final c = s[i];
      buf.write(c);
      if (i + 1 >= s.length) continue;
      final n = s[i + 1];
      final cCode = c.codeUnitAt(0);
      final nCode = n.codeUnitAt(0);
      final cIsDigitOrDot =
          (cCode >= 48 && cCode <= 57) || cCode == 46; // 0-9 or .
      final nIsLetter =
          (nCode >= 97 && nCode <= 122) || (nCode >= 65 && nCode <= 90);
      final nIsDigit = nCode >= 48 && nCode <= 57;
      if (cIsDigitOrDot && (n == '(' || nIsLetter)) buf.write('*');
      if (c == ')' && (nIsDigit || nIsLetter || n == '(')) buf.write('*');
    }
    return buf.toString();
  }

  String autoClose(String expr) {
    int depth = 0;
    for (final c in expr.runes) {
      if (c == 40) depth++; // (
      if (c == 41) depth--; // )
    }
    if (depth > 0) expr += ')' * depth;
    return expr;
  }

  double _parseExpr() => _parseAddSub();

  double _parseAddSub() {
    double r = _parseMulDiv();
    while (_pos < _src.length) {
      if (_src[_pos] == '+') {
        _pos++;
        r += _parseMulDiv();
      } else if (_src[_pos] == '-') {
        _pos++;
        r -= _parseMulDiv();
      } else {
        break;
      }
    }
    return r;
  }

  double _parseMulDiv() {
    double r = _parsePow();
    while (_pos < _src.length) {
      final c = _src[_pos];
      if (c == '*') {
        _pos++;
        r *= _parsePow();
      } else if (c == '/') {
        _pos++;
        final d = _parsePow();
        if (d == 0) throw Exception('Division by zero');
        r /= d;
      } else if (c == '%') {
        _pos++;
        r = r % _parsePow();
      } else {
        break;
      }
    }
    return r;
  }

  double _parsePow() {
    double base = _parseUnary();
    if (_pos < _src.length && _src[_pos] == '^') {
      _pos++;
      final exp = _parsePow(); // right-associative
      base = math.pow(base, exp).toDouble();
    }
    return base;
  }

  double _parseUnary() {
    if (_pos < _src.length && _src[_pos] == '-') {
      _pos++;
      return -_parsePostfix();
    }
    if (_pos < _src.length && _src[_pos] == '+') {
      _pos++;
    }
    return _parsePostfix();
  }

  double _parsePostfix() {
    double val = _parsePrimary();
    while (_pos < _src.length && _src[_pos] == '!') {
      _pos++;
      val = _factorial(val.round()).toDouble();
    }
    return val;
  }

  double _parsePrimary() {
    if (_pos >= _src.length) throw Exception('Unexpected end');
    final c = _src[_pos];
    final code = c.codeUnitAt(0);
    if ((code >= 48 && code <= 57) || code == 46) return _parseNumber();
    if (c == '(') {
      _pos++;
      final val = _parseExpr();
      if (_pos < _src.length && _src[_pos] == ')') _pos++;
      return val;
    }
    if ((code >= 97 && code <= 122) || (code >= 65 && code <= 90)) {
      return _parseFuncOrConst();
    }
    throw Exception('Unexpected: $c');
  }

  double _parseNumber() {
    final start = _pos;
    while (_pos < _src.length) {
      final code = _src[_pos].codeUnitAt(0);
      if (!((code >= 48 && code <= 57) || code == 46)) break;
      _pos++;
    }
    // Scientific notation: 1.5e10 / 1.5E-3
    if (_pos < _src.length && (_src[_pos] == 'e' || _src[_pos] == 'E')) {
      final peek = _pos + 1;
      if (peek < _src.length) {
        final pc = _src[peek].codeUnitAt(0);
        if ((pc >= 48 && pc <= 57) || pc == 43 || pc == 45) {
          _pos++;
          if (_src[_pos] == '+' || _src[_pos] == '-') _pos++;
          while (_pos < _src.length) {
            final code = _src[_pos].codeUnitAt(0);
            if (!(code >= 48 && code <= 57)) break;
            _pos++;
          }
        }
      }
    }
    return double.parse(_src.substring(start, _pos));
  }

  double _parseFuncOrConst() {
    final start = _pos;
    while (_pos < _src.length) {
      final code = _src[_pos].codeUnitAt(0);
      final isAlpha =
          (code >= 97 && code <= 122) || (code >= 65 && code <= 90);
      final isDigit = code >= 48 && code <= 57;
      if (!isAlpha && !isDigit && _src[_pos] != '_') break;
      _pos++;
    }
    final name = _src.substring(start, _pos);

    switch (name) {
      case 'pi':
        return math.pi;
      case 'e':
        return math.e;
    }

    if (_pos >= _src.length || _src[_pos] != '(') {
      throw Exception('Expected ( after $name');
    }
    _pos++; // consume (
    final arg = _parseExpr();
    if (_pos < _src.length && _src[_pos] == ')') _pos++;

    switch (name) {
      case 'sin':
        return math.sin(_toRad(arg));
      case 'cos':
        return math.cos(_toRad(arg));
      case 'tan':
        return math.tan(_toRad(arg));
      case 'asin':
        return _fromRad(math.asin(arg));
      case 'acos':
        return _fromRad(math.acos(arg));
      case 'atan':
        return _fromRad(math.atan(arg));
      case 'sinh':
        return (math.exp(arg) - math.exp(-arg)) / 2;
      case 'cosh':
        return (math.exp(arg) + math.exp(-arg)) / 2;
      case 'tanh':
        final sh = (math.exp(arg) - math.exp(-arg)) / 2;
        final ch = (math.exp(arg) + math.exp(-arg)) / 2;
        return sh / ch;
      case 'sqrt':
        if (arg < 0) throw Exception('√ of negative');
        return math.sqrt(arg);
      case 'cbrt':
        return arg < 0
            ? -math.pow(-arg, 1 / 3.0).toDouble()
            : math.pow(arg, 1 / 3.0).toDouble();
      case 'log':
        if (arg <= 0) throw Exception('log of non-positive');
        return math.log(arg) / math.ln10;
      case 'ln':
        if (arg <= 0) throw Exception('ln of non-positive');
        return math.log(arg);
      case 'exp':
        return math.exp(arg);
      case 'abs':
        return arg.abs();
      default:
        throw Exception('Unknown function: $name');
    }
  }

  int _factorial(int n) {
    if (n < 0) throw Exception('Factorial of negative');
    if (n > 20) throw Exception('Factorial too large');
    if (n <= 1) return 1;
    return n * _factorial(n - 1);
  }
}
