// zt(zh, en) is the app's two-language helper: the first argument is what a
// Chinese phone reads, the second is what an English phone reads. A first
// argument that still carries an English word ships English inside the Chinese
// build, and it hides in a place no screenshot review reliably reaches: the
// string is "translated", it is just translated into English with a Chinese
// label glued on.
//
// The rule this file enforces is about shape, not about the strings that
// happened to be wrong the day it was written: every zt() call in lib/ must
// take a Chinese first argument and an English second one. A brand name is the
// one deliberate exception and it is listed below by its exact first argument,
// so adding one is a visible edit here rather than an accident.
//
// The scanner below reads Dart source rather than running it: it skips
// comments, understands raw, single-line and triple-quoted strings, and reads
// into ${...} interpolations, because that is where one of these strings hid
// (a Chinese label interpolating an English default).

// What this scan cannot see, so a green run is not read as more than it is:
//
//  - It reads Dart source, not compiled code. A string assembled at runtime by
//    a builder, a map lookup or a value from the server is invisible here.
//  - A first argument that is not a literal is not judged. Eleven such call
//    sites exist in this tree and were read by hand; a twelfth can appear
//    without failing this test.
//  - A concatenated argument ('夜读' + something, or a constant folded from two
//    strings) is read as one string only when the pieces are adjacent
//    literals. If the pieces come from anywhere else the rule does not apply.
//  - It says nothing about whether the Chinese reads well, only that it is
//    Chinese and not the same string as the English.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// First arguments that are deliberately not Chinese: a product name reads the
/// same on both phones.
const _brandKeeps = <String>{
  '在 HERO Drama 观看',
};

/// First arguments that are deliberately neither language: symbols and numbers
/// that read the same everywhere. Empty today; an entry here needs a reason.
const _neutral = <String>{};

final _latin = RegExp(r'[A-Za-z]');
final _cjk = RegExp(r'[\u3400-\u9fff]');
final _space = RegExp(r'\s+');

/// Stands in for an interpolation inside a signature. No Latin, no Chinese, so
/// it cannot be mistaken for either language by the rules below.
const _interpMark = '…';

void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.path)
      .toList()
    ..sort();

  final calls = <_Zt>[
    for (final path in files)
      ..._Lexer(File(path).readAsStringSync(), path).calls(),
  ];

  test('the scanner sees the tree it is meant to police', () {
    // A scanner that silently stops finding calls would make every rule below
    // pass. There were 388 calls when this file was written.
    expect(calls.length, greaterThan(300),
        reason: 'only ${calls.length} zt() calls found: the scan is broken');
  });

  test('no zt() first argument carries a Latin word', () {
    final offenders = <String>[];
    for (final c in calls) {
      final zh = c.zh;
      if (zh == null || !zh.isLiteral) continue;
      if (zh.latin.isEmpty) continue;
      if (_brandKeeps.contains(zh.signature)) continue;
      offenders.add('${c.where}: ${zh.signature}');
    }
    expect(offenders, isEmpty,
        reason: 'English inside the Chinese argument of zt():\n'
            '${offenders.join('\n')}\n'
            'Write the Chinese the way a Chinese app would, and leave the '
            'second argument alone.');
  });

  test('no zt() first argument is left without Chinese', () {
    final offenders = <String>[];
    for (final c in calls) {
      final zh = c.zh;
      if (zh == null || !zh.isLiteral) continue;
      if (zh.hasCjk) continue;
      if (_brandKeeps.contains(zh.signature)) continue;
      if (_neutral.contains(zh.signature)) continue;
      offenders.add('${c.where}: ${zh.signature}');
    }
    expect(offenders, isEmpty,
        reason: 'first arguments that are not Chinese at all:\n'
            '${offenders.join('\n')}');
  });

  test('no zt() call says the same thing twice', () {
    final offenders = <String>[];
    for (final c in calls) {
      final zh = c.zh, en = c.en;
      if (zh == null || en == null) continue;
      if (!zh.isLiteral || !en.isLiteral) continue;
      if (zh.signature == en.signature) {
        offenders.add('${c.where}: ${zh.signature}');
      }
    }
    expect(offenders, isEmpty,
        reason: 'both arguments are the same string:\n'
            '${offenders.join('\n')}');
  });

  test('no zt() second argument carries Chinese', () {
    // The English half is what an English phone reads; Chinese in it is the
    // same bug in the other direction.
    final offenders = <String>[];
    for (final c in calls) {
      final en = c.en;
      if (en == null || !en.isLiteral) continue;
      if (en.hasCjk) offenders.add('${c.where}: ${en.signature}');
    }
    expect(offenders, isEmpty,
        reason: 'Chinese inside the English argument of zt():\n'
            '${offenders.join('\n')}');
  });

  test('the screens fixed today still read Chinese under zh', () {
    // The behaviour behind the rule: a sample of the strings that used to be
    // half English, as the source now writes them.
    const expected = <String, String>{
      'lib/presentation/drama/daily_hub.dart': '每日一签',
      'lib/presentation/drama/taste_quiz.dart': '品味测试',
      'lib/presentation/scrapbook/scrapbook_screen.dart': '剪贴簿 · 你的追剧回忆',
      'lib/presentation/arena/arena_social_screen.dart': '擂台',
      'lib/presentation/app_settings/sound_settings_screen.dart': '弹幕',
      'lib/presentation/snake/snake_screen.dart': '金灯笼：超级龙 10 秒，双倍分数，撞碎石柱',
    };
    expected.forEach((path, zh) {
      final source = File(path).readAsStringSync();
      expect(source.contains("zt('$zh'"), isTrue,
          reason: '$path no longer shows "$zh" under zh');
    });
    // The watch party title carries an English default inside its
    // interpolation, so it is checked by its fallback rather than by a whole
    // literal.
    expect(
        File('lib/presentation/watchparty/watchparty_lobby_screen.dart')
            .readAsStringSync()
            .contains('还没选剧'),
        isTrue,
        reason: 'the watch party lobby is back to an English fallback');
  });
}

/// One zt() call: where it is and what its two arguments look like.
class _Zt {
  _Zt(this.path, this.line, this.zh, this.en);

  final String path;
  final int line;
  final _Arg? zh;
  final _Arg? en;

  String get where => '$path:$line';
}

/// One argument of a zt() call, as far as it can be read from source.
class _Arg {
  _Arg(this.isLiteral, this.signature, this.latin, this.hasCjk);

  /// False when the argument is an expression, which this scanner cannot
  /// resolve without running the app.
  final bool isLiteral;

  /// The literal text, with each ${...} replaced by `…` and whitespace
  /// collapsed, so an allowlist entry is a string a reader can match by eye.
  final String signature;

  /// Literal fragments that carry Latin letters: the string's own text, plus
  /// any plain string default written inside an interpolation.
  final List<String> latin;

  final bool hasCjk;

  static _Arg nonLiteral() => _Arg(false, '', const [], false);
}

class _Lexer {
  _Lexer(this.src, this.path);

  final String src;
  final String path;
  int _i = 0;
  int _line = 1;

  /// Literal text of every string this lexer read, including strings nested
  /// inside interpolations. Used to inspect interpolation code.
  final List<String> strings = [];

  bool get _atEnd => _i >= src.length;

  String _at(int offset) => _i + offset < src.length ? src[_i + offset] : '';

  List<_Zt> calls() {
    final out = <_Zt>[];
    while (!_atEnd) {
      final c = src[_i];
      if (c == '\n') {
        _line++;
        _i++;
        continue;
      }
      if (c == '/' && _at(1) == '/') {
        _skipLineComment();
        continue;
      }
      if (c == '/' && _at(1) == '*') {
        _skipBlockComment();
        continue;
      }
      if (c == "'" || c == '"') {
        _readString();
        continue;
      }
      if (c == 'r' && (_at(1) == "'" || _at(1) == '"') && !_identBefore) {
        _i++;
        _readString(raw: true);
        continue;
      }
      if (_isIdentStart(c)) {
        final name = _readIdent();
        if (name == 'zt') {
          final line = _line;
          _skipSpaceAndComments();
          if (!_atEnd && src[_i] == '(') {
            _i++;
            final args = _readArgs();
            out.add(_Zt(path, line, args.isEmpty ? null : args.first,
                args.length > 1 ? args[1] : null));
          }
        }
        continue;
      }
      _i++;
    }
    return out;
  }

  bool get _identBefore =>
      _i > 0 && (_isIdentPart(src[_i - 1]) || src[_i - 1] == '.');

  bool _isIdentStart(String c) => c == '_' || RegExp(r'[A-Za-z]').hasMatch(c);

  bool _isIdentPart(String c) => RegExp(r'[A-Za-z0-9_$]').hasMatch(c);

  String _readIdent() {
    final start = _i;
    while (!_atEnd && _isIdentPart(src[_i])) {
      _i++;
    }
    return src.substring(start, _i);
  }

  void _skipLineComment() {
    while (!_atEnd && src[_i] != '\n') {
      _i++;
    }
  }

  void _skipBlockComment() {
    var depth = 0;
    while (!_atEnd) {
      if (src[_i] == '/' && _at(1) == '*') {
        depth++;
        _i += 2;
        continue;
      }
      if (src[_i] == '*' && _at(1) == '/') {
        depth--;
        _i += 2;
        if (depth == 0) return;
        continue;
      }
      if (src[_i] == '\n') _line++;
      _i++;
    }
  }

  void _skipSpaceAndComments() {
    while (!_atEnd) {
      final c = src[_i];
      if (c == '\n') {
        _line++;
        _i++;
      } else if (c == ' ' || c == '\t' || c == '\r') {
        _i++;
      } else if (c == '/' && _at(1) == '/') {
        _skipLineComment();
      } else if (c == '/' && _at(1) == '*') {
        _skipBlockComment();
      } else {
        return;
      }
    }
  }

  List<_Arg> _readArgs() {
    final args = <_Arg>[];
    while (!_atEnd) {
      _skipSpaceAndComments();
      if (_atEnd) break;
      if (src[_i] == ')') {
        _i++;
        break;
      }
      if (src[_i] == ',') {
        _i++;
        continue;
      }
      if (src[_i] == "'" || src[_i] == '"') {
        final s = _readString();
        _skipSpaceAndComments();
        // Adjacent literals are one argument in Dart: 'a' 'b'.
        while (!_atEnd && (src[_i] == "'" || src[_i] == '"')) {
          s.merge(_readString());
          _skipSpaceAndComments();
        }
        args.add(s.toArg());
      } else if (src[_i] == 'r' && (_at(1) == "'" || _at(1) == '"')) {
        _i++;
        args.add(_readString(raw: true).toArg());
      } else {
        _skipExpression();
        args.add(_Arg.nonLiteral());
      }
      _skipSpaceAndComments();
      if (!_atEnd && src[_i] == ',') {
        _i++;
        continue;
      }
      if (!_atEnd && src[_i] == ')') {
        _i++;
        break;
      }
      break;
    }
    return args;
  }

  /// Consume an argument that is not a literal, up to the top-level comma or
  /// closing paren.
  void _skipExpression() {
    var depth = 0;
    while (!_atEnd) {
      final c = src[_i];
      if (c == '/' && _at(1) == '/') {
        _skipLineComment();
        continue;
      }
      if (c == '/' && _at(1) == '*') {
        _skipBlockComment();
        continue;
      }
      if (c == "'" || c == '"') {
        _readString();
        continue;
      }
      if (c == '(' || c == '[' || c == '{') {
        depth++;
        _i++;
        continue;
      }
      if (c == ')' || c == ']' || c == '}') {
        if (depth == 0) return;
        depth--;
        _i++;
        continue;
      }
      if (c == ',' && depth == 0) return;
      if (c == '\n') _line++;
      _i++;
    }
  }

  _Str _readString({bool raw = false}) {
    final s = _Str();
    final quote = src[_i];
    final triple = _at(1) == quote && _at(2) == quote;
    _i += triple ? 3 : 1;
    while (!_atEnd) {
      final c = src[_i];
      if (c == '\n') {
        if (!triple) break; // unterminated single-line string; stop here
        _line++;
        s.text.write(c);
        _i++;
        continue;
      }
      if (!raw && c == r'\') {
        // An escape: keep the escaped character, skip the backslash.
        if (_at(1) == '\n') _line++;
        s.text.write(_at(1));
        _i += 2;
        continue;
      }
      if (!raw && c == r'$') {
        if (_at(1) == '{') {
          final code = _readInterpolation();
          s.interpolate(code, path);
          continue;
        }
        if (_isIdentPart(_at(1))) {
          _i++; // the $
          _readIdent();
          s.text.write(_interpMark);
          continue;
        }
      }
      if (c == quote) {
        if (!triple) {
          _i++;
          break;
        }
        if (_at(1) == quote && _at(2) == quote) {
          _i += 3;
          break;
        }
        s.text.write(c);
        _i++;
        continue;
      }
      s.text.write(c);
      _i++;
    }
    strings.add(s.signature);
    return s;
  }

  /// Read a ${...} body, returning its source with the braces removed.
  String _readInterpolation() {
    _i += 2; // ${
    final start = _i;
    var depth = 1;
    while (!_atEnd) {
      final c = src[_i];
      if (c == "'" || c == '"') {
        _readString();
        continue;
      }
      if (c == '{') depth++;
      if (c == '}') {
        depth--;
        if (depth == 0) {
          final code = src.substring(start, _i);
          _i++;
          return code;
        }
      }
      if (c == '\n') _line++;
      _i++;
    }
    return src.substring(start);
  }
}

class _Str {
  final StringBuffer text = StringBuffer();
  final List<String> latin = [];
  bool hasCjk = false;

  /// Literal text with each interpolation replaced by `<i>`.
  String get signature => text.toString().replaceAll(_space, ' ').trim();

  void interpolate(String code, String path) {
    text.write(_interpMark);
    final sub = _Lexer(code, path)..calls();
    for (final nested in sub.strings) {
      if (_latin.hasMatch(nested)) latin.add(nested);
      if (_cjk.hasMatch(nested)) hasCjk = true;
    }
  }

  void merge(_Str other) {
    text.write(other.text);
    latin.addAll(other.latin);
    hasCjk = hasCjk || other.hasCjk;
  }

  _Arg toArg() {
    final own = signature;
    final fragments = <String>[
      if (_latin.hasMatch(own)) own,
      ...latin,
    ];
    return _Arg(true, own, fragments, hasCjk || _cjk.hasMatch(own));
  }
}
