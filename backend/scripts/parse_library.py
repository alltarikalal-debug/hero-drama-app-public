#!/usr/bin/env python3
"""Parse the user's library HTML (data only) into catalog JSON. Never executes
or fetches anything from the file. Pack links are NOT carried (user rule: no
pack links, data only); only a source flag is kept."""
import re, sys, json, html, base64, hashlib, os
src = sys.argv[1]; out = sys.argv[2]; posters_dir = sys.argv[3] if len(sys.argv) > 3 else None
s = open(src, encoding='utf-8').read()
sections = [(m.start(), re.sub(r'<.*?>', '', m.group(0)).strip()) for m in re.finditer(r'<h2>.*?</h2>', s)]
def section_of(pos):
    cur = ''
    for p, t in sections:
        if p <= pos: cur = t
    return cur
items = []
for m in re.finditer(r'<div class="card">(.*?)</div></div>', s, re.S):
    c = m.group(1)
    h3 = re.search(r'<h3>(.*?)</h3>', c, re.S)
    raw = html.unescape(re.sub(r'<.*?>', '', h3.group(1))).strip() if h3 else ''
    mm = re.match(r'(\d+)\.\s*(.*)', raw)
    n, title = (int(mm.group(1)), mm.group(2).strip()) if mm else (None, raw)
    meta_m = re.search(r'<div class="meta">(.*?)</div>', c, re.S)
    meta = html.unescape(re.sub(r'<.*?>', '', meta_m.group(1))).strip() if meta_m else ''
    desc_m = re.search(r'<p>(.*?)</p>', c, re.S)
    desc = html.unescape(re.sub(r'<.*?>', '', desc_m.group(1))).strip() if desc_m else ''
    img = re.search(r'<img[^>]*src="([^"]*)"', c)
    img = img.group(1) if img else None
    eps = re.search(r'(\d+)\s*حلقة', meta)
    res = re.search(r'(\d{3,4}x\d{3,4})', meta)
    platform = meta.split('•')[0].strip() if '•' in meta else ''
    if re.match(r'^\d', platform): platform = ''
    subs = 'ar+en' if ('عربي' in meta and 'إنجليزي' in meta) else ('full' if 'ترجمة كاملة' in meta else '')
    poster = {'kind': None}
    if img:
        if img.startswith('data:image'):
            poster = {'kind': 'embedded', 'bytes': len(img)}
            if posters_dir:
                b64 = img.split(',', 1)[1]
                ext = 'jpg' if 'jpeg' in img[:30] else ('png' if 'png' in img[:30] else 'webp')
                os.makedirs(posters_dir, exist_ok=True)
                fn = f'{len(items)+1:03d}.{ext}'
                open(os.path.join(posters_dir, fn), 'wb').write(base64.b64decode(b64))
                poster['file'] = fn
        else:
            poster = {'kind': 'url', 'url': img}
    has_go = 'gofile.io' in c; has_dr = 'drive.google.com' in c
    items.append({'n': n, 'section': section_of(m.start()), 'title': title, 'platform': platform,
                  'episodes': int(eps.group(1)) if eps else None, 'resolution': res.group(1) if res else None,
                  'subtitles': subs, 'description': desc or None, 'poster': poster,
                  'source': 'gofile' if has_go else ('drive' if has_dr else None), 'meta_raw': meta})
json.dump(items, open(out, 'w'), ensure_ascii=False, indent=1)
