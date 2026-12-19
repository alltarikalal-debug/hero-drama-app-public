import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// QA ONLY (`QA_START_ROUTE=/qa-posters`, never a shipping route): loads a
/// spread of the catalogue's real remote poster URLs from the device, records
/// the HTTP outcome of each, and renders it next to the image widget so the
/// emulator shows both the network result and what the user would actually
/// see (poster, spinner or broken box).
///
/// Every result is also written to logcat as
/// `QA_POSTER <state> <code> <ms> <bytes> <host> <url>` so the run can be
/// counted without reading pixels.
class QaPosters extends StatefulWidget {
  const QaPosters({super.key});

  @override
  State<QaPosters> createState() => _QaPostersState();
}

class _QaPostersState extends State<QaPosters> {
  List<Map<String, dynamic>> _items = const [];
  final Map<String, _Probe> _probe = {};
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw = await rootBundle.loadString('assets/mock/qa_posters.json');
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    setState(() => _items = list);
    for (final it in list) {
      final url = it['url'] as String;
      final p = await _fetch(url);
      if (!mounted) return;
      setState(() => _probe[url] = p);
    }
    final counts = <String, int>{};
    for (final p in _probe.values) {
      counts[p.state] = (counts[p.state] ?? 0) + 1;
    }
    debugPrint('QA_POSTER_SUMMARY ${jsonEncode(counts)} of ${_items.length}');
    if (mounted) setState(() => _done = true);
  }

  Future<_Probe> _fetch(String url) async {
    final sw = Stopwatch()..start();
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12)
      ..userAgent = 'Mozilla/5.0 (Linux; Android 11) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/120 Mobile Safari/537.36';
    try {
      final req = await client.getUrl(Uri.parse(url));
      final res = await req.close().timeout(const Duration(seconds: 15));
      var bytes = 0;
      await for (final chunk in res.timeout(const Duration(seconds: 15))) {
        bytes += chunk.length;
        if (bytes > 400000) break;
      }
      client.close(force: true);
      final ct = res.headers.contentType?.mimeType ?? '';
      final state = res.statusCode == 200 && bytes > 0
          ? 'ok'
          : (res.statusCode == 200 ? 'empty' : 'http${res.statusCode}');
      final p = _Probe(state, res.statusCode, sw.elapsedMilliseconds, bytes, ct);
      _log(p, url);
      return p;
    } catch (e) {
      client.close(force: true);
      final p = _Probe('err', 0, sw.elapsedMilliseconds, 0, e.runtimeType.toString());
      _log(p, url);
      return p;
    }
  }

  void _log(_Probe p, String url) {
    debugPrint('QA_POSTER ${p.state} ${p.code} ${p.ms}ms ${p.bytes}B '
        '${p.note} $url');
  }

  Color _tint(String state) {
    if (state == 'ok') return const Color(0xFF1B5E20);
    if (state == 'http403') return const Color(0xFFB71C1C);
    if (state == 'http404') return const Color(0xFF4A148C);
    if (state == 'empty') return const Color(0xFFE65100);
    if (state == 'err') return const Color(0xFF0D47A1);
    return const Color(0xFF37474F);
  }

  @override
  Widget build(BuildContext context) {
    final ok = _probe.values.where((p) => p.state == 'ok').length;
    return Scaffold(
      backgroundColor: const Color(0xFF101216),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              color: Colors.black,
              child: Text(
                'QA posters: ${_probe.length}/${_items.length} probed, '
                '$ok ok${_done ? ' - done' : ' - running'}',
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
              ),
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
                padding: const EdgeInsets.all(4),
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                childAspectRatio: 0.62,
                children: [
                  for (final it in _items) _tile(it),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> it) {
    final url = it['url'] as String;
    final p = _probe[url];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              color: const Color(0xFF23262E),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                loadingBuilder: (c, child, prog) => prog == null
                    ? child
                    : const Center(
                        child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))),
                errorBuilder: (c, e, st) => const Center(
                  child: Icon(Icons.broken_image, color: Colors.redAccent, size: 20),
                ),
              ),
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
          color: p == null ? const Color(0xFF37474F) : _tint(p.state),
          child: Text(
            p == null ? '...' : '${p.state} ${p.ms}ms',
            maxLines: 1,
            overflow: TextOverflow.clip,
            style: const TextStyle(color: Colors.white, fontSize: 9.5),
          ),
        ),
      ],
    );
  }
}

class _Probe {
  const _Probe(this.state, this.code, this.ms, this.bytes, this.note);
  final String state;
  final int code;
  final int ms;
  final int bytes;
  final String note;
}
