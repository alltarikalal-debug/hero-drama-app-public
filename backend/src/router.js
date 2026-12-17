'use strict';
/**
 * Minimal router for feature modules (WS0).
 *
 * A feature module registers concrete paths; nothing here touches the legacy
 * if-chain in routes.js. Patterns use `:name` segments, which arrive on
 * ctx.params. Handlers receive one object:
 *
 *   { req, res, url, body, params, path, method, ok, err, db, helpers }
 *
 * and return `true` when they have written a response. Anything else means
 * "not handled", and the caller falls through.
 */
function compile(pattern) {
  const names = [];
  const rx = pattern
    .split('/')
    .map((seg) => {
      if (seg.startsWith(':')) { names.push(seg.slice(1)); return '([^/]+)'; }
      return seg.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    })
    .join('/');
  return { rx: new RegExp('^' + rx + '$'), names };
}
class Router {
  constructor(scope) { this.scope = scope; this.routes = []; }
  add(method, pattern, handler) {
    if (typeof pattern !== 'string' || !pattern.startsWith('/')) throw new Error('route pattern must start with /');
    if (typeof handler !== 'function') throw new Error('route handler must be a function');
    const { rx, names } = compile(pattern);
    this.routes.push({ method: method.toUpperCase(), pattern, rx, names, handler });
    return this;
  }
  get(p, h) { return this.add('GET', p, h); }
  post(p, h) { return this.add('POST', p, h); }
  patch(p, h) { return this.add('PATCH', p, h); }
  put(p, h) { return this.add('PUT', p, h); }
  delete(p, h) { return this.add('DELETE', p, h); }
  match(method, path) {
    for (const r of this.routes) {
      if (r.method !== method) continue;
      const m = r.rx.exec(path);
      if (!m) continue;
      const params = {};
      r.names.forEach((n, i) => { params[n] = decodeURIComponent(m[i + 1]); });
      return { route: r, params };
    }
    return null;
  }
  list() { return this.routes.map((r) => ({ method: r.method, pattern: r.pattern })); }
}
module.exports = { Router };
