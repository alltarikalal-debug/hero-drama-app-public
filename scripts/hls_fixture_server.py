#!/usr/bin/env python3
"""Fixture API + media server for the HLS ladder proof.

Serves exactly the calls the QA player entry makes (for-you, series, episodes,
playback) plus the real ffmpeg-built ladder, so the emulator can play a
transcoded ladder that no mock produced.

Three modes, one per cell of the proof:
  hls            the playback payload carries `hls` (the normal path)
  no-hls         the payload has no `hls` key at all (the rollback path)
  dub-with-hls   a `?lang` request gets the dub MP4 *and* an `hls` block, which
                 is the worst case: a server that sends a ladder for a dub.
                 The app must play the dub MP4 and never fetch the manifest.

Every media request is logged as `MEDIA <path> <bytes>` on stderr, so the run
can prove which rungs were actually fetched, in bytes, independently of what
the player reports.

Rate shaping is done here, in the server, rather than with the emulator's
-netspeed: adb reverse carries the traffic over the adb channel, not over the
emulated NIC, so -netspeed would not slow this stream at all and the "weak
link" cell would be a lie.
"""
import argparse
import json
import os
import re
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ARGS = None
T0 = time.time()

SERIES_ID = 'qa-ladder-series'
EP1 = 'qa-ladder-ep1'
EP2 = 'qa-ladder-ep2'


def ladder_from_master(root):
    """Read the real ladder out of the built master playlist.

    The payload's ladder is then the ladder that exists on disk, not a list
    typed into this file that could drift from what ffmpeg produced.
    """
    path = os.path.join(root, 'master.m3u8')
    rungs = []
    try:
        text = open(path, encoding='utf8').read()
    except OSError:
        return rungs
    labels = {640: '360p', 854: '480p', 1280: '720p'}
    for line in text.splitlines():
        if not line.startswith('#EXT-X-STREAM-INF'):
            continue
        bw = re.search(r'BANDWIDTH=(\d+)', line)
        res = re.search(r'RESOLUTION=(\d+)x(\d+)', line)
        if not res:
            continue
        w, h = int(res.group(1)), int(res.group(2))
        rungs.append({
            'label': labels.get(w, '%dp' % h),
            'width': w,
            'height': h,
            'bandwidth': int(bw.group(1)) if bw else 0,
            'mode': 'abr',
        })
    rungs.sort(key=lambda r: r['bandwidth'])
    return rungs


def series_json(base):
    return {
        'id': SERIES_ID,
        'slug': SERIES_ID,
        'title': 'QA Ladder Series',
        'synopsis': 'Fixture series for the HLS ladder proof.',
        'coverImageUrl': base + '/media/poster.png',
        'heroImageUrl': base + '/media/poster.png',
        'releaseYear': 2026,
        'totalEpisodes': 2,
        'totalSeasons': 1,
        'language': 'en',
        'genreName': 'Drama',
        'isFree': True,
        'tags': [],
    }


def episode_json(base, eid, num):
    return {
        'id': eid,
        'seriesId': SERIES_ID,
        'seasonNumber': 1,
        'episodeNumber': num,
        'title': 'Ladder %d' % num,
        'description': 'Fixture episode for the HLS ladder proof.',
        'videoUrl': base + '/media/source.mp4',
        'thumbnailUrl': base + '/media/poster.png',
        'durationSeconds': 150,
        'isFree': True,
        'isUnlocked': True,
        'coinCost': 0,
        'viewCount': 0,
        'sortOrder': num,
    }


def playback_json(base, eid, lang):
    dubbed = bool(lang)
    if dubbed:
        video = base + '/media/dub_%s.mp4' % lang
    else:
        video = base + '/media/source.mp4'
    payload = {
        'videoUrl': video,
        'qualities': [{'label': 'Auto', 'url': video}],
        'captionLanguages': [],
        'blurSegments': [],
        'playbackToken': 'fixture-token',
        'signedVideoUrl': video + '?exp=9999999999&sig=fixture',
    }
    # Only the episode under test carries a ladder. The player preloads the
    # NEXT episode, and when both carried the same manifest the preloaded
    # controller fetched the same segments a second time: run 50109696102 shows
    # every segment requested twice. That doubles the decoder load on a
    # two-core runner and muddies both the rate and the rung reading, so the
    # preload is kept on the mp4 and the ladder requests belong to one player.
    include_hls = eid == EP1 and (ARGS.mode in ('hls', 'local') or (ARGS.mode == 'dub-with-hls' and dubbed))
    if include_hls:
        # local mode: the manifest URL points at the device's own storage, so the
        # media path has no socket in it at all. Everything else is unchanged, so
        # the only difference between this cell and `fast` is where the bytes come
        # from.
        manifest_url = ARGS.local_manifest if ARGS.mode == 'local' else base + '/ladder/master.m3u8'
        payload['hls'] = {
            'type': 'hls',
            'manifestUrl': manifest_url,
            'expiresAt': 9999999999,
            'durationSeconds': 150,
            'ladder': ladder_from_master(ARGS.root),
        }
    return payload


class Handler(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def log_message(self, fmt, *a):
        pass

    def _send_json(self, obj, code=200):
        body = json.dumps(obj).encode('utf8')
        self.send_response(code)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _send_file(self, path):
        if not os.path.isfile(path):
            self._send_json({'error': {'code': 'NOT_FOUND', 'message': path}}, 404)
            return
        size = os.path.getsize(path)
        start, end = 0, size - 1
        code = 200
        rng = self.headers.get('Range')
        if rng:
            m = re.match(r'bytes=(\d*)-(\d*)', rng)
            if m:
                if m.group(1):
                    start = int(m.group(1))
                if m.group(2):
                    end = int(m.group(2))
                if start >= size:
                    self.send_response(416)
                    self.send_header('Content-Range', 'bytes */%d' % size)
                    self.send_header('Content-Length', '0')
                    self.end_headers()
                    return
                code = 206
        length = end - start + 1
        ctype = 'application/octet-stream'
        if path.endswith('.m3u8'):
            ctype = 'application/vnd.apple.mpegurl'
        elif path.endswith('.ts'):
            ctype = 'video/mp2t'
        elif path.endswith('.mp4'):
            ctype = 'video/mp4'
        elif path.endswith('.png'):
            ctype = 'image/png'
        self.send_response(code)
        self.send_header('Content-Type', ctype)
        self.send_header('Content-Length', str(length))
        self.send_header('Accept-Ranges', 'bytes')
        if code == 206:
            self.send_header('Content-Range', 'bytes %d-%d/%d' % (start, end, size))
        self.end_headers()
        sent = 0
        chunk = 16384
        rate = ARGS.rate_kbps
        t0 = time.time()
        with open(path, 'rb') as f:
            f.seek(start)
            remaining = length
            while remaining > 0:
                data = f.read(min(chunk, remaining))
                if not data:
                    break
                self.wfile.write(data)
                sent += len(data)
                remaining -= len(data)
                if rate > 0:
                    # Shape to the requested rate, measured from the first byte.
                    due = sent / (rate * 1024.0 / 8.0)
                    spent = time.time() - t0
                    if due > spent:
                        time.sleep(due - spent)
        # The timestamp is what makes the delivered rate measurable: the
        # analysis step turns consecutive lines into Mbps, so a cell that did
        # not upshift can say whether the link could carry the higher rung.
        sys.stderr.write('MEDIA %s %d %.3f\n' % (self.path, sent, time.time() - T0))
        sys.stderr.flush()

    def do_GET(self):
        path = self.path.split('?', 1)[0]
        query = self.path[len(path):]
        base = 'http://%s' % self.headers.get('Host', '127.0.0.1:%d' % ARGS.port)
        lang = ''
        m = re.search(r'lang=([A-Za-z-]+)', query)
        if m:
            lang = m.group(1)

        if path.startswith('/ladder/'):
            self._send_file(os.path.join(ARGS.root, path[len('/ladder/'):]))
            return
        if path.startswith('/media/'):
            self._send_file(os.path.join(ARGS.media, path[len('/media/'):]))
            return
        if path == '/api/v1/for-you':
            self._send_json({'data': {'series': [series_json(base)]}})
            return
        if path == '/api/v1/series/%s' % SERIES_ID:
            self._send_json({'data': {
                'series': series_json(base), 'cast': [], 'related': [],
            }})
            return
        if path == '/api/v1/series/%s/episodes' % SERIES_ID:
            self._send_json({'data': {'episodes': [
                episode_json(base, EP1, 1), episode_json(base, EP2, 2),
            ]}})
            return
        if path.startswith('/api/v1/episodes/') and path.endswith('/playback'):
            eid = path[len('/api/v1/episodes/'):-len('/playback')]
            sys.stderr.write('PLAYBACK %s lang=%s mode=%s\n' % (eid, lang or '-', ARGS.mode))
            sys.stderr.flush()
            self._send_json({'data': playback_json(base, eid, lang)})
            return
        self._send_json({'error': {'code': 'NOT_FOUND', 'message': path}}, 404)


def main():
    global ARGS
    ap = argparse.ArgumentParser()
    ap.add_argument('--port', type=int, default=8080)
    ap.add_argument('--host', default='0.0.0.0',
                    help='bind address; the emulator reaches the runner as 10.0.2.2')
    ap.add_argument('--root', required=True, help='directory holding master.m3u8')
    ap.add_argument('--media', required=True, help='directory holding the mp4 files')
    ap.add_argument('--mode', choices=['hls', 'no-hls', 'dub-with-hls', 'local'], default='hls')
    ap.add_argument('--local-manifest', default='',
                    help='local mode only: the manifest URL the player must open, '
                         'e.g. asset:assets/qa_ladder/master.m3u8')
    ap.add_argument('--rate-kbps', type=int, default=0, help='0 = unshaped')
    ARGS = ap.parse_args()
    srv = ThreadingHTTPServer((ARGS.host, ARGS.port), Handler)
    sys.stderr.write('fixture up on %s:%d mode=%s rate=%dkbps\n'
                     % (ARGS.host, ARGS.port, ARGS.mode, ARGS.rate_kbps))
    sys.stderr.flush()
    srv.serve_forever()


if __name__ == '__main__':
    main()
