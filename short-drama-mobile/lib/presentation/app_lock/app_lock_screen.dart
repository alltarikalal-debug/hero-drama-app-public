import 'dart:io';

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../../core/app_navigator.dart';
import '../../services/system/app_lock_service.dart';
import '../../l10n/app_localizations.dart';
import '../../services/auth/auth_service.dart';
import '../../services/haptics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

import 'widgets/pin_dots.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

/// The full-screen lock gate UI (round 5, item 12): biometric unlock
/// when the device offers it, PIN pad always available as the
/// fallback.
///
/// Everything is rendered inline (no dialogs/snackbars): this screen
/// lives ABOVE the app's Navigator in the MaterialApp builder, so
/// routed overlays would appear underneath it and be invisible.
///
/// "Forgot PIN" = sign out + reset the lock (see AppLockService):
/// after re-login the user can set a fresh PIN in Settings.
///
/// Guest guard (R9-F3, third door): a guest's My List / history /
/// progress / coins live on the anonymous account only, and
/// signOutToLogin never re-signs-in anonymously — so for a guest this
/// reset is permanent data loss, not a sign-out. The forgot view
/// therefore warns guests first and offers to link an account inline
/// (Google / Apple via AuthService, the same entry points the sign-in
/// sheets use — routed sheets would render under this gate and be
/// invisible). A successful link relinks the guest's data onto the
/// real account and has already authenticated the user, so the lock
/// is then reset and the gate opens without signing anyone out.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  String _pin = '';
  String? _error;
  String? _linkError;
  bool _biometricAvailable = false;
  bool _confirmingForgot = false;
  bool _busy = false;

  /// True when the session behind the lock is a guest (anonymous)
  /// account — the forgot-PIN reset then needs the guest guard.
  bool get _isGuest => AuthService.instance.isAnonymous;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      final available = await _localAuth.getAvailableBiometrics();
      if (mounted) {
        setState(() => _biometricAvailable =
            supported && canCheck && available.isNotEmpty);
      }
    } catch (_) {
      // No biometrics → PIN pad only.
    }
  }

  Future<void> _tryBiometric() async {
    if (_busy) return;
    _busy = true;
    try {
      final ok = await _localAuth.authenticate(
        localizedReason: 'Unlock HERO DRAMA',
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
        ),
      );
      if (ok) {
        HapticsService.instance.success();
        AppLockService.instance.unlock();
        return;
      }
    } catch (_) {
      // Fall through to the PIN pad.
    } finally {
      _busy = false;
    }
  }

  void _onDigit(String digit) {
    if (_pin.length >= 6 || _busy) return;
    HapticsService.instance.selection();
    setState(() {
      _pin += digit;
      _error = null;
    });
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _onConfirm() async {
    if (_pin.length < 4 || _busy) return;
    _busy = true;
    final ok = await AppLockService.instance.verifyPin(_pin);
    _busy = false;
    if (!mounted) return;
    if (ok) {
      HapticsService.instance.success();
      AppLockService.instance.unlock();
    } else {
      HapticsService.instance.heavy();
      setState(() {
        _pin = '';
        _error = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).appLockIncorrectPin;
      });
    }
  }

  Future<void> _onForgotConfirmed() async {
    if (_busy) return;
    _busy = true;
    // Reset first (wipes PIN + setting + drops the gate), then sign
    // out and route to /login.
    await AppLockService.instance.resetLock();
    try {
      await AuthService.instance.signOutToLogin();
    } catch (_) {}
    _busy = false;
    appNavigatorKey.currentState
        ?.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  /// Guest link path (see the class doc): provider sign-in relinks the
  /// guest account's data onto the real account. On success the user
  /// is authenticated and their library is safe, so the forgotten PIN
  /// can be reset and the gate opened in place. On failure nothing is
  /// reset and nothing is signed out — the warning stays on screen.
  Future<void> _linkGuest(Future<bool> Function() signIn) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _linkError = null;
    });
    try {
      final ok = await signIn();
      if (!mounted) return;
      if (ok) {
        HapticsService.instance.success();
        await AppLockService.instance.resetLock();
        return;
      }
      setState(() => _linkError = 'Sign-in was cancelled or failed');
    } catch (e) {
      if (mounted) {
        setState(() =>
            _linkError = AuthService.instance.getAuthErrorMessage(e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _cw(const Color(0xFF0B0B10), AppTheme.backgroundDarkBlue),
      child: SafeArea(
        child: _confirmingForgot ? _forgotView() : _pinView(),
      ),
    );
  }

  // Always-visible thumb: when the group is taller than the screen (large text
  // on a short phone) it shows there is more below; when it fits, no thumb.
  final ScrollController _scroll = ScrollController();

  Widget _pinView() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    // One centred group: icon, title, dots, keypad and the two text buttons.
    // With a 2:1 spacer split the icon sat low with half the screen empty above
    // it on a tablet and "Forgot PIN?" hung off the bottom edge; equal spacers
    // put the whole group in the middle of whatever height there is.
    return LayoutBuilder(builder: (context, box) {
      final k = lockScale(box.maxWidth, box.maxHeight);
      // Centred when the group fits, scrollable when it does not (large text
      // on a short screen), so nothing is ever clipped or overflowing.
      return Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
        controller: _scroll,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(child: _pinGroup(l10n, k)),
        ),
      ));
    });
  }

  Widget _pinGroup(AppLocalizations l10n, double k) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_rounded, color: Colors.white, size: 44 * k),
        SizedBox(height: 14 * k),
        Text(
          l10n.appLockLockedTitle,
          textAlign: TextAlign.center,
          style: TextStyle(
              color: Colors.white, fontSize: 17 * k, fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 6 * k),
        Text(
          l10n.appLockEnterPin,
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white54, fontSize: 13 * k),
        ),
        SizedBox(height: 22 * k),
        // PIN dots (buffer length only — never the digits). One dot per digit
        // entered: the gate accepts 4 to 6, so six fixed dots showed a finished
        // 4-digit PIN as two short. Four faint slots mark the field before the
        // first key press and give way to the entry as soon as a digit lands.
        PinDots(
          count: _pin.length,
          minSlots: 4,
          optionalSlots: 2,
          dotSize: 13 * k,
          spacing: 5 * k,
          emptyColor: Colors.white.withValues(alpha: 0.22),
        ),
        SizedBox(
          height: 20 * k,
          child: _error == null
              ? null
              : Text(_error!,
                  style: TextStyle(
                      color: const Color(0xFFFF6B81), fontSize: 12.5 * k)),
        ),
        _pad(k),
        SizedBox(height: 8 * k),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_biometricAvailable)
              TextButton.icon(
                onPressed: _tryBiometric,
                icon: Icon(Icons.fingerprint_rounded,
                    color: Colors.white70, size: 20 * k),
                label: Text(l10n.appLockUseBiometrics,
                    style: TextStyle(color: Colors.white70, fontSize: 14 * k)),
              ),
            TextButton(
              onPressed: () => setState(() => _confirmingForgot = true),
              child: Text(l10n.appLockForgotPin,
                  style: TextStyle(color: Colors.white54, fontSize: 14 * k)),
            ),
          ],
        ),
        // One spacer above the group and one below it. The spacer that used to
        // sit between the dots and the keypad is what kept the pad and these
        // buttons out of the group: equal flex moved the top block up and left
        // the keypad pinned at the bottom.
      ],
    );
  }

  Widget _pad(double k) {
    // Row height follows the text scale as well as k: a digit at large text
    // fills a fixed 62 dp row and nearly touches the next one, which is a
    // mis-tap waiting to happen. 1.2 is the line height, 24 dp the padding.
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final keyH = (62 * k) > (24 * k * textScale * 1.2 + 24)
        ? 62 * k
        : 24 * k * textScale * 1.2 + 24;
    Widget key(String label, VoidCallback? onTap,
        {Widget? child, Color? color}) {
      return SizedBox(
        width: 76 * k,
        height: keyH,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            shape: const CircleBorder(),
            foregroundColor: color ?? Colors.white,
          ),
          child: child ??
              Text(label,
                  style: TextStyle(
                      fontSize: 24 * k, fontWeight: FontWeight.w500)),
        ),
      );
    }

    return Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final d in row) key(d, () => _onDigit(d)),
            ],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            key('', _pin.isEmpty ? null : _onBackspace,
                child: Icon(Icons.backspace_outlined,
                    color: Colors.white, size: 22 * k)),
            key('0', () => _onDigit('0')),
            key('', _pin.length >= 4 ? _onConfirm : null,
                child: Icon(Icons.check_rounded,
                    color: _pin.length >= 4
                        ? const Color(0xFF4ADE80)
                        : Colors.white24,
                    size: 26 * k)),
          ],
        ),
      ],
    );
  }

  Widget _forgotView() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final guest = _isGuest;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.lock_reset_rounded, color: Colors.white, size: 44),
          const SizedBox(height: 16),
          Text(
            l10n.appLockResetTitle,
            style: const TextStyle(
                color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            guest
                ? 'You are browsing as a guest. Your My List, watch '
                    'history, progress and coins are stored on this guest '
                    'account only — if you sign out now they are lost for '
                    'good, because a guest account cannot be signed back '
                    'into.\n\nLink an account first to keep everything.'
                : l10n.appLockResetBody,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 13, height: 1.5),
          ),
          if (_linkError != null) ...[
            const SizedBox(height: 12),
            Text(_linkError!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Color(0xFFFF6B81), fontSize: 12.5)),
          ],
          const SizedBox(height: 28),
          if (guest) ...[
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _linkGuest(AuthService.instance.signInWithGoogle),
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24)),
              ),
              child: const Text('Link an account with Google'),
            ),
            if (Platform.isIOS || Platform.isMacOS) ...[
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _linkGuest(AuthService.instance.signInWithApple),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24)),
                ),
                child: const Text('Link an account with Apple'),
              ),
            ],
            const SizedBox(height: 10),
          ],
          FilledButton(
            onPressed: _busy ? null : _onForgotConfirmed,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE53935),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24)),
            ),
            child: Text(guest ? 'Sign out & reset lock anyway' : l10n.appLockSignOutReset),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => setState(() => _confirmingForgot = false),
            child: Text(l10n.cancel,
                style: const TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    );
  }
}

/// How much the PIN group is scaled up: 1.0 on a phone, growing with the space
/// the screen gives it, never past 1.8.
///
/// Basis: the layout constraints this screen is actually given (dp, not .w/.h/
/// .sp), so it does not depend on the Sizer basis or on any cap on it. The
/// group is designed for a 640 dp tall, 380 dp wide area; k is the smaller of
/// the height and width ratios, clamped to 1.0..1.8. At 320x544 both ratios are
/// under 1, so k = 1.0 and the phone frame is unchanged.
double lockScale(double width, double height) {
  final byHeight = height / 640;
  final byWidth = width / 380;
  final k = byHeight < byWidth ? byHeight : byWidth;
  return k.clamp(1.0, 1.8);
}
