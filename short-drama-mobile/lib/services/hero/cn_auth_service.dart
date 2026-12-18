import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/hero_config.dart';
import '../api/api_client.dart';
import '../auth/auth_service.dart';
import '../firebase/remote_config_service.dart';

enum CnProvider { wechat, qq, weibo, douyin }

class CnAuthResult {
  const CnAuthResult.ok() : ok = true, message = null;
  const CnAuthResult.fail(this.message) : ok = false;
  final bool ok;
  final String? message;
}

/// Chinese-platform sign-in. No fake success: with no app id configured
/// (dashboard: Hero settings > Login) or no server connected, the result says
/// exactly what is missing.
///
/// Flow once keys exist: open the provider's authorize page in the browser with
/// redirect_uri = {API}/api/v1/auth/oauth/{provider}/callback. The server
/// exchanges the code (it holds the app secret), then redirects to
/// com.shortdrama.watch://login-callback?provider=..&ticket=... which this
/// service catches and swaps for tokens via POST /auth/oauth/exchange.
class CnAuthService {
  CnAuthService._();
  static final CnAuthService instance = CnAuthService._();

  static String slug(CnProvider p) => p.name;

  static String label(CnProvider p) => switch (p) {
        CnProvider.wechat => '微信 WeChat',
        CnProvider.qq => 'QQ',
        CnProvider.weibo => '微博 Weibo',
        CnProvider.douyin => '抖音 Douyin',
      };

  /// Why [p] cannot sign in right now, or null when it can be attempted.
  String? unavailableReason(CnProvider p) {
    final name = label(p);
    if (!HeroConfig.loginEnabled(slug(p))) return '$name sign-in is turned off.';
    if (HeroConfig.loginKey(slug(p)).isEmpty) {
      return '$name sign-in is not set up yet: the app id has not been added in the dashboard.';
    }
    if (RemoteConfigService.instance.isMockMode) {
      return '$name sign-in needs the server, which is not connected yet.';
    }
    return null;
  }

  String authorizeUrl(CnProvider p, String redirect, String state) {
    final id = Uri.encodeComponent(HeroConfig.loginKey(slug(p)));
    final r = Uri.encodeComponent(redirect);
    final st = Uri.encodeComponent(state);
    return switch (p) {
      CnProvider.wechat =>
        'https://open.weixin.qq.com/connect/qrconnect?appid=$id&redirect_uri=$r&response_type=code&scope=snsapi_login&state=$st#wechat_redirect',
      CnProvider.qq =>
        'https://graph.qq.com/oauth2.0/authorize?response_type=code&client_id=$id&redirect_uri=$r&state=$st',
      CnProvider.weibo =>
        'https://api.weibo.com/oauth2/authorize?client_id=$id&redirect_uri=$r&response_type=code&state=$st',
      CnProvider.douyin =>
        'https://open.douyin.com/platform/oauth/connect/?client_key=$id&response_type=code&scope=user_info&redirect_uri=$r&state=$st',
    };
  }

  Future<CnAuthResult> signIn(CnProvider p) async {
    final why = unavailableReason(p);
    if (why != null) return CnAuthResult.fail(why);
    try {
      final base = RemoteConfigService.instance.apiBaseUrl.replaceAll(RegExp(r'/\$'), '');
      final state = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
      final redirect = '$base/api/v1/auth/oauth/${slug(p)}/callback';
      final links = AppLinks();
      final got = Completer<Uri>();
      final sub = links.uriLinkStream.listen((u) {
        if (u.scheme == 'com.shortdrama.watch' && u.host == 'login-callback' && u.queryParameters['provider'] == slug(p) && !got.isCompleted) {
          got.complete(u);
        }
      });
      final ok = await launchUrl(Uri.parse(authorizeUrl(p, redirect, state)), mode: LaunchMode.externalApplication);
      if (!ok) {
        await sub.cancel();
        return const CnAuthResult.fail('Could not open the sign-in page.');
      }
      final uri = await got.future.timeout(const Duration(minutes: 5));
      await sub.cancel();
      final ticket = uri.queryParameters['ticket'];
      if (uri.queryParameters['error'] == 'not_configured') {
        return CnAuthResult.fail('${label(p)} sign-in is not set up on the server yet.');
      }
      if (ticket == null || ticket.isEmpty) {
        return CnAuthResult.fail('${label(p)} sign-in was cancelled or refused.');
      }
      final data = await ApiClient.instance.postUnauthenticated('/auth/oauth/exchange', data: {'provider': slug(p), 'ticket': ticket});
      await AuthService.instance.completeOAuthSession(data);
      return const CnAuthResult.ok();
    } on TimeoutException {
      return CnAuthResult.fail('${label(p)} sign-in timed out. Try again.');
    } catch (e) {
      return CnAuthResult.fail('${label(p)} sign-in failed. Try again later.');
    }
  }
}
