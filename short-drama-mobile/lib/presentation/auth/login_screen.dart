import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/app_export.dart';
import '../../core/hero_config.dart';
import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_service.dart';
import '../../services/hero/cn_auth_service.dart';
import '../../widgets/world_picker.dart';

/// Plain-language auth failure surfaced to the login UI.
class AuthActionException implements Exception {
  AuthActionException(this.message, {this.code});

  final String message;

  /// Optional localization key name for failures whose text is produced
  /// here, away from a BuildContext; the login UI resolves it through
  /// AppLocalizations so the message follows the interface language.
  final String? code;

  @override
  String toString() => message;
}

/// Testability seam for [LoginScreen]: every auth side-effect goes
/// through this interface, so widget tests can inject a fake and never
/// touch Firebase.
abstract class AuthActions {
  Future<void> signInEmail(String email, String password);
  Future<void> registerEmail({
    required String name,
    required String email,
    required String password,
  });
  Future<bool> signInGoogle();
  Future<bool> signInApple();
  Future<bool> signInGuest();
  Future<bool> sendPasswordReset(String email);
}

/// Production [AuthActions] delegating to [AuthService].
///
/// IMPORTANT: this class must stay free of Firebase access at
/// construction time — [AuthService.instance] is only touched inside
/// the methods, so merely building a [LoginScreen] (e.g. in a widget
/// test with default actions never invoked) never initializes Firebase.
class FirebaseAuthActions implements AuthActions {
  const FirebaseAuthActions();

  @override
  Future<void> signInEmail(String email, String password) async {
    // Offline library mode: no server to authenticate against, so any
    // credentials open the bundled catalogue instead of dead-ending on
    // Firebase. Real builds keep the Firebase path below.
    try {
      if (await AuthService.instance.signInOffline(email: email)) return;
    } catch (_) {/* no Firebase in this environment: fall through */}
    try {
      final cred = await AuthService.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (cred == null) {
        throw AuthActionException(
          'Sign-in failed. Please try again.',
          code: 'loginSignInFailedGeneric',
        );
      }
    } on AuthActionException {
      rethrow;
    } catch (e) {
      throw AuthActionException(
        AuthService.instance.getAuthErrorMessage(e),
      );
    }
  }

  @override
  Future<void> registerEmail({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      if (await AuthService.instance.signInOffline(email: email, name: name)) {
        return;
      }
    } catch (_) {/* no Firebase in this environment: fall through */}
    try {
      final cred = await AuthService.instance.signUpWithEmailAndPassword(
        email: email,
        password: password,
        displayName: name,
      );
      if (cred == null) {
        throw AuthActionException(
          'Could not create your account. Please try again.',
          code: 'loginCreateAccountFailed',
        );
      }
    } on AuthActionException {
      rethrow;
    } catch (e) {
      throw AuthActionException(
        AuthService.instance.getAuthErrorMessage(e),
      );
    }
  }

  @override
  Future<bool> signInGoogle() => AuthService.instance.signInWithGoogle();

  @override
  Future<bool> signInApple() => AuthService.instance.signInWithApple();

  @override
  Future<bool> signInGuest() => AuthService.instance.signInAsGuest();

  @override
  Future<bool> sendPasswordReset(String email) =>
      AuthService.instance.sendPasswordResetEmail(email);
}

enum _AuthMode { signIn, register }

/// Login / register gate shown to returning users with no restorable
/// session (see SplashScreen) and after an explicit sign-out.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.actions});

  /// Injectable for tests; defaults to [FirebaseAuthActions].
  final AuthActions? actions;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Lazily resolved so an injected fake is used as-is and the default
  // is only built when the screen is.
  late final AuthActions _actions =
      widget.actions ?? const FirebaseAuthActions();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  _AuthMode _mode = _AuthMode.signIn;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _termsAccepted = false;
  String? _error;

  late final TapGestureRecognizer _termsRecognizer = TapGestureRecognizer()
    ..onTap = () => Navigator.pushNamed(context, '/legal/terms');
  late final TapGestureRecognizer _privacyRecognizer = TapGestureRecognizer()
    ..onTap = () => Navigator.pushNamed(context, '/legal/privacy');

  bool get _isRegister => _mode == _AuthMode.register;

  bool get _registerReady =>
      _termsAccepted &&
      _nameController.text.trim().isNotEmpty &&
      _emailController.text.trim().isNotEmpty &&
      _passwordController.text.isNotEmpty;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  void _switchMode(_AuthMode mode) {
    if (_busy || mode == _mode) return;
    setState(() {
      _mode = mode;
      _error = null;
    });
  }

  void _goHome() {
    if (!mounted) return;
    // Pushed login (e.g. the player's sign-in prompt): pop back to the
    // screen that asked, so its session resumes. The old unconditional
    // pushReplacementNamed stacked a second MainTabs shell over the
    // buried player for the rest of the session. Root login (the splash
    // gate replaced onto it) has nothing to pop to: replace with /home.
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      nav.pushReplacementNamed('/home');
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.error : null,
      ),
    );
  }

  Future<void> _runGuarded(
    Future<void> Function() body, {
    required void Function(Object error) onError,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await body();
    } catch (e) {
      onError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _messageFor(Object e) {
    if (e is AuthActionException) {
      // Failures thrown by the context-free auth actions carry a
      // localization code; resolve it here so the text is localized.
      final l10n = AppLocalizations.of(context);
      if (l10n != null) {
        switch (e.code) {
          case 'loginSignInFailedGeneric':
            return l10n.loginSignInFailedGeneric;
          case 'loginCreateAccountFailed':
            return l10n.loginCreateAccountFailed;
        }
      }
      return e.message;
    }
    return e.toString();
  }

  /// Resolves [AuthService.lastSocialError] for display. Guest sign-in
  /// failures also carry a localization code in
  /// [AuthService.lastSocialErrorCode] (the service has no UI context);
  /// resolve it through AppLocalizations when present, exactly like the
  /// AuthActionException codes in [_messageFor]. The Google/Apple paths
  /// set no code and keep their (English) literal.
  String? _socialErrorText() {
    final code = AuthService.instance.lastSocialErrorCode;
    final l10n = AppLocalizations.of(context);
    if (code != null && l10n != null) {
      switch (code) {
        case 'guestServerUnreachable':
          return l10n.guestServerUnreachable;
        case 'guestSignInFailedRetry':
          return l10n.guestSignInFailedRetry;
        case 'guestSignInFailedConnection':
          return l10n.guestSignInFailedConnection;
      }
    }
    return AuthService.instance.lastSocialError;
  }

  Future<void> _submitEmail() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() =>
          _error = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).loginEnterEmailPassword);
      return;
    }
    await _runGuarded(
      () async {
        if (_isRegister) {
          await _actions.registerEmail(
            name: _nameController.text.trim(),
            email: email,
            password: password,
          );
        } else {
          await _actions.signInEmail(email, password);
        }
        _goHome();
      },
      onError: (e) {
        if (mounted) setState(() => _error = _messageFor(e));
      },
    );
  }

  Future<void> _social(Future<bool> Function() signIn) async {
    await _runGuarded(
      () async {
        final ok = await signIn();
        if (ok) {
          _goHome();
        }
        // ok == false with no exception = cancelled, or the provider is not
        // configured yet: AuthService.lastSocialError says which.
        final why = _socialErrorText();
        if (!ok && why != null && mounted) setState(() => _error = why);
      },
      onError: (e) {
        if (mounted) setState(() => _error = _messageFor(e));
      },
    );
  }

  Future<void> _cnSignIn(CnProvider p) async {
    await _runGuarded(
      () async {
        final r = await CnAuthService.instance.signIn(p);
        if (r.ok) {
          _goHome();
        } else if (mounted) {
          setState(() => _error = r.message);
        }
      },
      onError: (e) {
        if (mounted) setState(() => _error = _messageFor(e));
      },
    );
  }

  /// Official provider marks, bundled with the app (no network fetch).
  /// Sources and usage terms: docs/brand-assets.md.
  static const Map<CnProvider, String> _cnLogos = {
    CnProvider.wechat: 'assets/images/brand/brand_wechat.png',
    CnProvider.qq: 'assets/images/brand/brand_qq.png',
    CnProvider.weibo: 'assets/images/brand/brand_weibo.png',
    CnProvider.douyin: 'assets/images/brand/brand_douyin.png',
  };

  /// Marks that already carry their own brand-coloured tile.
  static const Set<CnProvider> _cnTileFilled = {
    CnProvider.wechat,
    CnProvider.douyin,
  };

  /// Providers that are switched on in the dashboard, in display order.
  List<CnProvider> get _cnProviders =>
      CnProvider.values.where((p) => HeroConfig.loginEnabled(p.name)).toList();

  /// True when at least one social option (Chinese provider, Google, Apple) is
  /// switched on, so the "or" divider only appears when it has something under
  /// it.
  bool get _hasSocialOptions =>
      _cnProviders.isNotEmpty ||
      HeroConfig.loginEnabled('google') ||
      HeroConfig.loginEnabled('apple');

  Widget _cnRow() {
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    const namesZh = {
      CnProvider.wechat: '微信',
      CnProvider.qq: 'QQ',
      CnProvider.weibo: '微博',
      CnProvider.douyin: '抖音',
    };
    const namesEn = {
      CnProvider.wechat: 'WeChat',
      CnProvider.qq: 'QQ',
      CnProvider.weibo: 'Weibo',
      CnProvider.douyin: 'Douyin',
    };
    final items = _cnProviders;
    if (items.isEmpty) return const SizedBox.shrink();
    return Row(
      key: const Key('auth_cn_row'),
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final p in items)
          Opacity(
            opacity:
                CnAuthService.instance.unavailableReason(p) == null ? 1 : 0.55,
            child: InkWell(
              key: Key('auth_${p.name}_button'),
              borderRadius: BorderRadius.circular(16),
              onTap: _busy ? null : () => _cnSignIn(p),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: _cnTileFilled.contains(p)
                        ? null
                        : Border.all(color: const Color(0xFFE3E5E8)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: EdgeInsets.all(_cnTileFilled.contains(p) ? 0 : 5),
                    child: Image.asset(
                      _cnLogos[p]!,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(zh ? namesZh[p]! : namesEn[p]!,
                    style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ),
      ],
    );
  }

  /// "Continue with Google" button built to Google's Sign in with Google
  /// branding guidelines: white surface, #DADCE0 border, 4dp radius, the
  /// full-colour G mark at 18dp and Roboto-medium #3C4043 label.
  Widget _googleButton() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          key: const Key('auth_google_button'),
          borderRadius: BorderRadius.circular(4),
          onTap: _busy ? null : () => _social(_actions.signInGoogle),
          child: Ink(
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFDADCE0)),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Padding(
             padding: const EdgeInsets.symmetric(vertical: 6),
             child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/brand/brand_google_g.png',
                  width: 18,
                  height: 18,
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).continueWithGoogle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF3C4043),
                      letterSpacing: 0.25,
                    ),
                  ),
                ),
              ],
             ),
            ),
          ),
        ),
      ),
    );
  }

  /// "Continue with Apple" button per Apple's Sign in with Apple guidelines:
  /// black surface, white Apple mark, white label.
  Widget _appleButton() {
    return SizedBox(
      height: 48,
      child: Material(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          key: const Key('auth_apple_button'),
          borderRadius: BorderRadius.circular(8),
          onTap: _busy ? null : () => _social(_actions.signInApple),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/images/brand/brand_apple_white.png',
                width: 18,
                height: 18,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).continueWithApple,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _forgotPassword() async {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      _showSnack(l10n.loginForgotEmailFirst, isError: true);
      return;
    }
    await _runGuarded(
      () async {
        final sent = await _actions.sendPasswordReset(email);
        if (sent) {
          _showSnack(l10n.passwordResetEmailSent);
        } else {
          _showSnack(l10n.failedToSendPasswordResetEmail, isError: true);
        }
      },
      onError: (e) => _showSnack(_messageFor(e), isError: true),
    );
  }

  /// "Don't have an account? Create one" is a question and its answer. On a
  /// narrow screen it did not fit one line and broke as "... Create / one";
  /// breaking at the question mark gives two even lines instead.
  String _balanced(String s, bool narrow) {
    if (!narrow) return s;
    final i = s.indexOf('? ');
    return i < 0 ? s : '${s.substring(0, i + 1)}\n${s.substring(i + 2)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    // Small phones (the 320x640 class): the world picker is a preference, not
    // a step in signing in, so on a short screen it moves below the form.
    // Above it, the email/password fields and every provider button sat off
    // the first screen and the screen read as a dead end.
    final compact = MediaQuery.sizeOf(context).height < 720;
    // Short phones (320x568 and 320x640): every gap tightens so the sign-in
    // button, the providers and Continue as Guest come up the screen. Audit 24
    // measured Continue as Guest 79 dp below a 544 dp screen.
    final short = MediaQuery.sizeOf(context).height < 600;
    final gap = short ? 8.0 : (compact ? 10.0 : 16.0);
    return Scaffold(
      backgroundColor: AppTheme.backgroundDark,
      body: SafeArea(
        child: Column(children: [
         Expanded(
          child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: 24, vertical: short ? 4 : (compact ? 8 : 32)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: compact ? 4 : 24),
              Center(
                child: Image.asset(
                  'assets/images/hero_logo.png',
                  width: short ? 48 : (compact ? 56 : 88),
                  height: short ? 48 : (compact ? 56 : 88),
                  fit: BoxFit.contain,
                  // Missing asset (e.g. widget tests) must not break
                  // the screen.
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.play_circle_fill,
                    size: short ? 48 : (compact ? 56 : 88),
                    color: AppTheme.primary,
                  ),
                ),
              ),
              SizedBox(height: compact ? 6 : 16),
              Text(
                'HERO DRAMA',
                textAlign: TextAlign.center,
                style: (compact
                        ? theme.textTheme.titleLarge
                        : theme.textTheme.headlineMedium)
                    ?.copyWith(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              SizedBox(height: compact ? 2 : 8),
              Text(
                _isRegister ? l10n.loginCreateAccount : l10n.loginWelcomeBack,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textSecondary,
                ),
              ),
              SizedBox(height: gap),
              if (!compact) ...[
                const WorldPicker(),
                const SizedBox(height: 20),
              ],
              if (_error != null) ...[
                Container(
                  key: const Key('auth_error_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.error.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.error.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                SizedBox(height: gap),
              ],
              if (HeroConfig.loginEnabled('email')) ...[
                if (_isRegister) ...[
                  TextField(
                    key: const Key('auth_name_field'),
                    controller: _nameController,
                    enabled: !_busy,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: l10n.loginNameLabel,
                      hintText: l10n.loginNameHint,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  SizedBox(height: gap),
                ],
                TextField(
                  key: const Key('auth_email_field'),
                  controller: _emailController,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l10n.email,
                    hintText: 'you@example.com',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                SizedBox(height: gap),
                TextField(
                  key: const Key('auth_password_field'),
                  controller: _passwordController,
                  enabled: !_busy,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (!_busy && (!_isRegister || _registerReady)) {
                      _submitEmail();
                    }
                  },
                  decoration: InputDecoration(
                    labelText: l10n.password,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () => setState(
                        () => _obscurePassword = !_obscurePassword,
                      ),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (!_isRegister)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy ? null : _forgotPassword,
                      child: Text(l10n.forgotPassword),
                    ),
                  ),
                if (_isRegister) ...[
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Checkbox(
                        key: const Key('auth_terms_checkbox'),
                        value: _termsAccepted,
                        onChanged: _busy
                            ? null
                            : (v) =>
                                setState(() => _termsAccepted = v ?? false),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: RichText(
                            text: TextSpan(
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppTheme.textSecondary,
                              ),
                              children: [
                                TextSpan(text: l10n.loginAgreePrefix),
                                TextSpan(
                                  text: l10n.termsOfService,
                                  style: TextStyle(
                                    color: AppTheme.primary,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: _termsRecognizer,
                                ),
                                TextSpan(text: l10n.loginAgreeMiddle),
                                TextSpan(
                                  text: l10n.privacyPolicy,
                                  style: TextStyle(
                                    color: AppTheme.primary,
                                    decoration: TextDecoration.underline,
                                  ),
                                  recognizer: _privacyRecognizer,
                                ),
                                TextSpan(
                                  text: l10n.loginAgreeSuffix,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                SizedBox(height: gap),
                ElevatedButton(
                  key: Key(
                    _isRegister
                        ? 'auth_register_button'
                        : 'auth_sign_in_button',
                  ),
                  onPressed: _busy || (_isRegister && !_registerReady)
                      ? null
                      : _submitEmail,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isRegister ? l10n.register : l10n.signIn),
                ),
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    visualDensity: compact ? VisualDensity.compact : null,
                  ),
                  onPressed: _busy
                      ? null
                      : () => _switchMode(
                            _isRegister ? _AuthMode.signIn : _AuthMode.register,
                          ),
                  child: Text(
                    _balanced(
                      _isRegister ? l10n.loginHaveAccount : l10n.loginNoAccount,
                      MediaQuery.sizeOf(context).width < 360,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              if (_hasSocialOptions) ...[
                SizedBox(height: gap),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        l10n.loginOrDivider,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                SizedBox(height: gap),
                if (_cnProviders.isNotEmpty) _cnRow(),
                if (_cnProviders.isNotEmpty) SizedBox(height: gap),
                if (HeroConfig.loginEnabled('google')) ...[
                  _googleButton(),
                  const SizedBox(height: 12),
                ],
                if (HeroConfig.loginEnabled('apple')) ...[
                  _appleButton(),
                  const SizedBox(height: 12),
                ],
              ],
              SizedBox(height: compact ? 16 : 32),
              // Narrow screens: two legal buttons in a plain Row overflowed
              // (they need ~530px at the default button padding), so they wrap.
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () =>
                        Navigator.pushNamed(context, '/legal/privacy'),
                    child: Text(l10n.privacyPolicy),
                  ),
                  Text(
                    '·',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () =>
                        Navigator.pushNamed(context, '/legal/terms'),
                    child: Text(l10n.termsOfService),
                  ),
                ],
              ),
              if (compact) ...[
                const SizedBox(height: 24),
                const WorldPicker(),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        ),
        if (HeroConfig.loginEnabled('guest')) _guestFooter(l10n, theme),
        ]),
      ),
    );
  }

  /// The guest route is the only way in without an account, so it is pinned
  /// below the scroll view: reachable at every text scale and screen height,
  /// whatever the form above it needs. The note is small print and is held at
  /// 1.2x so the footer cannot grow into the form.
  Widget _guestFooter(AppLocalizations l10n, ThemeData theme) {
    final mq = MediaQuery.of(context);
    return Stack(clipBehavior: Clip.none, children: [
      // A short fade above the footer: a control that scrolls under it reads
      // as "more below", not as a clipped button. The scroll view ends where
      // the footer begins, so the last control always rests fully above it.
      Positioned(
        left: 0,
        right: 0,
        top: -18,
        height: 18,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppTheme.backgroundDark.withValues(alpha: 0),
                  AppTheme.backgroundDark,
                ],
              ),
            ),
          ),
        ),
      ),
      Container(
        color: AppTheme.backgroundDark,
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 8),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            key: const Key('auth_guest_button'),
            onPressed: _busy ? null : () => _social(_actions.signInGuest),
            child: Text(l10n.loginContinueAsGuest, textAlign: TextAlign.center),
          ),
          const SizedBox(height: 6),
          MediaQuery(
            data: mq.copyWith(
                textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
            child: Text(
              l10n.loginGuestNote,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
      ),
    ]);
  }
}
