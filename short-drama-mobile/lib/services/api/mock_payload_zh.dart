/// Chinese for the bundled payload.
///
/// The app's own copy is translated by the l10n layer: every English key in
/// the ARB files has a Chinese entry. What that layer cannot reach is the
/// catalogue. The trial payload in `assets/mock/*.json` is data, and a screen
/// that renders a title, a tagline, a genre name, a mission or a notification
/// straight out of it shows the language the file was written in - English -
/// inside a Chinese shell.
///
/// So every payload string a viewer reads carries its Chinese variant beside
/// the English one, under the same key with `Zh` appended (`title`/`titleZh`,
/// `body`/`bodyZh`), and this file copies those variants over the English
/// fields at load time when the interface language is Chinese. An English
/// build never enters here: the maps its screens read are the maps the files
/// contain.
///
/// Adding a payload string means adding its `Zh` twin. A string without one
/// keeps its English and `test/mock_payload_zh_test.dart` fails on it, so the
/// English catalogue cannot creep back a field at a time.
library;

/// The interface language whose payload needs the overlay.
const String kZhPayloadLang = 'zh';

/// True when the interface speaks Chinese, so the payload should too.
bool isZhPayloadLang(String lang) => lang == kZhPayloadLang;

/// Lifts every `<key>Zh` string in [node] over its `<key>`, all the way down.
///
/// Recursive on purpose: the payload nests (a series carries its genre, the
/// rewards board carries tasks and missions), and a new nesting level should
/// not need a new call here.
void localizeZhPayload(dynamic node) {
  if (node is Map) {
    // Snapshot the keys and the values: the loop writes into the map it is
    // reading, and Dart forbids that during a live iteration.
    for (final key in node.keys.map((k) => '$k').toList()) {
      final zh = node['${key}Zh'];
      if (zh is String && zh.trim().isNotEmpty) node[key] = zh;
    }
    for (final value in node.values.toList()) {
      localizeZhPayload(value);
    }
  } else if (node is List) {
    for (final value in node.toList()) {
      localizeZhPayload(value);
    }
  }
}

/// Applies the Chinese overlay only when [lang] is Chinese.
///
/// Returns true when it wrote anything, so a caller can assert that the
/// English path did nothing at all.
bool localizePayloadFor(dynamic node, String lang) {
  if (!isZhPayloadLang(lang)) return false;
  localizeZhPayload(node);
  return true;
}
