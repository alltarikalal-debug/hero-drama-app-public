import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/user/user_model.dart';
import '../../services/character/avatar_resolver.dart';
import '../../services/guest_profile_store.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

/// The bundled avatars offered in the avatar picker, from the set that is
/// drawing the companions right now.
List<String> get kAvatarAssets => GuestProfileStore.avatarAssetPaths;

/// True when [path] is one of the bundled companion avatars, after the legacy
/// to pack resolution: a profile saved before the pack stored
/// `assets/characters/huoling/avatar.webp`, which is not in the picker's list
/// any more, so without the resolver that viewer saw an initials circle.
bool isBundledAvatar(String? path) {
  final resolved = AvatarResolver.resolve(path);
  return resolved != null && GuestProfileStore.avatarAssetPaths.contains(resolved);
}

/// Sign-in provider label for the profile badge chip.
///
/// The chip sits under a name and an account line that are already localised,
/// so its own two words come from the same bundle: 游客 and 邮箱 under zh.
/// Google and Apple stay as they are in every language, because they are brand
/// names and a viewer would not recognise a translated one.
///
/// Firebase access is guarded so widget tests (no Firebase init) fall back
/// to the [UserModel] alone.
String providerLabel(UserModel? user, AppLocalizations l10n) {
  if (user == null || user.isAnonymous) return l10n.profileGuest;
  try {
    final fbUser = FirebaseAuth.instance.currentUser;
    if (fbUser != null) {
      final ids = fbUser.providerData.map((p) => p.providerId).toList();
      if (ids.contains('google.com')) return 'Google';
      if (ids.contains('apple.com')) return 'Apple';
      if (ids.contains('password')) return l10n.email;
    }
  } catch (_) {
    // Firebase not initialised (tests) — fall through to the heuristic.
  }
  return user.email != null && user.email!.isNotEmpty
      ? l10n.email
      : l10n.profileGuest;
}

/// Avatar widget: bundled asset → [Image.asset]; http(s) photo → network;
/// otherwise an initials circle derived from name/email.
Widget accountAvatar({
  required UserModel? user,
  required String displayName,
  double size = 60,
}) {
  final photo = AvatarResolver.resolve(user?.photoUrl);
  Widget inner;
  if (isBundledAvatar(photo)) {
    inner = Image.asset(photo!, fit: BoxFit.cover);
  } else if (photo != null &&
      photo.isNotEmpty &&
      (photo.startsWith('http://') || photo.startsWith('https://'))) {
    inner = Image.network(
      photo,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _initials(displayName),
    );
  } else {
    inner = _initials(displayName);
  }
  return Container(
    width: size,
    height: size,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: WorldTheme.accent == null
          ? const Color(0x332196F3)
          : AppTheme.accentBlue.withValues(alpha: 0.2),
    ),
    child: inner,
  );
}

Widget _initials(String displayName) {
  final letter =
      displayName.trim().isNotEmpty ? displayName.trim()[0].toUpperCase() : 'G';
  return Center(
    child: Text(
      letter,
      style: TextStyle(
        color: WorldTheme.accent ?? const Color(0xFF2196F3),
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// Opens the in-app Legal page when the `/legal` route is registered;
/// callers should fall back to their existing legal handling on failure.
bool tryPushLegal(BuildContext context) {
  try {
    Navigator.of(context).pushNamed('/legal');
    return true;
  } catch (_) {
    return false;
  }
}
