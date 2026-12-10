
import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../widgets/dialog_body.dart';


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
    this.confirmController,
  });

  /// Called with the entered password (null when not applicable/empty)
  /// once the user has typed DELETE and tapped confirm.
  final Future<void> Function(String? password) onConfirm;
  final bool showPasswordField;
  final bool busy;

  /// Test seam, and only that. `_canConfirm` compares the dialog's own
  /// controller to "DELETE", and a harness mount cannot type into the field in
  /// a way that controller sees: the button stayed disabled, _confirm never
  /// ran, and the busy state and the failure line could not be reached from a
  /// test at all. An unverifiable state looks like a pass, which is worse than
  /// a known defect. Pass a controller with its text already set.
  final TextEditingController? confirmController;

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
  late final TextEditingController _confirmController =
      widget.confirmController ?? TextEditingController();
  final _passwordController = TextEditingController();
  bool _busy = false;
  String? _error;

  bool get _canConfirm =>
      _confirmController.text.trim() == 'DELETE' && !_busy && !widget.busy;

  @override
  void dispose() {
    // Only the controller this dialog made: an injected one belongs to the
    // caller, and disposing it would break the test that passed it in.
    if (widget.confirmController == null) _confirmController.dispose();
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
    // D29/D32/the field-over-Cancel overlap: one bounded height, one
    // scrollable region, a footer that cannot be scrolled away and actions
    // that cannot be reached by the content. The old shape measured its own
    // cap inside AlertDialog's content slot and still overflowed by 132 px at
    // 320x568/200%, because the slot is not the whole dialog. DialogBody takes
    // the height from the screen and makes the scroll the only flexible child,
    // so there is no number left to get wrong.
    return DialogBody(
      icon: const Icon(Icons.warning_amber_rounded, color: Color(0xFFE53935)),
      title: Text(l10n.deleteAccountDialogTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.deleteAccountWarningText),
          const SizedBox(height: 16),
          // The label is a Text above the field, not a Material floating
          // label: Material sizes the label's box without the text scaler, so
          // the label was cut at every scale. A Text above the field scales
          // fully, wraps freely and cannot clip.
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
        ],
      ),
      // D25: the failure says why, and it says it where the user is looking.
      // It was a SnackBar painted behind this dialog, then a line at the end of
      // the scrolling copy where a user who does not scroll never reaches it.
      // In the footer, above the actions and outside the scroll, it cannot be
      // missed and it cannot be scrolled away.
      footer: _error == null
          ? null
          : Text(_error!, style: const TextStyle(color: Color(0xFFE53935))),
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
