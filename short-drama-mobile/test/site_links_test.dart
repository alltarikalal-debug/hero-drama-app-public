// One dashboard card, two surfaces.
//
// The website's end card reads GET /site/links; the app's social card reads it
// too now, so a link the owner sets in the dashboard reaches both. The rule this
// file pins is the fallback, which is the part that can quietly break a shipped
// screen: an endpoint that answers null for a network means "nothing set in the
// dashboard", not "stop showing the page the app has always shown", and an
// endpoint that never answers must leave the card exactly as it is today.
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/app_settings/widgets/settings_social_contact_card.dart';
import 'package:drama_now/services/site_links_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The card's brand map, read through the same resolver the card uses.
Map<String, String> links(SiteLinks? remote) {
  final m = SettingsSocialContactCard.linksFor(remote);
  return {
    for (final e in m.entries) e.key.name: e.value,
  };
}

void main() {
  group('the payload', () {
    test('is read field by field', () {
      final l = SiteLinks.fromJson(const {
        'appStore': 'https://apps.apple.com/app/id1',
        'googlePlay': 'https://play.google.com/store/apps/details?id=x',
        'social': {
          'facebook': 'https://www.facebook.com/profile.php?id=1340333599167943',
          'instagram': 'https://instagram.com/heroapp2026',
          'tiktok': null,
          'youtube': null,
          'x': null,
          'telegram': null,
        },
      });
      expect(l.instagram, 'https://instagram.com/heroapp2026');
      expect(l.facebook, contains('1340333599167943'));
      expect(l.tiktok, isNull);
      expect(l.googlePlay, contains('play.google.com'));
      expect(l.appStore, startsWith('https://apps.apple.com'));
    });

    test('turns empty strings and non-https into null', () {
      final l = SiteLinks.fromJson(const {
        'social': {
          'facebook': '   ',
          'instagram': 'javascript:alert(1)',
          'x': 'http://insecure.example',
          'tiktok': 'https://tiktok.com/@hero',
        },
      });
      expect(l.facebook, isNull);
      expect(l.instagram, isNull, reason: 'a javascript: URL never reaches a launcher');
      expect(l.x, isNull, reason: 'http is not what the server sends or the app opens');
      expect(l.tiktok, 'https://tiktok.com/@hero');
    });

    test('survives a payload with no social map at all', () {
      final l = SiteLinks.fromJson(const {'appStore': null, 'googlePlay': null});
      expect(l.instagram, isNull);
      expect(l.facebook, isNull);
    });
  });

  group('the card', () {
    test('keeps the built-in links when the endpoint has not answered', () {
      final l = links(null);
      expect(l['instagram'], HeroConfig.instagramUrl);
      expect(l['facebook'], HeroConfig.facebookUrl);
      // Nothing is invented for the networks the owner has no page on.
      expect(l['x'], isEmpty);
      expect(l['tiktok'], isEmpty);
      expect(l['youtube'], isEmpty);
      expect(l['telegram'], isEmpty);
    });

    test('prefers the dashboard link per network, not per payload', () {
      final l = links(const SiteLinks(instagram: 'https://instagram.com/from-dashboard'));
      expect(l['instagram'], 'https://instagram.com/from-dashboard');
      expect(l['facebook'], HeroConfig.facebookUrl,
          reason: 'a network the dashboard does not carry keeps the built-in page');
    });

    test('shows a network that only the dashboard has', () {
      final l = links(const SiteLinks(tiktok: 'https://tiktok.com/@hero'));
      expect(l['tiktok'], 'https://tiktok.com/@hero');
      expect(l['instagram'], HeroConfig.instagramUrl);
    });

    test('carries all six networks the endpoint knows', () {
      // A card that silently drops two of the six is worse than no setting:
      // the owner would set them and believe they were live.
      final l = links(const SiteLinks(
        instagram: 'https://instagram.com/i',
        facebook: 'https://facebook.com/f',
        x: 'https://x.com/x',
        tiktok: 'https://tiktok.com/@t',
        youtube: 'https://youtube.com/@y',
        telegram: 'https://t.me/tg',
      ));
      expect(l.keys.toSet(), {'instagram', 'facebook', 'x', 'tiktok', 'youtube', 'telegram'});
      expect(l.values.every((v) => v.startsWith('https://')), isTrue);
    });

    test('is unchanged by an endpoint that answers all nulls', () {
      final l = links(const SiteLinks());
      expect(l['instagram'], HeroConfig.instagramUrl);
      expect(l['facebook'], HeroConfig.facebookUrl);
    });
  });

  test('the service forgets its answer on reset, so the fallback is testable', () {
    SiteLinksService.instance.resetForTest();
    expect(SiteLinksService.instance.links, isNull);
  });
}
