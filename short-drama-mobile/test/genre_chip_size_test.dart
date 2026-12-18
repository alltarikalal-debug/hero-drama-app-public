import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/presentation/drama/widgets/genre_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

// The pills the visual lane measured on a 412-wide handset, where "Revenge"
// spanned y16 to y54 - 38dp tall, under the 48dp touch target.
const _genres = [
  GenreModel(id: 'g1', slug: 'romance', name: 'Romance', colorHex: '#E63A6E'),
  GenreModel(id: 'g2', slug: 'revenge', name: 'Revenge', colorHex: '#7C4DFF'),
  GenreModel(id: 'g3', slug: 'ceo', name: 'CEO', colorHex: '#2196F3'),
];

Widget _app(Widget child, {double textScale = 1.0}) => Sizer(
      builder: (_, __, ___) => MaterialApp(
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: Scaffold(body: child),
        ),
      ),
    );

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(412, 915);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

/// The pill as it was before the fix: same Container, same padding, no height
/// floor. Kept as the control - if this ever measures 48dp or more, the test
/// below has stopped proving anything, because the old layout would pass too.
class _OldPill extends StatelessWidget {
  const _OldPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.2.h),
      decoration: BoxDecoration(
        color: Colors.blue,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontSize: 10.sp,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

void main() {
  testWidgets('every genre pill clears the 48dp touch target at 412 wide',
      (t) async {
    _phone(t);
    await t.pumpWidget(_app(GenreGrid(genres: _genres, onSelected: (_) {})));
    await t.pumpAndSettle();

    final chips = find.byType(GenreChip);
    expect(chips, findsNWidgets(_genres.length));
    for (var i = 0; i < _genres.length; i++) {
      final size = t.getSize(chips.at(i));
      expect(size.height, greaterThanOrEqualTo(48),
          reason: '${_genres[i].label(false)} pill measures ${size.height}dp tall');
    }

    // The floor is on height only. A pill that expanded horizontally would take
    // the whole run of the Wrap and push its neighbours onto their own lines.
    final tops = {
      for (var i = 0; i < _genres.length; i++)
        t.getTopLeft(chips.at(i)).dy.round()
    };
    expect(tops.length, 1,
        reason: 'the pills are still hugging their labels, so all three sit on '
            'one run; separate runs mean a pill expanded to the run width');
    for (var i = 0; i < _genres.length; i++) {
      expect(t.getSize(chips.at(i)).width, lessThan(200),
          reason: '${_genres[i].name} pill expanded horizontally');
    }
  });

  testWidgets('control: the pre-fix pill was under the minimum', (t) async {
    _phone(t);
    await t.pumpWidget(_app(const Center(child: _OldPill(label: 'Revenge'))));
    await t.pumpAndSettle();

    final old = t.getSize(find.byType(_OldPill));
    expect(old.height, lessThan(48),
        reason: 'the control is only useful while the old layout fails the '
            '48dp floor; it measured ${old.height}dp');
  });

  testWidgets('the whole pill is tappable, not just the label', (t) async {
    _phone(t);
    final tapped = <String>[];
    await t.pumpWidget(_app(GenreGrid(
        genres: [_genres[1]], onSelected: (g) => tapped.add(g.id))));
    await t.pumpAndSettle();

    final pill = t.getRect(find.byType(GenreChip));
    expect(pill.height, greaterThanOrEqualTo(48));
    // 2dp inside the top edge: outside the label, inside the target.
    await t.tapAt(Offset(pill.center.dx, pill.top + 2));
    expect(tapped, ['g2']);
  });

  testWidgets('a larger system text scale grows the pill instead of clipping',
      (t) async {
    _phone(t);
    await t.pumpWidget(
        _app(GenreGrid(genres: _genres, onSelected: (_) {}), textScale: 2.0));
    await t.pumpAndSettle();

    expect(t.takeException(), isNull);
    for (var i = 0; i < _genres.length; i++) {
      final size = t.getSize(find.byType(GenreChip).at(i));
      expect(size.height, greaterThanOrEqualTo(48),
          reason: '${_genres[i].name} pill clips at text scale 2.0 '
              '(${size.height}dp)');
      // The label the app shows, not the catalogue's raw name. A layout guard
      // that reads the raw name fails the moment a display name changes on
      // purpose, and then the failure is in the test rather than the screen.
      expect(find.text(_genres[i].label(false)), findsOneWidget);
    }
  });
}
