// The verifier must accept BOTH Firebase issuer forms for the configured
// project. Google mints https://securetoken.google.com/<project> today, while
// older projects and some sign-in paths mint https://securetoken.firebaseio.com/<project>.
// A verifier that knows only one form turns a good token into a 401, which is
// exactly the sign-in outage this test exists to prevent from coming back.
//
// Plain node, no deps: node --test test/firebase-issuer.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const firebase = require('../src/firebase.js');

const PROJECT = 'hero-drama';
const KID = 'test-kid-1';

const { privateKey, publicKey } = crypto.generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwk = { ...publicKey.export({ format: 'jwk' }), kid: KID, alg: 'RS256', use: 'sig' };
firebase.__setFetchForTests(async () => ({ keys: [jwk] }));

const b64 = (o) => Buffer.from(JSON.stringify(o)).toString('base64url');
function mint(claims, header = { alg: 'RS256', kid: KID, typ: 'JWT' }) {
  const body = `${b64(header)}.${b64(claims)}`;
  const sig = crypto.sign('RSA-SHA256', Buffer.from(body), privateKey).toString('base64url');
  return `${body}.${sig}`;
}
const now = () => Math.floor(Date.now() / 1000);
const base = (over = {}) => ({
  iss: `https://securetoken.google.com/${PROJECT}`,
  aud: PROJECT, sub: 'uid-123', iat: now() - 10, exp: now() + 3600,
  firebase: { sign_in_provider: 'anonymous' }, ...over,
});

test('accepts the securetoken.google.com issuer', async () => {
  const claims = await firebase.verifyFirebaseIdToken(mint(base()), { projectId: PROJECT });
  assert.ok(claims, 'token with the google.com issuer must verify');
  assert.equal(claims.firebaseUid, 'uid-123');
  assert.equal(claims.isAnonymous, true);
});

test('accepts the legacy securetoken.firebaseio.com issuer', async () => {
  const token = mint(base({ iss: `https://securetoken.firebaseio.com/${PROJECT}` }));
  const claims = await firebase.verifyFirebaseIdToken(token, { projectId: PROJECT });
  assert.ok(claims, 'token with the firebaseio.com issuer must verify');
});

test('rejects an issuer for another project', async () => {
  const token = mint(base({ iss: 'https://securetoken.google.com/some-other-project' }));
  assert.equal(await firebase.verifyFirebaseIdToken(token, { projectId: PROJECT }), null);
});

test('rejects the wrong audience even with a known issuer', async () => {
  const token = mint(base({ aud: 'some-other-project' }));
  assert.equal(await firebase.verifyFirebaseIdToken(token, { projectId: PROJECT }), null);
});

test('rejects an expired token and a bad signature', async () => {
  assert.equal(await firebase.verifyFirebaseIdToken(mint(base({ exp: now() - 5 })), { projectId: PROJECT }), null);
  const good = mint(base());
  const parts = good.split('.');
  const tampered = `${parts[0]}.${parts[1]}.${parts[2].slice(0, -4)}AAAA`;
  assert.equal(await firebase.verifyFirebaseIdToken(tampered, { projectId: PROJECT }), null);
});

test('issuerMatches accepts both forms and nothing else', () => {
  assert.equal(firebase.issuerMatches(`https://securetoken.google.com/${PROJECT}`, PROJECT), true);
  assert.equal(firebase.issuerMatches(`https://securetoken.firebaseio.com/${PROJECT}`, PROJECT), true);
  assert.equal(firebase.issuerMatches('https://securetoken.google.com/other', PROJECT), false);
  assert.equal(firebase.issuerMatches('https://evil.example.com/' + PROJECT, PROJECT), false);
  assert.equal(firebase.issuerMatches(undefined, PROJECT), false);
});
