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

import 'dart:convert';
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

  test('the scanner finds calls, and knows a comment from a call', () {
    // The control is a corpus, not a search of lib/. A raw `contains('zt(')`
    // made a comment that merely mentions the helper fail the build, which is
    // how a guard becomes something people edit instead of obey - and it also
    // proved nothing about the lexer, only about the files.
    //
    // This corpus is read by the same lexer the gate above uses, so the
    // invariant and the gate agree by construction: a comment does not count, a
    // call inside a string does not count, and a call inside an interpolation
    // does.
    const corpus = r"""
// zt('注释', 'in a comment') must not count
void f() {
  final a = zt('甲', 'A');
  final b = 'zt(甲, A)';
  final c = 'x ${zt('乙', 'B')} y';
}
""";
    final found = _Lexer(corpus, 'control.dart').calls();
    expect(found.map((c) => c.zh?.signature).toList(), ['甲', '乙'],
        reason: 'the lexer must see the call and the call inside the '
            'interpolation, and neither the comment nor the string literal');
    expect(found.map((c) => c.line).toList(), [3, 5],
        reason: 'the lexer must report the lines the calls are actually on');

    // And the scan still reaches across the tree rather than one enormous file,
    // which the control above would allow on its own. It counts the files the
    // walk read, not the files that still hold a call: the second number falls
    // by one every time a file is converted, so it would have to be renegotiated
    // on every batch, and a guard that is renegotiated is a guard that gets
    // lowered.
    expect(files.length, greaterThan(200),
        reason: 'the scan read only ${files.length} files: it is not reading '
            'lib/');
    expect(calls, isNotEmpty,
        reason: 'the scan found no call anywhere in lib/');
  });

  test('the arena and games layer never asks the process-wide language', () {
    // Batch 4's whole point: these screens read the language of the tree they
    // are drawn in. The check is the scanner above, not a search for the
    // string, so a comment that mentions ZT.code is a comment and only a real
    // read fails - the gate and the guard agree because they are one lexer.
    const converted = [
      'lib/presentation/arena',
      'lib/presentation/snake',
      'lib/presentation/match3',
      'lib/presentation/games',
    ];
    final offenders = <String>[];
    for (final dir in converted) {
      final files = Directory(dir)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final f in files) {
        final lex = _Lexer(f.readAsStringSync(), f.path);
        final found = lex.calls();
        if (found.isNotEmpty) {
          offenders.add('${f.path}: ${found.length} zt() call(s), first at '
              'line ${found.first.line}');
        }
        if (lex.ztCodeLines.isNotEmpty) {
          offenders.add(
              '${f.path}: reads ZT.code at line ${lex.ztCodeLines.first}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'the arena and games layer still asks a global which language '
            'it is in:\n${offenders.join('\n')}');
  });


  test('no top-level or static final freezes a language', () {
    // A `final` at the top of a file, or a static one in a class, is evaluated
    // once - on first read - and keeps that language for the life of the
    // process. It reads as correct in English, it is wrong for every viewer who
    // switches, and a call count cannot see it because each one holds a single
    // call. Four shipped this way; the sweep that found them is now this.
    //
    // Narrow on purpose. It looks for the helper and for ZT.code, in a
    // top-level or static `final` only. A `const` cannot call the helper, so a
    // const table of names (core/zt.dart's _namesZh) is data and stays out
    // without an exception list; a local `final` is rebuilt every time it is
    // reached, and an instance field belongs to an object, not to the process.
    const corpus = r"""
// a comment mentioning zt('甲', 'A') must not count
const _namesZh = {'a': '甲'};
final _frozen = [zt('甲', 'A')];

/// A doc comment directly above a declaration, which is how the quiz list was
/// written: the walk back stops at the blank line and must not mistake the
/// comment for the statement.
final _documented = [zt('丁', 'D')];
class C {
  static final _mood = ZT.code == 'zh' ? '心动' : 'Heartbeat';
  final _field = [zt('乙', 'B')];
}
void f() {
  final _built = [zt('丙', 'C')];
}
""";
    final caught = frozenDeclarations(corpus, 'control.dart');
    expect(caught.length, 3,
        reason: 'the detector must see both top-level finals, the documented '
            'one included, and the static one - and none of the comment, the '
            'const table, the instance field or the local: $caught');
    expect(caught[0], contains('_frozen'));
    expect(caught[1], contains('_documented'));
    expect(caught[2], contains('_mood'));

    expect(
        frozenDeclarations(
            File('lib/core/zt.dart').readAsStringSync(), 'lib/core/zt.dart'),
        isEmpty,
        reason: 'a const table of names is data; the resolver around it is what '
            'reads the global');

    final offenders = <String>[
      for (final path in files)
        ...frozenDeclarations(File(path).readAsStringSync(), path),
    ];
    expect(offenders, isEmpty,
        reason: 'these freeze the language they were built in:\n'
            '${offenders.join('\n')}');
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
    // The last file that read the process-wide default is the arena's social
    // service, and it now takes the locale it is drawn in: the Chinese half is
    // still there, behind ztFor, so a zh tree reads it and an en tree does not.
    final arena = File('lib/services/arena/arena_social.dart').readAsStringSync();
    expect(arena.contains("ztFor('云舒'"), isTrue,
        reason: 'the arena friend names no longer carry their Chinese half');
    expect(arena.contains("zt('云舒'"), isFalse,
        reason: 'the arena service must take the locale, not the global');
    // The screens converted to l10n keys since are checked the other way round:
    // the Chinese lives in app_zh.arb under the key the screen names, and the
    // zt() call that used to carry it is gone. Each conversion moves its file
    // from the map above to this one rather than dropping out of the guard.
    final zhArb = jsonDecode(File('lib/l10n/app_zh.arb').readAsStringSync())
        as Map<String, dynamic>;
    const converted = <String, String>{
      'lib/presentation/arena/arena_social_screen.dart': 'arenaSocialTitle',
      'lib/presentation/arena/arena_match_screen.dart': 'arenaMatchSettle',
      'lib/presentation/snake/snake_screen.dart': 'snakeGoldLantern',
      'lib/presentation/match3/match3_screen.dart': 'match3Title',
      'lib/presentation/drama/daily_hub.dart': 'dailyHubFortune',
      'lib/presentation/drama/taste_quiz.dart': 'tasteQuizTitle',
      // Batch 5, run one: the shared widgets.
      'lib/widgets/gold_seal.dart': 'sealTheEnd',
      'lib/widgets/bubble_layer.dart': 'bubbleCoinEarned',
      'lib/widgets/bond_constellation.dart': 'bondStarMap',
      'lib/widgets/world_picker.dart': 'worldClassic',
      'lib/widgets/world_entry.dart': 'worldClassic',
      'lib/widgets/share_card.dart': 'shareImage',
      // Batch 5, run two: the services.
      'lib/services/recommend.dart': 'recapNoStamps',
      // Batch 5, the character screens.
      'lib/presentation/character/progress_screen.dart': 'progressRecapOpen',
      'lib/presentation/character/character_choice_screen.dart': 'choiceTitle',
      'lib/presentation/character/recap_gallery_screen.dart': 'recapTitle',
      'lib/presentation/character/widgets/scene_unlocks_card.dart':
          'sceneUnlocksTitle',
      'lib/presentation/character/widgets/character_peek.dart': 'peekBackHome',
      // Batch 5, account and the rest.
      'lib/presentation/scrapbook/scrapbook_screen.dart': 'scrapbookTitle',
      'lib/presentation/app_settings/sound_settings_screen.dart':
          'soundDanmaku',
      'lib/presentation/watchparty/watchparty_lobby_screen.dart': 'watchNoDrama',
      'lib/presentation/trial/trial_screen.dart': 'trialFreeDays',
      'lib/presentation/account/coin_history_screen.dart': 'coinHistoryNet',
      'lib/presentation/onboarding/widgets/onboarding_hero_visual.dart':
          'onbHeroContinue',
      'lib/presentation/splash_screen/splash_screen.dart': 'splashTapToSkip',
    };
    converted.forEach((path, key) {
      final source = File(path).readAsStringSync();
      // Either shape counts: a local named l10n, or the lookup written inline
      // at the point of use for a member that has no local. What this asserts
      // is that the file draws the key its Chinese lives under, not which of
      // the two spellings it chose.
      expect(source.contains('l10n.$key') || source.contains(').$key'), isTrue,
          reason: '$path no longer draws $key');
      expect(zhArb[key], isA<String>(),
          reason: '$key has no Chinese value in app_zh.arb');
      expect(source.contains("zt('${zhArb[key]}'"), isFalse,
          reason: '$path carries both the key and a zt() copy of the same words');
    });
    // The watch party title used to be checked by its Chinese fallback inside
    // a zt() call. It draws a key now, so it is in the map above with the
    // rest, and the fallback check would only pass if the conversion had been
    // undone.
    expect(
        File('lib/presentation/watchparty/watchparty_lobby_screen.dart')
            .readAsStringSync()
            .contains('zt('),
        isFalse,
        reason: 'the watch party lobby went back to the two-language helper');
  });
}

/// One zt() call: where it is and what its two arguments look like.

/// The declarations that freeze a language: a top-level or static `final` whose
/// initialiser runs the helper or reads the global. Evaluated once, on first
/// read, and right in English - which is why four of them shipped.
///
/// `const` is out of scope by construction: a const initialiser cannot call the
/// helper or read the global, so a const table of names is data and needs no
/// exception here.
List<String> frozenDeclarations(String source, String path) {
  final lines = source.split('\n');
  final lex = _Lexer(source, path);
  final hits = <int>{
    ...lex.calls().map((c) => c.line),
    ...lex.ztCodeLines,
  };
  final out = <String>[];
  for (final line in hits) {
    final start = _frozenDeclStart(lines, line - 1);
    if (start == null) continue;
    out.add('$path:${start + 1}: ${lines[start].trim()}');
  }
  return out;
}

/// The line the statement owning [index] starts on, when that statement is a
/// top-level or static `final`. Null for everything else.
int? _frozenDeclStart(List<String> lines, int index) {
  var j = index;
  while (j > 0) {
    final prev = lines[j - 1].trimRight();
    if (prev.trim().isEmpty ||
        prev.endsWith(';') ||
        prev.endsWith('{') ||
        prev.endsWith('}') ||
        prev.endsWith(')')) {
      break;
    }
    j--;
  }
  // A doc comment sits directly above the declaration it describes, and the
  // walk back stops at the blank line above the comment - so without this the
  // start of the statement is read as the comment and the declaration is
  // never seen. engagement.dart's quiz list was missed exactly this way.
  while (j < index && (lines[j].trim().isEmpty || lines[j].trimLeft().startsWith('//'))) {
    j++;
  }
  final raw = lines[j];
  final text = raw.trimLeft();
  final isTopLevel = raw.length == text.length;
  final isStatic = text.startsWith('static ');
  if (!isTopLevel && !isStatic) return null;
  final decl = isStatic ? text.substring('static '.length) : text;
  if (decl.startsWith('final ') || decl.startsWith('late final ')) return j;
  return null;
}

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
  _Lexer(this.src, this.path, [int startLine = 1]) : _line = startLine;

  final String src;
  final String path;
  int _i = 0;
  int _line;

  /// Lines where the file reads ZT.code, found by the identifier branch and
  /// therefore never by a comment or a string.
  final List<int> ztCodeLines = <int>[];

  /// Calls found inside a string's ${...}, which the scan of the outer file
  /// cannot see: the interpolation is read by a second lexer, and until now
  /// that lexer's calls were thrown away. One call was hiding there -
  /// coin_history_screen's '${zt('净额', 'Net')} ...' - and the scanner's own
  /// count was the only thing that could have caught it, which it did.
  final List<_Zt> nested = <_Zt>[];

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
        if (name == 'ZT') {
          // A real read of the process-wide language, as opposed to a comment
          // that mentions it: this is the branch that reads identifiers, so
          // comments and strings never reach it.
          final save = _i;
          final saveLine = _line;
          _skipSpaceAndComments();
          if (!_atEnd && src[_i] == '.') {
            _i++;
            _skipSpaceAndComments();
            final member = _readIdent();
            if (member == 'code') ztCodeLines.add(saveLine);
          }
          _i = save;
          _line = saveLine;
          continue;
        }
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
    out.addAll(nested);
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
    final startLine = _line;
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
          s.interpolate(code, path, nested, startLine);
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

  void interpolate(String code, String path, List<_Zt> sink, int line) {
    text.write(_interpMark);
    final sub = _Lexer(code, path, line);
    // The calls, not only the strings: a zt() written inside ${...} is a call
    // site like any other and the rules below apply to it.
    sink.addAll(sub.calls());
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
