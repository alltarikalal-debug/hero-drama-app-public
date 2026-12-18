// A Text() with an English literal inside it is copy that no locale can
// change: a Chinese phone renders it in English, and no reviewer sees it
// unless they open that screen in that language. The zt() sweep found the
// same bug in the two-language helper; this file is about the other shape,
// plain hardcoded Text.
//
// The list of offenders today is short and is kept below rather than fixed in
// one go, because each one needs a decision (a real key, a brand that stays
// Latin, a number). The test is a ratchet: a new English Text in
// lib/presentation fails here, and fixing one of the known ones fails here
// until its entry is deleted, so the list only ever shrinks.
//
// Scope: lib/presentation, Text() with a literal first argument, English word
// (two or more Latin letters) and no Chinese, interpolations ignored.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// English Text() copy that is already in the tree. Every entry is a decision
/// that has not been made yet, or a deliberate keep (a brand name, a symbol
/// that reads the same in both languages).
const _knownEnglish = <String, List<String>>{
  // Real copy that still needs a key. There is none left: the three the scan
  // found are keys now, and everything below is a deliberate keep. A new one
  // fails the first test until it is fixed or listed here with its reason.
  'lib/presentation/drama/episode_player_screen.dart': [
    // A plan name the store sells in English everywhere.
    'VIP',
  ],
  // Deliberate keeps.
  'lib/presentation/maintenance/maintenance_screen.dart': ['HERO DRAMA'],
  'lib/presentation/legal/legal_screens.dart': ['HERO DRAMA'],
  'lib/presentation/auth/login_screen.dart': ['HERO DRAMA'],
};

final _latinWord = RegExp(r'[A-Za-z]{2,}');
final _cjk = RegExp(r'[\u3400-\u9fff]');
final _space = RegExp(r'\s+');

void main() {
  final files = Directory('lib/presentation')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map((f) => f.path)
      .toList()
    ..sort();

  final literals = <_TextLiteral>[
    for (final path in files)
      ..._TextScan(File(path).readAsStringSync(), path).literals(),
  ];

  test('the scanner sees the screens it is meant to police', () {
    // A scanner that stops finding Text() calls would make both rules below
    // pass silently.
    expect(literals.length, greaterThan(40),
        reason:
            'only ${literals.length} Text() literals found: scan is broken');
  });

  test('no new English Text() reaches a screen', () {
    final offenders = <String>[];
    for (final l in literals) {
      if (!l.isEnglish) continue;
      final known = _knownEnglish[l.path];
      if (known != null && known.contains(l.text)) continue;
      offenders.add('${l.where}: ${l.text}');
    }
    expect(offenders, isEmpty,
        reason: 'hardcoded English in a user-facing Text():\n'
            '${offenders.join('\n')}\n'
            'Route the copy through AppLocalizations, or add it to '
            '_knownEnglish with the reason it stays English.');
  });

  test('a fixed string leaves the list behind', () {
    // Without this, the list above turns into a graveyard of strings that no
    // longer exist and the next reader cannot tell which entries are live.
    final live = <String>{
      for (final l in literals) '${l.path}\u0000${l.text}',
    };
    final stale = <String>[];
    _knownEnglish.forEach((path, texts) {
      for (final text in texts) {
        if (!live.contains('$path\u0000$text')) stale.add('$path: $text');
      }
    });
    expect(stale, isEmpty,
        reason: 'these strings are no longer hardcoded, delete their entries:\n'
            '${stale.join('\n')}');
  });

  test('no all-caps English label survives on a card or a chip', () {
    // The badge labels (NEW / HOT / EXCLUSIVE / DUBBED) were returned from a
    // switch rather than written in a Text(), so the scan above could not see
    // them. A chip label is short, upper case and Latin: that shape is easy to
    // spot, and it is the one a viewer reads first on a poster.
    //
    // The English half of a zt() pair is not a defect: the Chinese half is
    // what a zh viewer reads. Those are removed before the scan, which is why
    // 'SCORE' in zt('得分', 'SCORE') passes and a bare 'SCORE' does not.
    const allowed = <String>{
      'VIP', // the plan name, the same word in both languages
      'HERO DRAMA', // the brand
      'DELETE', // the word you type to confirm account deletion: stays Latin
      'QQ', // a platform name
      'EN', // a language code
      // Not copy: RIFF/WAVE are WAV chunk identifiers in snake_sfx.dart.
      'RIFF',
      'WAVE',
    };
    final allCaps = RegExp(r"'([A-Z][A-Z ]{1,})'");
    final ztCall = RegExp(r'zt\([^()]*\)');
    final offenders = <String>[];
    for (final path in files) {
      final source = File(path).readAsStringSync();
      final lines = source.split('\n');
      for (var i = 0; i < lines.length; i++) {
        var line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        line = line.replaceAll(ztCall, 'zt()');
        for (final m in allCaps.allMatches(line)) {
          final label = m.group(1)!;
          if (allowed.contains(label)) continue;
          offenders.add('$path:${i + 1}: $label');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'all-caps English labels:\n${offenders.join('\n')}');
  });
}

/// One Text() call whose first argument is a literal.
class _TextLiteral {
  _TextLiteral(this.path, this.line, this.text);

  final String path;
  final int line;

  /// The literal with every interpolation removed and whitespace collapsed.
  final String text;

  String get where => '$path:$line';

  bool get isEnglish => _latinWord.hasMatch(text) && !_cjk.hasMatch(text);
}

class _TextScan {
  _TextScan(this.src, this.path);

  final String src;
  final String path;
  int _i = 0;
  int _line = 1;

  bool get _atEnd => _i >= src.length;

  String _at(int offset) => _i + offset < src.length ? src[_i + offset] : '';

  List<_TextLiteral> literals() {
    final out = <_TextLiteral>[];
    while (!_atEnd) {
      final c = src[_i];
      if (c == '\n') {
        _line++;
        _i++;
        continue;
      }
      if (c == '/' && _at(1) == '/') {
        while (!_atEnd && src[_i] != '\n') {
          _i++;
        }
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
      if (_isIdentStart(c)) {
        final start = _i;
        while (!_atEnd && _isIdentPart(src[_i])) {
          _i++;
        }
        final name = src.substring(start, _i);
        final afterDot = start > 0 && src[start - 1] == '.';
        if (name == 'Text' && !afterDot) {
          final line = _line;
          _skipSpace();
          if (!_atEnd && src[_i] == '(') {
            _i++;
            _skipSpace();
            if (!_atEnd && (src[_i] == "'" || src[_i] == '"')) {
              final text = _readString();
              out.add(_TextLiteral(path, line, text));
            }
          }
        }
        continue;
      }
      _i++;
    }
    return out;
  }

  bool _isIdentStart(String c) => c == '_' || RegExp(r'[A-Za-z]').hasMatch(c);

  bool _isIdentPart(String c) => RegExp(r'[A-Za-z0-9_$]').hasMatch(c);

  void _skipSpace() {
    while (!_atEnd) {
      final c = src[_i];
      if (c == '\n') {
        _line++;
        _i++;
      } else if (c == ' ' || c == '\t' || c == '\r') {
        _i++;
      } else if (c == '/' && _at(1) == '/') {
        while (!_atEnd && src[_i] != '\n') {
          _i++;
        }
      } else if (c == '/' && _at(1) == '*') {
        _skipBlockComment();
      } else {
        return;
      }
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

  /// Read a string literal and return its text with interpolations removed.
  String _readString() {
    final quote = src[_i];
    final triple = _at(1) == quote && _at(2) == quote;
    _i += triple ? 3 : 1;
    final out = StringBuffer();
    while (!_atEnd) {
      final c = src[_i];
      if (c == '\n') {
        if (!triple) break;
        _line++;
        out.write(' ');
        _i++;
        continue;
      }
      if (c == r'\') {
        // An escape: a line break or tab is whitespace, anything else keeps
        // the character it stands for.
        final escaped = _at(1);
        out.write('ntr'.contains(escaped) ? ' ' : escaped);
        _i += 2;
        continue;
      }
      if (c == r'$') {
        if (_at(1) == '{') {
          _skipBraces();
          out.write(' ');
          continue;
        }
        if (_isIdentPart(_at(1))) {
          _i++;
          while (!_atEnd && _isIdentPart(src[_i])) {
            _i++;
          }
          out.write(' ');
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
        out.write(c);
        _i++;
        continue;
      }
      out.write(c);
      _i++;
    }
    return out.toString().replaceAll(_space, ' ').trim();
  }

  void _skipBraces() {
    _i += 2; // ${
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
          _i++;
          return;
        }
      }
      if (c == '\n') _line++;
      _i++;
    }
  }
}
