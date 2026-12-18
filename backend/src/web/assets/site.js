/* The site's only script. ~4 KB, no framework, deferred.
 *
 * Everything it does is an enhancement: the page is complete without it, which
 * is why the reveal animations only hide content once this file has run and put
 * `js` on <html>. A crawler, an old browser or a failed request all see the
 * finished page.
 */
(function () {
  var d = document, $ = function (s, r) { return (r || d).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || d).querySelectorAll(s)); };
  var rm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  d.documentElement.classList.add('js');

  /* --- topbar -------------------------------------------------------- */
  var top = $('#topbar'), menu = $('#menuBtn'), nav = $('#nav');
  if (top) {
    var onScroll = function () { top.classList.toggle('scrolled', window.scrollY > 24); };
    addEventListener('scroll', onScroll, { passive: true }); onScroll();
  }
  function setMenu(open) {
    if (!top || !menu || !nav) return;
    top.classList.toggle('menu-open', open);
    menu.setAttribute('aria-expanded', open ? 'true' : 'false');
    nav.classList.toggle('open', open);
  }
  if (menu) menu.addEventListener('click', function () { setMenu(menu.getAttribute('aria-expanded') !== 'true'); });
  if (nav) $$('a', nav).forEach(function (a) { a.addEventListener('click', function () { setMenu(false); }); });
  addEventListener('keydown', function (e) { if (e.key === 'Escape') setMenu(false); });

  /* --- reveal + progress --------------------------------------------- */
  var prog = $('#prog');
  if (prog) addEventListener('scroll', function () {
    var h = d.documentElement.scrollHeight - innerHeight;
    prog.style.width = (h > 0 ? (scrollY / h) * 100 : 0) + '%';
  }, { passive: true });

  $$('section.block, .num, .bt, .q, .trust, .fs, .pl').forEach(function (el, i) {
    if (!el.classList.contains('rv')) { el.classList.add('rv'); el.style.setProperty('--d', (i % 4) * 0.06 + 's'); }
  });
  if ('IntersectionObserver' in window && !rm) {
    var io = new IntersectionObserver(function (es) {
      es.forEach(function (x) { if (x.isIntersecting) { x.target.classList.add('in'); io.unobserve(x.target); } });
    }, { threshold: 0.08, rootMargin: '0px 0px -4% 0px' });
    $$('.rv').forEach(function (el) { io.observe(el); });
  } else {
    $$('.rv').forEach(function (el) { el.classList.add('in'); });
  }

  /* --- posters fade in when they arrive ------------------------------ */
  function ready(img) { img.classList.add('is-ready'); }
  $$('.poster img, .pick-main img, .tc img').forEach(function (img) {
    if (img.complete) ready(img);
    else { img.addEventListener('load', function () { ready(img); }, { once: true }); img.addEventListener('error', function () { ready(img); }, { once: true }); }
  });

  /* --- counters ------------------------------------------------------- */
  $$('.num b').forEach(function (b) {
    var n = parseInt(b.textContent.replace(/[^\d]/g, ''), 10);
    if (!isFinite(n) || n < 20 || rm) return;
    var done = false;
    new IntersectionObserver(function (a, o) {
      if (!a[0].isIntersecting || done) return;
      done = true; o.disconnect();
      var t0 = performance.now();
      (function f(now) {
        var p = Math.min((now - t0) / 1200, 1), v = Math.round(n * (1 - Math.pow(1 - p, 3)));
        b.textContent = String(v);
        if (p < 1) requestAnimationFrame(f); else b.textContent = String(n);
      })(t0);
    }).observe(b);
  });

  /* --- real premiere countdown --------------------------------------- */
  var cd = $('#cd');
  if (cd && cd.dataset.at) {
    var at = Date.parse(cd.dataset.at);
    var parts = $$('b', cd);
    if (isFinite(at) && parts.length === 4) {
      (function tick() {
        var left = Math.max(0, at - Date.now()) / 1000 | 0;
        [left / 86400 | 0, left / 3600 % 24 | 0, left / 60 % 60 | 0, left % 60].forEach(function (v, i) {
          parts[i].textContent = ('0' + v).slice(-2);
        });
        if (left > 0) setTimeout(tick, 1000);
      })();
    }
  }

  /* --- phone stage ---------------------------------------------------- */
  var scr = $('.scr');
  if (scr) {
    var imgs = $$('img', scr), bars = $$('#bars i'), capT = $('#capT'), capS = $('#capS'), k = 0;
    function show(n) {
      k = n % imgs.length;
      imgs.forEach(function (x, i) { x.classList.toggle('on', i === k); });
      bars.forEach(function (b, i) { b.className = i < k ? 'done' : i === k ? 'on' : ''; });
      if (capT) capT.textContent = imgs[k].dataset.t || '';
      if (capS) capS.textContent = imgs[k].dataset.s || '';
    }
    if (imgs.length) { show(0); if (!rm) setInterval(function () { show(k + 1); }, 3600); }
  }

  /* --- dialog --------------------------------------------------------- */
  var dlg = $('#dlg');
  function openDlg(title, text) {
    if (!dlg) return;
    $('#dlgTitle').textContent = title || '';
    $('#dlgText').textContent = text || '';
    if (!dlg.open) dlg.showModal();
  }
  if (dlg) {
    var x = $('#dlgX'), cta = $('#dlgCta');
    if (x) x.addEventListener('click', function () { dlg.close(); });
    if (cta) cta.addEventListener('click', function () { dlg.close(); });
    dlg.addEventListener('click', function (e) {
      var r = dlg.getBoundingClientRect();
      if (e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom) dlg.close();
    });
    $$('[data-modal]').forEach(function (b) {
      b.addEventListener('click', function () { openDlg(b.dataset.title, b.dataset.text); });
    });
    $$('.is-soon').forEach(function (b) {
      b.addEventListener('click', function (e) {
        e.preventDefault();
        openDlg(b.dataset.title || b.textContent.trim(), b.dataset.text || '');
      });
    });
  }

  /* --- one-episode preview -------------------------------------------- */
  var watch = $('#watch');
  if (watch) {
    var video = $('#preview'), first = $('#playFirst'), handoff = $('#handoff');
    function play() {
      if (!video) return;
      if (!video.src) video.src = watch.dataset.src;
      if (first) first.hidden = true;
      video.play().catch(function () { /* autoplay blocked: the native control is there */ });
    }
    if (first) first.addEventListener('click', play);
    if (video) {
      video.addEventListener('ended', function () {
        if (handoff) handoff.hidden = false;
        if (video.requestFullscreen && d.fullscreenElement) d.exitFullscreen().catch(function () {});
      });
      video.addEventListener('error', function () {
        if (first) first.hidden = false;
        var p = $('.watch-frame p.err');
        if (!p) { p = d.createElement('p'); p.className = 'err'; p.textContent = watch.dataset.error || 'Video unavailable'; video.parentNode.appendChild(p); }
      });
    }
  }

  /* --- search shortcut ------------------------------------------------ */
  var s = $('#search');
  if (s) {
    addEventListener('keydown', function (e) {
      if (e.key === '/' && !e.metaKey && !e.ctrlKey && !e.altKey && !/^(INPUT|TEXTAREA|SELECT)$/.test(d.activeElement.tagName) && !d.querySelector('dialog[open]')) {
        e.preventDefault(); s.focus(); s.scrollIntoView({ block: 'center', behavior: 'smooth' });
      }
    });
  }
})();
