#!/usr/bin/env node
// scripts/check-structure.mjs, the structure gate.
//
// docs/PROJECT_MAP.md is the structure of record. This script is how that
// document stops being a wish: the map's own text is parsed and asserted
// against the tree, so a map that drifts fails the gate that ships it.
//
//   node scripts/check-structure.mjs           # from the repo root
//   node scripts/check-structure.mjs --list    # print the rule table and exit
//
// Exit 1 when a BLOCKING rule is broken. WARN rules are printed and do not
// fail: each one needs a lib/ change or an owner decision, so it is reported
// until that lands and then promoted (see RULES below).
//
// Deliberate exceptions live in scripts/structure-allowlist.json, one entry per
// path with a reason and the lane that removes it. An entry that matches
// nothing any more is itself a failure, so the list cannot rot.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { execSync } from 'node:child_process';

const ROOT = process.cwd();
const APP = 'short-drama-mobile';
const LIB = `${APP}/lib`;
const MAP = 'docs/PROJECT_MAP.md';
const ALLOW_FILE = 'scripts/structure-allowlist.json';

// blocking: false means "reported, not enforced yet, and here is what unblocks it".
const RULES = {
  'R1 root-whitelist': { blocking: true, what: 'only the entries PROJECT_MAP §1 names live at the repo root' },
  'R2 no-tracked-artifacts': { blocking: true, what: 'no build output, test output, database, key or env file is tracked' },
  'R3 no-b64-in-app': { blocking: true, what: 'no base64 transport file ships inside the app package' },
  'R4 assets-declared': { blocking: true, what: 'every asset folder holding shippable files is declared in pubspec.yaml' },
  'R5 no-dead-dart': { blocking: false, what: 'every lib/ file is reachable from an import', unblock: 'the lib/ dead-file list lands (app lane)' },
  'R6 layer-direction': { blocking: false, what: 'presentation/ never imports services/api/', unblock: 'the lib/ layer list lands (app lane)' },
  'R7 deps-used': { blocking: true, what: 'every pubspec dependency is imported somewhere' },
  'R8 docs-links': { blocking: true, what: 'every relative link in the docs resolves' },
  'R9 single-source': { blocking: false, what: 'the same bytes are not shipped by two trees', unblock: 'owner picks the poster source of record' },
  'R10 widgets-shared': { blocking: false, what: 'lib/widgets/ files serve >= 2 features', unblock: 'the lib/ widget list lands (app lane)' },
  'R11 map-matches-tree': { blocking: true, what: 'PROJECT_MAP describes the tree that exists: §1 root, §3 lib layout, §3 feature list' },
  'R12 imports-resolve': { blocking: true, what: 'every import in lib/, test/ and integration_test/ points at a file that exists' },
  'R13 poster-urls': { blocking: true, what: 'every /posters/ URL the backend can emit resolves to a file the server can serve (the app ships the posters)' },
  'R14 docker-context': { blocking: true, what: 'every COPY source in backend/Dockerfile exists inside the build context and is not excluded by .dockerignore' },
  'R15 workflows-documented': { blocking: true, what: 'every workflow in .github/workflows is in the map table (generated) and named by a document' },
  'R16 docs-linked': { blocking: true, what: 'every document under docs/ is named by another document or script' },
  'R17 no-tracked-but-ignored': { blocking: true, what: 'no tracked file is excluded by an ignore rule (a tracked file ships whatever the rule says)' },
  'R18 patches-applied': { blocking: true, what: 'every feature patch is applied to the tree, or carries a note saying why it is not' },
};

const fails = [];
const warns = [];
const oks = [];
const fail = (rule, msg) => {
  if (RULES[rule] && RULES[rule].blocking === false) warns.push(`${rule}: ${msg} (warn until ${RULES[rule].unblock})`);
  else fails.push(`${rule}: ${msg}`);
};
const warn = (rule, msg) => warns.push(`${rule}: ${msg}`);

const p = (...x) => path.join(ROOT, ...x);
const exists = (x) => fs.existsSync(p(x));
const read = (x) => fs.readFileSync(p(x), 'utf8');
const norm = (x) => x.split(path.sep).join('/');

function walk(dir) {
  const out = [];
  if (!exists(dir)) return out;
  for (const e of fs.readdirSync(p(dir), { withFileTypes: true })) {
    const q = path.join(dir, e.name);
    if (e.isDirectory()) out.push(...walk(q));
    else out.push(norm(q));
  }
  return out;
}

// ---- allowlist ------------------------------------------------------------
let allow = [];
try { allow = JSON.parse(read(ALLOW_FILE)).exceptions || []; } catch { allow = []; }
const used = new Set();
const allowed = (rule, key) => {
  const hit = allow.find((e) => e.rule === rule && e.path === key);
  if (hit) used.add(`${hit.rule}|${hit.path}`);
  return Boolean(hit);
};

// ---- the map, parsed ------------------------------------------------------
const mapText = exists(MAP) ? read(MAP) : '';
const fencedBlock = (afterHeading) => {
  const at = mapText.indexOf(afterHeading);
  if (at < 0) return '';
  const start = mapText.indexOf('```', at);
  if (start < 0) return '';
  const end = mapText.indexOf('```', start + 3);
  return end < 0 ? '' : mapText.slice(start + 3, end);
};
const treeEntries = (block) => {
  const names = [];
  for (const line of block.split('\n')) {
    const m = /^[├└]── ([A-Za-z0-9_.-]+)\/?\s{2,}\S/.exec(line);
    if (!m) continue;
    if (m[1] === 'hero-drama-app' || m[1] === 'lib') continue;
    names.push(m[1]);
  }
  return names;
};
// The mirror removes a set of paths the private tree has (scripts/mirror-excludes.txt).
// The map describes the private tree, so on a mirror branch those names are
// absent by design, not by drift. The sync script reads the same file, so an
// exclusion cannot exist in one place and not the other.
const mirrorExcluded = new Set(
  (exists('scripts/mirror-excludes.txt') ? read('scripts/mirror-excludes.txt') : '')
    .split('\n')
    .map((l) => l.replace(/#.*$/, '').trim())
    .filter(Boolean)
    .map((l) => l.replace(/\/+$/, '')),
);
const mirrorSkipped = (name) => mirrorExcluded.has(name) || mirrorExcluded.has(`${APP}/${name}`) || mirrorExcluded.has(`${LIB}/${name}`);
const rootFromMap = new Set(treeEntries(fencedBlock('## 1. Repository root')));
const libFromMap = new Set(treeEntries(fencedBlock('## 3. Dart code')));
const featureLine = /Feature names of record:\s*([^.]+)\./.exec(mapText);
const featuresFromMap = new Set((featureLine ? featureLine[1] : '').split(',').map((s) => s.trim()).filter(Boolean));

// ---- R11 the map matches the tree ----------------------------------------
if (!mapText) fail('R11 map-matches-tree', `${MAP} is missing`);
for (const name of rootFromMap) {
  if (!exists(name) && !mirrorSkipped(name)) fail('R11 map-matches-tree', `${MAP} §1 names ${name}, which is not in the tree`);
}
for (const name of fs.readdirSync(ROOT)) {
  if (name.startsWith('.git') || name === '.github') continue;
  if (!rootFromMap.has(name)) fail('R11 map-matches-tree', `${name} is at the repo root and ${MAP} §1 does not name it`);
}
const libDirs = fs.readdirSync(p(LIB), { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name);
for (const d of libDirs) {
  if (!libFromMap.has(d)) fail('R11 map-matches-tree', `${LIB}/${d}/ is not described in ${MAP} §3`);
}
for (const name of libFromMap) {
  if (!exists(`${LIB}/${name}`) && !mirrorSkipped(name)) fail('R11 map-matches-tree', `${MAP} §3 names lib/${name}, which does not exist`);
}
const featureDirs = fs.readdirSync(p(LIB, 'presentation'), { withFileTypes: true }).filter((e) => e.isDirectory()).map((e) => e.name);
if (featuresFromMap.size === 0) fail('R11 map-matches-tree', `${MAP} no longer states the feature names of record`);
for (const d of featureDirs) {
  if (!featuresFromMap.has(d)) fail('R11 map-matches-tree', `presentation/${d}/ is a feature and the map's feature list of record does not name it`);
}
for (const f of featuresFromMap) {
  if (!featureDirs.includes(f)) fail('R11 map-matches-tree', `the map's feature list names ${f}, but presentation/${f}/ does not exist`);
}
oks.push(`R11 map-matches-tree: ${rootFromMap.size} root entries, ${libDirs.length} lib dirs, ${featureDirs.length} features${mirrorExcluded.size ? `, ${mirrorExcluded.size} mirror-excluded paths skipped` : ''}`);

// ---- R1 root whitelist (derived from the map, so the two cannot diverge) --
for (const name of fs.readdirSync(ROOT)) {
  if (name.startsWith('.git') || name === '.github') continue;
  if (!rootFromMap.has(name)) fail('R1 root-whitelist', `${name} is at the root and ${MAP} §1 does not name it, move it or name it`);
}
oks.push('R1 root-whitelist');

// ---- tracked files --------------------------------------------------------
let tracked = [];
try {
  tracked = execSync('git ls-files', { cwd: ROOT, encoding: 'utf8' }).split('\n').filter(Boolean);
} catch {
  warn('R2 no-tracked-artifacts', 'not a git checkout, tracked-file rules skipped');
}

// ---- R2 no build/temp output tracked -------------------------------------
const ARTIFACT = [
  [/\.(db|db-wal|db-shm)$/, 'runtime database'],
  [/(^|\/)(build|\.dart_tool|node_modules|\.gradle|Pods|\.wrangler)\//, 'build output'],
  [/\.(apk|aab|ipa|jks|keystore|log|tmp|bak|orig|rej|swp)$/, 'build or temp output'],
  [/(^|\/)key\.properties$/, 'signing config'],
  [/(^|\/)[A-Z_]*RUN[^/]*\.txt$/, 'test-run output'],
  [/(^|\/)\.env$/, 'environment file'],
];
for (const f of tracked) {
  for (const [re, what] of ARTIFACT) {
    if (!re.test(f)) continue;
    if (!allowed('R2 no-tracked-artifacts', f)) fail('R2 no-tracked-artifacts', `${f} is a ${what} and is tracked, delete it and ignore the pattern`);
    break;
  }
}
oks.push(`R2 no-tracked-artifacts: ${tracked.length} files`);

// ---- R3 no base64 in the app --------------------------------------------
for (const f of tracked.filter((x) => x.startsWith(`${APP}/`) && x.endsWith('.b64'))) {
  if (!allowed('R3 no-b64-in-app', f)) fail('R3 no-b64-in-app', `${f}, base64 is transport, never a shipped format`);
}
oks.push('R3 no-b64-in-app');

// ---- R4 asset folders declared ------------------------------------------
const pubspec = read(`${APP}/pubspec.yaml`);
const declared = new Set(pubspec.split('\n').filter((l) => /^    - assets\//.test(l)).map((l) => l.trim().slice(2).replace(/\/$/, '')));
const SHIPPABLE = /\.(png|jpg|jpeg|webp|gif|svg|mp4|mov|webm|mp3|ogg|wav|ttf|otf|json|vtt|srt)$/i;
const undeclared = new Set();
for (const f of tracked.filter((x) => x.startsWith(`${APP}/assets/`) && SHIPPABLE.test(x))) {
  const dir = path.posix.dirname(f).slice(APP.length + 1);
  if (declared.has(dir) || allowed('R4 assets-declared', dir)) continue;
  undeclared.add(dir);
}
for (const dir of undeclared) {
  fail('R4 assets-declared', `${dir}/ holds shippable files and is not declared in ${APP}/pubspec.yaml, they never reach the APK`);
}
oks.push(`R4 assets-declared: ${declared.size} folders`);

// ---- Dart graph ----------------------------------------------------------
const dart = walk(LIB).filter((f) => f.endsWith('.dart'));
const src = new Map(dart.map((f) => [f, read(f)]));
const importRe = /^\s*(?:import|export)\s+['"]([^'"]+)['"]/gm;
const resolveSpec = (from, spec) => {
  if (spec.startsWith('dart:')) return null;
  if (spec.startsWith('package:drama_now/')) return norm(path.join(LIB, spec.slice('package:drama_now/'.length)));
  if (spec.startsWith('package:')) return null;
  return norm(path.normalize(path.join(path.dirname(from), spec)));
};
const appDart = walk(`${APP}/test`).concat(walk(`${APP}/integration_test`), walk(`${APP}/tool`), walk(`${APP}/device_shots`))
  .filter((f) => f.endsWith('.dart'));
const importers = new Map(dart.map((f) => [f, []]));
for (const [f, s] of src) {
  for (const m of s.matchAll(importRe)) {
    const t = resolveSpec(f, m[1]);
    if (t && importers.has(t)) importers.get(t).push(f);
  }
}

// ---- R5 dead Dart --------------------------------------------------------
const testImports = new Set();
for (const f of appDart) {
  for (const m of read(f).matchAll(importRe)) {
    const t = resolveSpec(f, m[1]);
    if (t) testImports.add(t);
  }
}
for (const f of dart) {
  if (f === `${LIB}/main.dart` || f === `${LIB}/bootstrap.dart`) continue;
  if (f.startsWith(`${LIB}/qa/`)) continue; // dev tooling, entered from the route table
  if (importers.get(f).length) continue;
  if (allowed('R5 no-dead-dart', f)) continue;
  if (testImports.has(f)) {
    warn('R5 no-dead-dart', `${f} is imported by no lib/ file (tests reference it), production-dead`);
    continue;
  }
  fail('R5 no-dead-dart', `${f} is imported by nothing, delete it`);
}
oks.push(`R5 no-dead-dart: ${dart.length} files`);

// ---- R6 layer direction --------------------------------------------------
for (const [f, s] of src) {
  if (!f.startsWith(`${LIB}/presentation/`)) continue;
  for (const m of s.matchAll(importRe)) {
    const t = resolveSpec(f, m[1]);
    if (!t || !t.startsWith(`${LIB}/services/api/`)) continue;
    if (!allowed('R6 layer-direction', f)) fail('R6 layer-direction', `${f} imports ${t}, screens go through providers/services, never the API client`);
    break;
  }
}
oks.push('R6 layer-direction');

// ---- R12 imports resolve -------------------------------------------------
let brokenImports = 0;
for (const f of [...dart, ...appDart]) {
  const text = src.get(f) ?? read(f);
  for (const m of text.matchAll(importRe)) {
    const spec = m[1];
    if (spec.startsWith('dart:') || (spec.startsWith('package:') && !spec.startsWith('package:drama_now/'))) continue;
    const target = spec.startsWith('package:drama_now/')
      ? norm(path.join(LIB, spec.slice('package:drama_now/'.length)))
      : norm(path.normalize(path.join(path.dirname(f), spec)));
    if (exists(target)) continue;
    brokenImports++;
    const line = text.slice(0, m.index).split('\n').length;
    fail('R12 imports-resolve', `${f}:${line} imports ${spec}, which resolves to ${target} and does not exist`);
  }
}
oks.push(`R12 imports-resolve: ${dart.length + appDart.length} files, ${brokenImports} broken`);

// ---- R7 dependencies used ------------------------------------------------
const depBlock = (name) => {
  const m = new RegExp(`^${name}:\\n((?:[ \\t]+.*\\n)+)`, 'm').exec(pubspec);
  return m ? [...m[1].matchAll(/^  ([a-z0-9_]+):/gm)].map((x) => x[1]) : [];
};
const runtimeDeps = depBlock('dependencies');
const devDeps = depBlock('dev_dependencies');
const deps = [...new Set([...runtimeDeps, ...devDeps])];
const codeText = [...src.values()].join('\n')
  + walk(`${APP}/test`).concat(walk(`${APP}/integration_test`), walk(`${APP}/tool`)).map(read).join('\n')
  + read(`${APP}/analysis_options.yaml`) + pubspec;
for (const d of deps) {
  if (codeText.includes(`package:${d}/`) || codeText.includes(`package:${d}'`)) continue;
  if (new RegExp(`^${d}:`, 'm').test(pubspec)) continue; // configured by a pubspec section, not imported
  if (allowed('R7 deps-used', d)) continue;
  if (devDeps.includes(d)) {
    warn('R7 deps-used', `${APP}/pubspec.yaml: dev dependency ${d} is used by no import and no config section, add it where it belongs or drop it`);
    continue;
  }
  fail('R7 deps-used', `${APP}/pubspec.yaml: ${d} is declared and imported nowhere, remove it`);
}
oks.push(`R7 deps-used: ${deps.length} dependencies`);

// ---- R8 documentation links ---------------------------------------------
const docs = ['README.md', 'CHANGELOG.md', 'RELEASES.md']
  .concat(walk('docs').filter((f) => f.endsWith('.md')))
  .concat(walk(`${APP}/docs`).filter((f) => f.endsWith('.md')))
  .concat([`${APP}/README.md`, 'backend/README.md'])
  .filter(exists);
for (const d of docs) {
  for (const m of read(d).matchAll(/\[[^\]]*\]\(([^)\s]+)\)/g)) {
    const target = m[1];
    if (/^(https?:|mailto:|#|\/)/.test(target)) continue;
    const clean = target.split('#')[0];
    if (!clean) continue;
    const resolved = norm(path.normalize(path.join(path.dirname(d), clean)));
    if (exists(resolved) || allowed('R8 docs-links', `${d}:${target}`)) continue;
    const line = read(d).slice(0, m.index).split('\n').length;
    fail('R8 docs-links', `${d}:${line} links ${target}, which resolves to ${resolved} and does not exist`);
  }
}
oks.push(`R8 docs-links: ${docs.length} documents`);

// ---- R9 one source for the same bytes (warn) ----------------------------
const posterDirs = ['backend/public/posters', `${APP}/assets/posters`];
const byHash = new Map();
for (const dir of posterDirs) {
  for (const f of tracked.filter((x) => x.startsWith(`${dir}/`))) {
    const h = crypto.createHash('md5').update(fs.readFileSync(p(f))).digest('hex');
    byHash.set(h, [...(byHash.get(h) || []), f]);
  }
}
const dup = [...byHash.values()].filter((g) => g.length > 1);
if (dup.length) warn('R9 single-source', `${dup.length} files are byte-identical to another file in the tree (e.g. ${dup[0].join(' = ')}), one source of record`);
oks.push('R9 single-source');

// ---- R10 widgets are shared (warn) -------------------------------------
const singleFeature = [];
for (const f of dart.filter((x) => path.posix.dirname(x) === `${LIB}/widgets`)) {
  const users = new Set(importers.get(f).map((u) => u.split('/').slice(2, 3).join('/')));
  if (users.size >= 2) continue;
  singleFeature.push(path.basename(f));
}
if (singleFeature.length) {
  warn('R10 widgets-shared', `${singleFeature.length} of ${dart.filter((x) => path.posix.dirname(x) === `${LIB}/widgets`).length} files in ${LIB}/widgets serve one feature or none: ${singleFeature.sort().join(', ')}`);
}
oks.push('R10 widgets-shared');

// ---- R13 poster URLs resolve --------------------------------------------
// The API serves the app's posters (backend/src/paths.js) instead of keeping a
// second copy, so a poster URL is only correct if a file backs it. This walks
// the catalogue the seed writes from and resolves every /posters/ URL it can
// emit, which is what a renumbered set or a deleted file would break.
{
  const libPath = `${ROOT}/backend/data/library.json`;
  let lib = [];
  try { lib = JSON.parse(fs.readFileSync(libPath, 'utf8')); } catch { lib = []; }
  if (!Array.isArray(lib) || lib.length === 0) {
    fail('R13 poster-urls', `${libPath} is missing or empty, so the poster URLs cannot be checked`);
  } else {
    const posterRoot = `${APP}/assets/posters`;
    const missing = [];
    lib.forEach((t, i) => {
      const cover = t.cover || `/posters/p${String(i + 1).padStart(4, '0')}.jpg`;
      if (typeof cover !== 'string' || !cover.startsWith('/posters/')) return;
      const file = `${posterRoot}/${path.posix.basename(cover.slice('/posters/'.length))}`;
      if (!exists(file)) missing.push(cover);
    });
    if (missing.length) {
      fail('R13 poster-urls', `${missing.length} poster URLs the backend emits have no file under short-drama-mobile/assets/posters (e.g. ${missing.slice(0, 3).join(', ')})`);
    } else {
      oks.push(`R13 poster-urls: ${lib.length} catalogue entries, 0 missing posters`);
    }
  }
}

// ---- R14 the image build context can actually satisfy the Dockerfile ------
// The API image serves the app's posters, so its build context is the repo root
// (render.yaml). A COPY that names a path outside the context, or a path a
// .dockerignore rule excludes, fails the build at deploy time with a message
// about a missing file, which is a slow way to learn about a rename. This
// resolves every COPY source the way Docker would, without Docker.
{
  const dockerfile = `${ROOT}/backend/Dockerfile`;
  const ignoreFile = `${ROOT}/.dockerignore`;
  const renderFile = `${ROOT}/render.yaml`;
  if (!fs.existsSync(dockerfile)) {
    fail('R14 docker-context', `${dockerfile} is missing`);
  } else {
    // Docker ignores .dockerignore for the context unless the context is the
    // directory holding it; render.yaml names the context, so read it from
    // there rather than assuming the root.
    const render = fs.existsSync(renderFile) ? read('render.yaml') : '';
    const ctxLine = /dockerContext:\s*(\S+)/.exec(render);
    const context = ctxLine ? ctxLine[1] : '.';
    const contextDir = context === '.' || context === './' ? '' : path.posix.normalize(context).replace(/^\.\//, '').replace(/\/+$/, '');
    if (contextDir !== '') {
      fail('R14 docker-context', `render.yaml sets dockerContext: ${context}, so the Dockerfile cannot reach the app's assets; it has to be the repo root`);
    } else {
      // Docker .dockerignore: one pattern per line, '#' comments, '!' negates,
      // last matching pattern wins.
      const rules = fs.existsSync(ignoreFile)
        ? read('.dockerignore').split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#'))
        : [];
      const toRe = (pat) => {
        let p = pat.replace(/^!/, '').replace(/\/+$/, '');
        let re = '';
        for (let i = 0; i < p.length; i += 1) {
          const c = p[i];
          if (c === '*') {
            if (p[i + 1] === '*') { re += '.*'; i += 1; } else re += '[^/]*';
          } else if (c === '?') re += '[^/]';
          else re += c.replace(/[.+^${}()|[\]\\]/g, '\\$&');
        }
        return new RegExp(`^${re}$`);
      };
      const compiled = rules.map((r) => ({ negated: r.startsWith('!'), re: toRe(r) }));
      const excluded = (relPath) => {
        let out = false;
        for (const c of compiled) if (c.re.test(relPath)) out = !c.negated;
        return out;
      };
      const copies = [];
      for (const line of read('backend/Dockerfile').split('\n')) {
        const m = /^\s*(COPY|ADD)\s+(.*)$/i.exec(line);
        if (!m) continue;
        const parts = m[2].trim().split(/\s+/);
        if (parts.some((x) => x.startsWith('--from='))) continue; // other stages, not this context
        for (const src of parts.slice(0, -1)) copies.push(src);
      }
      if (copies.length === 0) {
        fail('R14 docker-context', 'backend/Dockerfile has no COPY the check can resolve, so it is not checking anything');
      } else {
        const problems = [];
        for (const src of copies) {
          const rel = path.posix.normalize(src.replace(/^\.\//, '').replace(/\/+$/, ''));
          if (rel.startsWith('..')) { problems.push(`${src} is outside the build context`); continue; }
          if (!exists(rel)) { problems.push(`${src} does not exist`); continue; }
          if (excluded(rel)) { problems.push(`${src} exists but .dockerignore excludes it`); continue; }
          if (fs.statSync(p(rel)).isDirectory()) {
            const walkRel = (dir) => {
              for (const e of fs.readdirSync(p(dir), { withFileTypes: true })) {
                const child = `${dir}/${e.name}`;
                if (excluded(child)) problems.push(`${child} is excluded by .dockerignore but sits under COPY ${src}`);
                else if (e.isDirectory()) walkRel(child);
              }
            };
            walkRel(rel);
          }
        }
        const uniq = [...new Set(problems)];
        if (uniq.length) {
          fail('R14 docker-context', `${uniq.length} COPY problem(s): ${uniq.slice(0, 3).join('; ')}`);
        } else {
          oks.push(`R14 docker-context: ${copies.length} COPY sources resolve and are not ignored`);
        }
      }
    }
  }
}


// ---- R15 automation and R16 the doc index -------------------------------
// Both tables are written by this script (--write) and compared here, so a new
// workflow or a new document that nobody indexed fails the gate instead of
// being discovered by whoever needed it at 2am. The generated blocks are cut
// out of the reference search: a table that names every file must not be able
// to satisfy the rule that requires the file to be named.
const GEN = ['workflows', 'docs'];
const genBegin = (k) => `<!-- BEGIN GENERATED:${k} -->`;
const genEnd = (k) => `<!-- END GENERATED:${k} -->`;
const stripGen = (t) => t.replace(/<!-- BEGIN GENERATED:[\s\S]*?<!-- END GENERATED:[a-z]+ -->/g, '');
const TEXT_EXT = /\.(md|ya?ml|js|mjs|dart|sh|html)$/;

// The tables describe the tree that exists, not the tree git happens to track:
// a document that is on disk but untracked still exists, and a table generated
// from `git ls-files` would disagree with the mirror about it.
const allFiles = () => {
  const out = [];
  const skip = new Set(['.git', 'build', '.dart_tool', 'node_modules', 'Pods']);
  const go = (dir) => {
    for (const e of fs.readdirSync(p(dir), { withFileTypes: true })) {
      if (skip.has(e.name)) continue;
      const q = dir ? `${dir}/${e.name}` : e.name;
      if (e.isDirectory()) go(q); else out.push(q);
    }
  };
  go('');
  return out;
};
const files = allFiles();

let corpus = null;
const refCorpus = () => {
  if (corpus) return corpus;
  corpus = [];
  // A file the mirror does not have cannot count as a reference, or the table
  // generated from the private tree would differ from the one generated in the
  // mirror and R15 would fail there for a path the mirror is right to not have.
  const underExcluded = (f) => [...mirrorExcluded].some((x) => x && (f === x || f.startsWith(`${x}/`)));
  for (const f of files) {
    if (!TEXT_EXT.test(f)) continue;
    if (f.startsWith(`${APP}/assets/`)) continue;
    if (underExcluded(f)) continue;
    try { corpus.push([f, stripGen(read(f))]); } catch { /* unreadable, not a reference source */ }
  }
  return corpus;
};
const namedBy = (needles, self) => refCorpus()
  .filter(([f, t]) => f !== self && needles.some((n) => t.includes(n)))
  .map(([f]) => f)
  .sort((a, b) => Number(b.endsWith('.md')) - Number(a.endsWith('.md')) || a.localeCompare(b));

const WF = '.github/workflows';
const onSection = (t) => {
  const m = /^on:[ \t]*$/m.exec(t);
  if (m) {
    const rest = t.slice(m.index + m[0].length);
    const end = rest.search(/\n[A-Za-z_][A-Za-z0-9_-]*:/);
    return end < 0 ? rest : rest.slice(0, end);
  }
  const inline = /^on:\s*(.+)$/m.exec(t);
  return inline ? inline[1] : '';
};
const parseWorkflow = (f) => {
  const t = read(f);
  const name = (/^name:\s*(.+)$/m.exec(t) || [])[1] || path.basename(f);
  const lines = t.split('\n');
  const at = lines.findIndex((l) => /^name:/.test(l));
  const purpose = lines.slice(at + 1).find((l) => /^#\s*\S/.test(l))?.replace(/^#\s*/, '').trim() || '';
  const on = onSection(t);
  const runs = [];
  if (/workflow_dispatch/.test(on)) runs.push('manual');
  if (/^\s{2}push:/m.test(on)) {
    const push = on.slice(on.search(/^\s{2}push:/m));
    const inline = /branches:\s*\[([^\]]*)\]/.exec(push);
    const listed = /branches:\s*\n((?:\s*-\s*\S+\n?)+)/.exec(push);
    if (inline) runs.push(`push (${inline[1].split(',').map((x) => x.trim().replace(/^['"]|['"]$/g, '')).join(', ')})`);
    else if (listed) runs.push(`push (${listed[1].split('\n').map((l) => l.replace(/^\s*-\s*/, '').trim()).filter(Boolean).join(', ')})`);
    else runs.push('push (all branches)');
  }
  if (/^\s{2}pull_request:/m.test(on)) runs.push('pull_request');
  const cron = /cron:\s*['"]([^'"]+)['"]/.exec(on);
  if (cron) runs.push(`schedule (${cron[1]})`);
  return { name, purpose, runs: runs.length ? runs.join('; ') : 'nothing' };
};

// The tables have to be the same table in both trees. A path the mirror is
// right not to have (deploy-api.yml is private-only) cannot be a row here, or
// the table generated in the private tree disagrees with the one generated in
// the mirror and R15 fails there for a path the mirror is correct to be
// missing. Same exclusion refCorpus applies to the reference search, for the
// same reason.
const excludedFromMirror = (f) =>
  [...mirrorExcluded].some((x) => x && (f === x || f.startsWith(`${x}/`)));
const workflowFiles = files.filter((f) =>
  f.startsWith(`${WF}/`) && f.endsWith('.yml') && !excludedFromMirror(f));
const docFiles = files
  .filter((f) => (f.startsWith('docs/') || f.startsWith(`${APP}/docs/`)) && f.endsWith('.md') && f !== MAP && !excludedFromMirror(f));

const docTitle = (f) => {
  const t = stripGen(read(f));
  return ((/^#\s+(.+)$/m.exec(t) || [])[1] || '').replace(/[|]/g, '/').trim();
};
const docNeedles = (f) => f.startsWith('docs/') ? [f, f.slice('docs/'.length)] : [f, path.basename(f)];

const buildWorkflows = () => [
  '| Workflow | File | Runs on | Named in |',
  '| --- | --- | --- | --- |',
  ...workflowFiles.map((f) => {
    const w = parseWorkflow(f);
    const docs = namedBy([path.basename(f)], f).filter((x) => x !== MAP);
    return `| ${w.name} | \`${f}\` | ${w.runs} | ${docs.length ? docs.slice(0, 2).map((d) => `\`${d}\``).join(', ') : '**none**'} |`;
  }),
].join('\n');

const buildDocs = () => [
  '| Document | Holds | Named in |',
  '| --- | --- | --- |',
  ...docFiles.map((f) => {
    const docs = namedBy(docNeedles(f), f).filter((x) => x !== MAP);
    const where = docs.length ? docs.slice(0, 2).map((d) => `\`${d}\``).join(', ') : '**none**';
    return `| \`${f}\` | ${docTitle(f)} | ${where} |`;
  }),
].join('\n');

const blocks = { workflows: buildWorkflows(), docs: buildDocs() };
const missingMarkers = GEN.filter((k) => !mapText.includes(genBegin(k)) || !mapText.includes(genEnd(k)));

const renderMap = () => {
  let out = mapText;
  for (const k of GEN) {
    const a = out.indexOf(genBegin(k));
    const b = out.indexOf(genEnd(k));
    if (a < 0 || b < 0) continue;
    out = `${out.slice(0, a + genBegin(k).length)}\n${blocks[k]}\n${out.slice(b)}`;
  }
  return out;
};

if (process.argv.includes('--write')) {
  if (missingMarkers.length) {
    console.error(`${MAP} has no generated ${missingMarkers.join(' or ')} block; add the section and its BEGIN/END markers by hand once, then --write maintains it`);
    process.exit(1);
  }
  fs.writeFileSync(p(MAP), renderMap());
  console.log(`wrote ${GEN.map((k) => `${k} (${blocks[k].split('\n').length - 2} rows)`).join(' and ')} into ${MAP}`);
  process.exit(0);
}

// A row for a mirror-excluded path is compared on neither side: the mirror is
// right to not have the file, and the private tree is right to list it. Without
// this, the same one-list-two-readers trap R11 already fixed would come back
// through the generated table.
const excludedRow = (line) => [...mirrorExcluded].some((x) => x && line.includes(x));
const normBlock = (t) => t.split('\n').map((l) => l.trim()).filter((l) => l && !excludedRow(l)).join('\n');
const blockCurrent = (k) => {
  const a = mapText.indexOf(genBegin(k));
  const b = mapText.indexOf(genEnd(k));
  return normBlock(mapText.slice(a + genBegin(k).length, b)) === normBlock(blocks[k]);
};

if (missingMarkers.length) {
  fail('R15 workflows-documented', `${MAP} has no generated ${missingMarkers.join(' or ')} block, so the table cannot be checked`);
} else if (!GEN.every(blockCurrent)) {
  fail('R15 workflows-documented', `${MAP} generated tables are out of date, run: node scripts/check-structure.mjs --write`);
} else {
  oks.push(`R15 workflows-documented: ${workflowFiles.length} workflows, ${docFiles.length} documents, both tables current`);
}

for (const f of workflowFiles) {
  const docs = namedBy([path.basename(f)], f).filter((x) => x !== MAP);
  if (docs.length === 0) {
    fail('R15 workflows-documented', `${f} is named by no document outside the generated table, say in one line what it is for and who dispatches it`);
  }
}
let orphanDocs = 0;
for (const f of docFiles) {
  if (namedBy(docNeedles(f), f).length === 0) {
    orphanDocs += 1;
    fail('R16 docs-linked', `${f} is named by nothing: link it from the document it belongs under, or delete it`);
  }
}
if (orphanDocs === 0) oks.push(`R16 docs-linked: ${docFiles.length} documents under docs/ are reachable`);

// ---- report --------------------------------------------------------------
if (process.argv.includes('--list')) {
  for (const [id, r] of Object.entries(RULES)) console.log(`${r.blocking ? 'BLOCKING' : 'warn    '} ${id.padEnd(24)} ${r.what}${r.unblock ? `, unblocks: ${r.unblock}` : ''}`);
  process.exit(0);
}
// The staleness check needs the tracked-file list. Without it every rule that
// iterates tracked files runs over nothing, so an entry looks dead when the file
// it names is sitting in the tree: a git-archive extraction with no .git
// reported "R3 ... matches nothing" for a fixture that was present and
// unchanged, and a red that says the opposite of the tree is worse than no check
// at all. So the check runs only when there is a list to run it against, and
// says plainly when it did not run.
// The one deliberate exception, and it is content-checked rather than a name on
// a list: the public mirror commits a placeholder google-services.json so a QA
// build has a file for the Gradle plugin, while the tree's own ignore rule keeps
// real configs out. If the tracked file ever stops being the placeholder, the
// rule below fails, so a real key cannot hide behind this.
const TRACKED_IGNORED_EXCEPTIONS = [
  {
    path: 'short-drama-mobile/android/app/google-services.json',
    why: 'the mirror commits a placeholder config so a QA build has a file; the real one is never tracked',
    holds: (body) => body.includes('PLACEHOLDER-NOT-A-KEY') && body.includes('hero-drama-qa'),
  },
];

// ---- R18 feature patches are applied, or say why not -----------------------
// A patch file sitting in a feature's patches/ directory is a change to a file
// the feature does not own, waiting for whoever does. Nothing checked that they
// were applied, and three of them (sharp, the media_* settings keys, src/mediaUrl.js)
// went missing that way without a red mark anywhere: "not applied" and "not
// needed" looked identical. A patch is fine either way, but it has to say which.
{
  const RULE = 'R18 patches-applied';
  const featureDirs = fs.existsSync(p('backend/src/features'))
    ? fs.readdirSync(p('backend/src/features'), { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => d.name)
    : [];
  const patches = [];
  for (const f of featureDirs) {
    const dir = `backend/src/features/${f}/patches`;
    if (!fs.existsSync(p(dir))) continue;
    for (const name of fs.readdirSync(p(dir)).filter((n) => n.endsWith('.patch'))) patches.push(`${dir}/${name}`);
  }
  for (const patch of patches) {
    // A deliberate non-application says so either in a sibling note or in a
    // header line. Either way the reason is printed, so the exception is visible
    // in the check's own output and cannot be mistaken for a silent pass.
    let reason = '';
    const notePath = `${patch}.not-applied.md`;
    if (fs.existsSync(p(notePath))) {
      const note = read(notePath).split('\n').map((l) => l.trim()).filter((l) => l && !l.startsWith('#'));
      reason = note[0] || 'see ' + notePath;
    } else {
      const header = read(patch).split('\n').slice(0, 40).find((l) => /^#\s*not-applied\s*:/i.test(l));
      if (header) reason = header.replace(/^#\s*not-applied\s*:\s*/i, '').trim();
    }

    const run = (args) => {
      try { execSync(`git apply ${args} -- ${JSON.stringify(patch)}`, { cwd: ROOT, stdio: 'ignore' }); return true; } catch { return false; }
    };
    const applied = run('--check --reverse');
    const applicable = applied ? true : run('--check');

    if (applied) {
      oks.push(`${RULE}: ${patch} is applied`);
    } else if (reason) {
      oks.push(`${RULE}: ${patch} is NOT applied, on purpose: ${reason}`);
    } else if (!applicable) {
      fail(RULE, `${patch} is not applied and no longer applies: the tree moved under it, so either re-cut it or write ${notePath} saying it is not needed`);
    } else {
      fail(RULE, `${patch} is not applied: it applies cleanly to this tree, so apply it or write ${notePath} saying it is not needed`);
    }
  }
}

// ---- R17 no tracked file that an ignore rule excludes ----------------------
// A .gitignore cannot enforce anything about a file that is already tracked: the
// file ships, and the rule reads like protection while doing nothing. Both of
// today's failures were exactly this - node_modules committed as a symlink the
// rule could not match, and google-services.json tracked while its own rule
// ignored it, which kept a live Firebase key in every commit and in the public
// mirror for as long as the rule had been in place. This is the check that finds
// that class, and until now it only ever ran when a person typed it.
{
  const RULE = 'R17 no-tracked-but-ignored';
  let offenders = null;
  try {
    offenders = execSync('git ls-files -ci --exclude-standard', { cwd: ROOT, encoding: 'utf8' })
      .split('\n').map((l) => l.trim()).filter(Boolean);
  } catch (e) {
    warn(RULE, `could not list tracked-and-ignored files (${String(e.message).split('\n')[0]})`);
  }
  if (offenders !== null) {
    if (offenders.length === 0) {
      oks.push(`${RULE}: no tracked file is excluded by an ignore rule`);
    } else {
      for (const f of offenders) {
        const deliberate = TRACKED_IGNORED_EXCEPTIONS.find((e) => e.path === f);
        if (deliberate) {
          let body = '';
          try { body = read(f); } catch { body = ''; }
          if (deliberate.holds(body)) {
            oks.push(`${RULE}: ${f} is tracked and ignored on purpose (${deliberate.why})`);
            continue;
          }
          fail(RULE, `${f} is tracked and ignored, and it is no longer the placeholder it is allowed to be: `
            + 'a real config must never be tracked, whatever the mirror needs');
          continue;
        }
        let rule = 'an ignore rule';
        try {
          const v = execSync(`git check-ignore -v --no-index -- ${JSON.stringify(f)}`, { cwd: ROOT, encoding: 'utf8' }).trim();
          if (v) {
            // git prints "<source>:<line>:<pattern>\t<pathname>"
            const [where] = v.split('\t');
            const [src, line, ...pat] = where.split(':');
            rule = `${src}:${line} ("${pat.join(':')}")`;
          }
        } catch { /* no matching line to quote */ }
        fail(RULE, `${f} is tracked and excluded by ${rule}: a tracked file ships whatever the rule says, so untrack it or delete the rule`);
      }
    }
  }
}

const trackedAvailable = tracked.length > 0;
if (!trackedAvailable) {
  warn('allowlist', 'entries were not checked for staleness: no tracked-file list (not a git checkout)');
}
const stale = trackedAvailable
  ? allow.filter((e) => !used.has(`${e.rule}|${e.path}`))
  : [];
const brokenRules = new Set([...fails, ...warns].map((l) => l.split(':')[0]));
for (const o of oks) {
  const rule = o.split(':')[0];
  if (!brokenRules.has(rule)) console.log(`ok   ${o}`);
}
for (const w of warns) console.log(`WARN ${w}`);
for (const f of fails) console.log(`FAIL ${f}`);
for (const e of stale) console.log(`FAIL allowlist: ${e.rule} ${e.path} matches nothing, delete the entry`);

const blocking = fails.length + stale.length;
console.log(`\n${blocking === 0 ? 'structure: PASS' : `structure: FAIL (${blocking} blocking, ${warns.length} warnings)`}`);
process.exit(blocking === 0 ? 0 : 1);
