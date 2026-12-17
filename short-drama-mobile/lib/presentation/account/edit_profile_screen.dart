import 'package:flutter/material.dart';
import '../character/widgets/character_peek.dart';

import '../../models/user/user_model.dart';
import '../../services/account_service.dart';
import '../../widgets/top_toast.dart';
import '../../l10n/app_localizations.dart';

import 'account_helpers.dart';
import '../../widgets/app_bar_title.dart';

/// Edit profile: display name + bundled avatar picker.
/// Persists through [AccountServiceBase.updateProfile] (PATCH /auth/me).
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.user,
    this.service,
    this.provider,
  });

  final UserModel user;

  /// Injectable seam for tests; defaults to the real [AccountService].
  final AccountServiceBase? service;

  /// Provider label override (tests / callers that already resolved it).
  final String? provider;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _nameController;
  late String? _selectedAvatar;
  bool _saving = false;

  AccountServiceBase get _service => widget.service ?? AccountService.instance;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.user.displayName ?? '');
    _selectedAvatar =
        isBundledAvatar(widget.user.photoUrl) ? widget.user.photoUrl : null;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty || name.length > 60) {
      showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).editProfileNameLengthError);
      return;
    }
    setState(() => _saving = true);
    try {
      final updated = await _service.updateProfile(
        name: name,
        image: _selectedAvatar,
      );
      if (!mounted) return;
      showAppToastSuccess(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).editProfileSaved);
      Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) showAppToastError(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).editProfileSaveError(e.toString()));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final provider = widget.provider ?? providerLabel(user, l10n);
    return Scaffold(
      appBar: AppBar(
        // A two-line title needs a taller bar, or the second line hangs above
        // the toolbar and paints off the top of the screen (measured at 320 and
        // 200%: title y -4.0..60.0 before this).
        // 88 held the clamped 1.34x title; at the real scale the bar has to
        // grow with the text, so it comes from the shared helper now.
        toolbarHeight: appBarTitleHeight(context),
        leading: const SmartBackButton(),
        // The screen's name wraps rather than ellipsising at large text: it
        // names the screen, and "Edit profile" was cut at 320 and 200%.
        title: appBarTitle(context, Text(l10n.profileEditProfile,
            maxLines: MediaQuery.textScalerOf(context).scale(1.0) > 1.5 ? 2 : 1)),
        // Save from the bar as well as from the end of the form. The name field
        // is the first thing on the screen and the save button is the last, so
        // without this a viewer who edits the name has to scroll past the
        // avatar grid and the account rows to commit it.
        actions: [
          TextButton(
            key: const ValueKey('edit_save_action'),
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.save),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: accountAvatar(
              user: user.copyWith(photoUrl: _selectedAvatar ?? user.photoUrl),
              displayName: _nameController.text.isNotEmpty
                  ? _nameController.text
                  : (user.displayName ?? l10n.profileGuest),
              size: 88,
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            key: const ValueKey('edit_name_field'),
            controller: _nameController,
            maxLength: 60,
            decoration: InputDecoration(
              labelText: l10n.editProfileDisplayName,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 8),
          Text(l10n.editProfileChooseAvatar,
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: kAvatarAssets.length,
            itemBuilder: (context, i) {
              final path = kAvatarAssets[i];
              final selected = _selectedAvatar == path;
              return GestureDetector(
                key: ValueKey('avatar_option_$i'),
                onTap: () => setState(() => _selectedAvatar = path),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected
                          ? Theme.of(context).colorScheme.primary
                          : Colors.transparent,
                      width: 3,
                    ),
                  ),
                  child: ClipOval(child: Image.asset(path, fit: BoxFit.cover)),
                ),
              );
            },
          ),
          const SizedBox(height: 24),
          ListTile(
            leading: const Icon(Icons.email_outlined),
            title: Text(l10n.email),
            subtitle: Text(user.email ?? l10n.profileGuestAccount),
          ),
          ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: Text(l10n.editProfileSignInProvider),
            subtitle: Text(provider),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            key: const ValueKey('edit_save_button'),
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.save),
          ),
        ],
      ),
    );
  }
}
