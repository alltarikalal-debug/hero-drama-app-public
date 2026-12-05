import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:sizer/sizer.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../services/episode_social.dart';
import '../../../../core/zt.dart';

/// The comment sheet: a titled list with a count, an empty line that invites
/// the first comment, and the composer pinned under it.
///
/// It used to be the composer alone, so a viewer with no comments saw a text
/// field and nothing telling them what it was for or that nobody had spoken.
class CommentSheet extends StatefulWidget {
  const CommentSheet({super.key, required this.episodeId});

  final String episodeId;

  @override
  State<CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends State<CommentSheet> {
  final TextEditingController _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final c = await EpisodeSocial.instance.addComment(widget.episodeId, _ctl.text);
    if (c != null && mounted) {
      _ctl.clear();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.55,
          ),
          child: ListenableBuilder(
            listenable: EpisodeSocial.instance,
            builder: (context, _) {
              final comments = EpisodeSocial.instance.commentsOf(widget.episodeId);
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(4.w, 2.h, 4.w, 1.h),
                    child: Row(
                      children: [
                        Text(
                          l10n.feedbackComments,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // The count belongs beside the title: it is the one
                        // thing that tells a viewer the sheet has a state.
                        Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${comments.length}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (comments.isEmpty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(4.w, 2.h, 4.w, 2.h),
                      child: Text(
                        l10n.feedbackNoComments,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 12.sp,
                          height: 1.4,
                        ),
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.fromLTRB(4.w, 0, 4.w, 1.h),
                        itemCount: comments.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                        itemBuilder: (context, i) {
                          final c = comments[i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.person_outline_rounded,
                                    size: 16,
                                    color: Colors.white.withValues(alpha: 0.45)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.text,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5.sp,
                                          height: 1.35,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        DateFormat.jm(ZT.code).format(c.at),
                                        style: TextStyle(
                                          color:
                                              Colors.white.withValues(alpha: 0.40),
                                          fontSize: 10.5.sp,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 2.h),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('comment_field'),
                            controller: _ctl,
                            autofocus: false,
                            maxLength: EpisodeSocial.maxCommentLength,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: l10n.feedbackWriteComment,
                              hintStyle: const TextStyle(color: Colors.white54),
                              counterText: '',
                              filled: true,
                              fillColor: Colors.white12,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide.none),
                            ),
                          ),
                        ),
                        SizedBox(width: 2.w),
                        IconButton(
                          key: const Key('comment_send'),
                          onPressed: _send,
                          icon: const Icon(Icons.send_rounded,
                              color: Color(0xFFFFC247)),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
