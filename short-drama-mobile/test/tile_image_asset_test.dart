import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/widgets/tile_image.dart';

void main() {
  testWidgets('asset: covers load from the bundle, not the network loader', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: SizedBox(width: 100, height: 130, child: TileImage(imageUrl: 'asset:assets/posters/p0001.jpg'))));
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });
  testWidgets('https covers still use the network loader', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: SizedBox(width: 100, height: 130, child: TileImage(imageUrl: 'https://example.invalid/a.jpg'))));
    expect(find.byType(CachedNetworkImage), findsOneWidget);
  });
}
