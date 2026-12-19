import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/api/api_client.dart';

/// Star rating + comments for a series. Talks to:
///   POST /series/:id/rate, GET /series/:id/my-rating,
///   GET/POST /series/:id/comments, DELETE /comments/:id
class SeriesFeedback extends StatefulWidget {
  const SeriesFeedback(
      {super.key, required this.seriesId, required this.textColor});

  final String seriesId;
  final Color textColor;

  @override
  State<SeriesFeedback> createState() => _SeriesFeedbackState();
}

class _SeriesFeedbackState extends State<SeriesFeedback> {
  int _myRating = 0;
  double? _avg;
  int _count = 0;
  bool _busy = false;

  ApiClient get _api => ApiClient.instance;

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  Future<void> _loadMine() async {
    try {
      final d = await _api.get('/series/${widget.seriesId}/my-rating');
      if (!mounted) return;
      setState(() => _myRating = (d['myRating'] as num?)?.toInt() ?? 0);
    } catch (_) {}
  }

  Future<void> _rate(int stars) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _myRating = stars;
    });
    try {
      final d = await _api
          .post('/series/${widget.seriesId}/rate', data: {'stars': stars});
      if (!mounted) return;
      setState(() {
        _avg = (d['ratingAvg'] as num?)?.toDouble();
        _count = (d['ratingCount'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackRatingSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openComments() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _CommentsSheet(seriesId: widget.seriesId),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.textColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _avg == null
              ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackRateThisSeries
              : (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackRatingSummary(_avg!.toStringAsFixed(1), _count),
          style: TextStyle(color: c, fontWeight: FontWeight.w500, fontSize: 15),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              GestureDetector(
                onTap: () => _rate(i),
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    i <= _myRating
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: AppTheme.brassOn(context),
                    size: 26,
                  ),
                ),
              ),
            const Spacer(),
            // Free-text comments are hidden: the app has no user-generated content (store policy).
            if (kSeriesCommentsEnabled)
              TextButton.icon(
                onPressed: _openComments,
                icon:
                    Icon(Icons.chat_bubble_outline_rounded, color: c, size: 18),
                label: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackComments, style: TextStyle(color: c)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Comments are hidden (not deleted). Turning this on requires report/block moderation first.
const bool kSeriesCommentsEnabled = false;

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.seriesId});

  final String seriesId;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;

  ApiClient get _api => ApiClient.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await _api.get('/series/${widget.seriesId}/comments');
      final raw = (d['items'] as List?) ?? const [];
      if (!mounted) return;
      setState(() {
        _items = [
          for (final e in raw)
            if (e is Map) Map<String, dynamic>.from(e),
        ];
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackCommentsLoadFailed;
      });
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _api
          .post('/series/${widget.seriesId}/comments', data: {'body': text});
      _controller.clear();
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackCommentPostFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(String id) async {
    try {
      await _api.delete('/comments/$id');
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.65,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackComments,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const Divider(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text(_error!))
                      : _items.isEmpty
                          ? Center(child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackNoComments))
                          : ListView.builder(
                              itemCount: _items.length,
                              itemBuilder: (_, i) {
                                final it = _items[i];
                                final mine = it['mine'] == true;
                                return ListTile(
                                  title: Text(
                                      (it['userName'] as String?) ??
                                          (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackViewer),
                                  subtitle: Text((it['body'] as String?) ?? ''),
                                  trailing: mine
                                      ? IconButton(
                                          icon: const Icon(
                                              Icons.delete_outline_rounded),
                                          onPressed: () =>
                                              _delete(it['id'] as String),
                                        )
                                      : null,
                                );
                              },
                            ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      maxLength: 500,
                      decoration: InputDecoration(
                        hintText: (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).feedbackWriteComment,
                        counterText: '',
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
