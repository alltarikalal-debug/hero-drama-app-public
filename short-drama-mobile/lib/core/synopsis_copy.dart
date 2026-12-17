/// The trial sentence the series page prints itself.
///
/// The page composes the trial line from the episode count the app knows
/// ("Trial set: 3 bundled episodes, plays offline") and prints it in the meta
/// row under the title. The catalogue's synopsis carries its own copy of the
/// same sentence, so the page printed it twice: once as the meta row and again
/// as the first sentence of the description. The meta row is the one the app
/// controls, so the synopsis keeps its own words and loses the duplicate.
///
/// Only a sentence that names the trial set is removed, and only the one that
/// ends in a full stop; a synopsis that mentions the trial in its own words is
/// left alone. Copy that says something else about the trial, such as which
/// source episode was unusable, survives: that sentence does not start with
/// "Trial set:".
String stripTrialSetLine(String synopsis) {
  final without = synopsis.replaceAll(
    RegExp(r'\s*Trial set:\s*[^.]*\.', caseSensitive: false),
    ' ',
  );
  return without
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .replaceAll(RegExp(r'\s+([,.!?;:])'), r'$1')
      .trim();
}
