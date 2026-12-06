import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';


/// Type-to-confirm delete-account dialog.
///
/// The confirm button stays disabled until the user types `DELETE`.
/// Email/password users also get an optional password field (forwarded to
/// the backend/Firebase re-auth via [onConfirm]).
/// Returns `true` via [onConfirm] invocation — the dialog pops itself after
/// a successful confirm tap; deletion itself is the caller's job.
class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({
    super.key,
    required this.onConfirm,
    this.showPasswordField = false,
    this.busy = false,
  });

  /// Called with the entered password (null when not applicable/empty)
  /// once the user has typed DELETE and tapped confirm.
  final Future<void> Function(String? password) onConfirm;
  final bool showPasswordField;
  final bool busy;

  static Future<void> show(
    BuildContext context, {
    required Future<void> Function(String? password) onConfirm,
    bool showPasswordField = false,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => DeleteAccountDialog(
        onConfirm: onConfirm,
        showPasswordField: showPasswordField,
      ),
    );
  }

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _confirmController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _canConfirm =>
      _confirmController.text.trim() == 'DELETE' && !_busy && !widget.busy;

  @override
  void dispose() {
    _confirmController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (!_canConfirm) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final password =
        _passwordController.text.isEmpty ? null : _passwordController.text;
    final l10n = (AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en')));
    try {
      await widget.onConfirm(password);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      // A destructive action that fails must leave the user able to cancel.
      //
      // _busy true is what disables Cancel, and there was no try/catch and no
      // finally here: one throw from onConfirm left the dialog open, the
      // spinner turning, Cancel's onPressed null and the exception uncaught.
      // The user was trapped in the confirmation with no way out of it and no
      // statement that the delete had failed.
      // The message goes inside the dialog, not into a SnackBar. A SnackBar
      // is painted under the dialog's barrier, so at 320/200 the dialog covers
      // it and the user never sees why the delete failed - the dialog staying
      // open with a live retry was only half the fix.
      if (mounted) setState(() => _error = l10n.deleteAccountFailed);
    } finally {
      // Cleared whatever happened, so Cancel comes back and the confirm button
      // is a retry: the text is still DELETE and _canConfirm only needs the
      // flag. Guarded because a successful confirm has already popped.
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFE53935)),
      title: Text(l10n.deleteAccountDialogTitle),
      // The copy scrolls; the buttons do not.
      //
      // At 320x568 and 200% this dialog's content is taller than the dialog:
      // the warning paragraph alone measures 507 px of ink in a 507 px box, so
      // it ran through the dialog bounds and Cancel and Delete account were
      // painted on top of the text a user is agreeing to. The fields' labels
      // were clipped for the same reason - the column was being squeezed into
      // the dialog's height instead of scrolling inside it.
      //
      // A scroll view inside content, not AlertDialog.scrollable: that also
      // wraps the title and changes the inset at every scale. This leaves the
      // 100% layout exactly as it was (the child lays out at its natural
      // height when it fits) and only gives the content somewhere to go when
      // it does not. The actions stay outside the scroll, so Cancel is
      // reachable without scrolling past the warning.
      content: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.deleteAccountWarningText),
          const SizedBox(height: 16),
          // The label is a Text above the field, not a Material floating
          // label. Material sizes the label's box without the text scaler, so
          // the label was cut at every scale - "Type DELETE" painted 32 px of
          // ink into a 16 px box at 100%, and at 200% it was 96 px into 32.
          // Capping the label's scaling fixed the 200% case and left the 100%
          // one wrong, because the box itself is the problem, not the scale.
          // A Text above the field scales fully, wraps freely and cannot clip.
          Text(l10n.deleteAccountTypeDelete,
              style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 4),
          TextField(
            key: const ValueKey('delete_confirm_field'),
            controller: _confirmController,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          if (widget.showPasswordField) ...[
            const SizedBox(height: 12),
            Text(l10n.deleteAccountPasswordLabel,
                style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('delete_password_field'),
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(color: Color(0xFFE53935)),
            ),
          ],
        ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        ElevatedButton(
          key: const ValueKey('delete_confirm_button'),
          onPressed: _canConfirm ? _confirm : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFE53935),
            foregroundColor: Colors.white,
          ),
          child: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Text(l10n.deleteAccountConfirmButton),
        ),
      ],
    );
  }
}
