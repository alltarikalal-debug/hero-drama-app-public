// The legacy to pack avatar resolver.
//
// One strip, two saved profiles: one written before the pack existed
// (`assets/characters/huoling/avatar.webp`) and one written with it
// (`assets/characters/pack/luna/portrait.webp`). Both are drawn by the real
// account avatar widget, side by side, and both must draw a face.
//
// Before the resolver the first one drew an initials circle: the avatar
// picker's list holds the pack portraits now, so `isBundledAvatar` said no to
// the old path and the widget fell through to the letter. The arena rows had
// the same rule copied into three screens, each composing
// `assets/characters/<id>/avatar.webp` itself, so an old id drew the retired
// cast art next to pack names.
//
// Run the strip alone with:
//   flutter test test/avatar_resolver_test.dart

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/account/account_helpers.dart';
import 'package:drama_now/services/character/avatar_resolver.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:drama_now/services/guest_profile_store.dart';

import 'support/render_fonts.dart';

/// A profile saved before the pack: the old cast id, not a pack id.
const String _legacySaved = 'assets/characters/huoling/avatar.webp';

/// A profile saved with the pack.
const String _packSaved = 'assets/characters/pack/luna/portrait.webp';

const String _blazePortrait = 'assets/characters/pack/blaze/portrait.webp';

UserModel _user(String photo) => UserModel(
      id: 'u1',
      uid: 'uid1',
      photoUrl: photo,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 1),
    );

Widget _cell(String label, String saved, String name, GlobalKey key) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RepaintBoundary(
          key: key,
          child: accountAvatar(
            user: _user(saved),
            displayName: name,
            size: 96,
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: 150,
          child: Text(
            label,
            textAlign: TextAlign.center,
            // Inter, because the harness registers it: an unset family paints
            // one box per glyph and the strip would prove nothing.
            style: const TextStyle(
                color: Color(0xFFD8DEE9), fontSize: 11, fontFamily: 'Inter'),
          ),
        ),
      ],
    );

/// Let the asset images decode, then paint them.
///
/// A pump inside `runAsync` deadlocks this harness: the first version of this
/// file looped 24 times pumping between delays and the test never completed.
/// Real time to decode, then a pump outside it, is what works.
Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)));
  await t.pump();
}

/// Distinct RGB values in a render. A blank circle, or a letter on a flat
/// fill, is a handful; a portrait is thousands. This is what makes "it draws
/// a face" a check instead of a claim about which widget got built.
///
/// Everything happens inside one `runAsync`: decoding a captured image on the
/// test's fake clock is where this harness stalls.
Future<int> _colours(WidgetTester t, GlobalKey key) async {
  late int distinct;
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1);
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = data!.buffer.asUint8List();
    final seen = <int>{};
    for (var i = 0; i + 3 < bytes.length; i += 4) {
      seen.add((bytes[i] << 16) | (bytes[i + 1] << 8) | bytes[i + 2]);
    }
    distinct = seen.length;
    img.dispose();
  });
  return distinct;
}

Future<void> _save(WidgetTester t, GlobalKey key, String path) async {
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory(path.substring(0, path.lastIndexOf('/')))
        .createSync(recursive: true);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
    img.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The view size is left at the harness default on purpose: overriding
  // `t.view.physicalSize` and resetting it in a tear-down hangs this suite in
  // teardown (measured: the body prints to its last line and the test never
  // completes), so the strip is drawn at the default 800x600.
  testWidgets('one strip: a pre-pack profile and a pack profile both draw a face',
      (t) async {
    await loadRenderFonts();
    final legacy = GlobalKey();
    final pack = GlobalKey();
    final strip = GlobalKey();

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF11141A),
          body: Center(
            child: RepaintBoundary(
              key: strip,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _cell('saved before the pack', _legacySaved, 'Huo Ling',
                        legacy),
                    const SizedBox(width: 28),
                    _cell('saved with the pack', _packSaved, 'Luna', pack),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await _settle(t);

    final images = t.widgetList<Image>(find.byType(Image)).toList();
    expect(images.length, 2,
        reason: 'both saved profiles must draw an image, not a letter');
    expect(
      images.map((i) => (i.image as AssetImage).assetName).toList(),
      <String>[_blazePortrait, _packSaved],
      reason: 'the pre-pack path resolves to the pack face of the character '
          'that stands in its place, and the pack path is drawn as saved',
    );
    // The initials circle is the fallback that used to appear for the old path.
    expect(find.text('H'), findsNothing);
    expect(find.text('L'), findsNothing);

    final legacyColours = await _colours(t, legacy);
    final packColours = await _colours(t, pack);
    // Measured on this tree: both sides in the low thousands.
    expect(legacyColours, greaterThan(200),
        reason: 'the pre-pack profile drew $legacyColours distinct colours: '
            'that is a flat circle, not a face');
    expect(packColours, greaterThan(200),
        reason: 'the pack profile drew $packColours distinct colours');

    await _save(t, strip, '/tmp/shots/avatar_strip.png');
  });

  test('bundled cast: old format, new format, and anything without a face', () {
    final cast = (json.decode(
                File('assets/characters/cast.json').readAsStringSync())['cast']
            as List)
        .cast<Map<String, dynamic>>();
    final pubspec = File('pubspec.yaml').readAsStringSync();
    bool bundled(String asset) {
      final dir = asset.substring(0, asset.lastIndexOf('/') + 1);
      return pubspec
          .split('\n')
          .map((l) => l.trim())
          .any((l) => l == '- $asset' || l == '- $dir');
    }

    final oldArt = <String>[];
    final packArt = <String>[];
    final noFace = <String>[];

    for (final entry in cast) {
      final id = entry['id'] as String;
      final saved = 'assets/characters/$id/avatar.webp';
      final drawn = AvatarResolver.resolve(saved);
      if (drawn == null) {
        noFace.add(id);
        continue;
      }
      if (drawn == saved) {
        oldArt.add(id);
      } else {
        packArt.add(id);
      }
      expect(CharacterService.legacyToPack.containsKey(id), isTrue,
          reason: 'cast entry $id has no pack mapping, so it still draws the '
              'retired cast art');
      expect(File(drawn).existsSync(), isTrue,
          reason: 'cast entry $id resolves to $drawn, which is not in the tree');
      expect(bundled(drawn), isTrue,
          reason: 'cast entry $id resolves to $drawn, which pubspec.yaml does '
              'not bundle');
      expect(GuestProfileStore.avatarAssetPaths, contains(drawn),
          reason: 'the avatar picker would reject $drawn, so the profile '
              'surface would fall back to the initials circle');
    }

    for (final c in PackCharacters.all) {
      final drawn = AvatarResolver.resolve(c.portrait);
      if (drawn == null || !File(drawn).existsSync()) {
        noFace.add(c.id);
        continue;
      }
      packArt.add(c.id);
      expect(drawn, c.portrait,
          reason: 'pack entry ${c.id} was re-resolved to something else');
      expect(bundled(c.portrait), isTrue,
          reason: 'pack entry ${c.id} portrait is not bundled');
    }

    // ignore: avoid_print
    print('bundled cast: ${cast.length} entries in the old format '
        '(cast.json), ${PackCharacters.all.length} in the pack; '
        '${packArt.length} draw a pack portrait, ${oldArt.length} still draw '
        'old cast art, ${noFace.length} have no face at all'
        '${noFace.isEmpty ? '' : ': ${noFace.join(', ')}'}');

    expect(noFace, isEmpty,
        reason: 'these entries hit neither path: ${noFace.join(', ')}');
    expect(oldArt, isEmpty,
        reason: 'every old-format entry must resolve to the pack set, still on '
            'old art: ${oldArt.join(', ')}');
    expect(packArt.length, cast.length + PackCharacters.all.length);
  });

  test('the legacy avatar path is composed in one file only', () {
    // `$id/avatar.webp` and `${p.charId}/avatar.webp` are the copies of the
    // rule this test exists to keep out of the screens. The resolver's own
    // composition is the one allowed site; the literal paths in
    // guest_profile_store are a data list, not a composition.
    final composed =
        RegExp(r'\$\{?[A-Za-z_][A-Za-z0-9_.\[\]!()]*\}?/avatar\.webp');
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('avatar_resolver.dart')) continue;
      final lines = f.readAsStringSync().split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (composed.hasMatch(lines[i])) {
          offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: 'these files compose a legacy avatar path instead of calling '
            'AvatarResolver:\n${offenders.join('\n')}');
  });
}
