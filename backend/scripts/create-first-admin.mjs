#!/usr/bin/env node
// Create the first staff owner from the server's command line (WS1).
//
// There is deliberately no HTTP endpoint for this and no shipped default
// account: the first owner is made by someone who already has shell access to
// the machine, and only while no owner exists. Running it a second time
// refuses, so it can never quietly reset an existing installation.
//
//   DB_HOST=127.0.0.1 DB_USER=hero DB_PASSWORD=... DB_NAME=hero_drama \
//     node scripts/create-first-admin.mjs --email you@example.com --name "Your Name"
//
// The password comes from one of, in this order:
//   --password-stdin        read one line from stdin (safe in scripts)
//   STAFF_PASSWORD=...      environment variable (safe in a unit file)
//   --generate              print a strong password once and use it
//   (nothing given)         --generate behaviour
// A password passed as --password is accepted but discouraged: it lands in the
// shell history and in `ps`. The script says so and still refuses anything
// shorter than 10 characters.
//
// It applies pending migrations first, so a fresh server needs no other step.
import { createRequire } from 'node:module';
import crypto from 'node:crypto';
import readline from 'node:readline';

const require = createRequire(import.meta.url);
const db = require('../src/db.js');
const { runMigrations } = require('../src/migrate.js');
const { checkPolicy, hashPassword, generatePassword } = require('../src/features/staff/password.js');

function parseArgs(argv) {
  const out = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith('--')) { out._.push(a); continue; }
    const key = a.slice(2);
    const next = argv[i + 1];
    if (next !== undefined && !next.startsWith('--')) { out[key] = next; i++; }
    else out[key] = true;
  }
  return out;
}

function readLineFromStdin() {
  return new Promise((resolve) => {
    const rl = readline.createInterface({ input: process.stdin, output: process.stderr });
    rl.once('line', (line) => { rl.close(); resolve(line); });
    rl.once('close', () => resolve(''));
  });
}

function die(message, code = 1) {
  console.error(`create-first-admin: ${message}`);
  process.exit(code);
}

const args = parseArgs(process.argv.slice(2));
const email = String(args.email || '').trim().toLowerCase();
const name = String(args.name || '').trim();

if (!email || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) die('--email is required and must be a valid address');
if (!name) die('--name is required');

let password = '';
let generated = false;
if (args['password-stdin']) {
  password = (await readLineFromStdin()).trim();
  if (!password) die('--password-stdin was given but stdin was empty');
} else if (process.env.STAFF_PASSWORD) {
  password = process.env.STAFF_PASSWORD;
} else if (args.password) {
  password = String(args.password);
  console.error('create-first-admin: warning: a password on the command line is visible to `ps` and saved in shell history.');
} else {
  password = generatePassword();
  generated = true;
}

const policy = checkPolicy(password);
if (policy) die(policy);

try {
  await db.assertReachable();
  await runMigrations(db);

  const owners = await db.all("SELECT id, email FROM staff WHERE role = 'owner' AND disabledAt IS NULL");
  if (owners.length) {
    die(`an owner already exists (${owners.map((o) => o.email).join(', ')}). This script only creates the FIRST owner; use the dashboard to add more.`);
  }

  const existing = await db.get('SELECT id FROM staff WHERE email = ?', email);
  if (existing) die(`${email} already has a staff account; promote it from the dashboard instead.`);

  const id = crypto.randomUUID();
  const t = new Date().toISOString();
  await db.run(
    'INSERT INTO staff(id,email,name,passwordHash,role,createdAt,updatedAt) VALUES(?,?,?,?,?,?,?)',
    id, email, name, await hashPassword(password), 'owner', t, t,
  );
  await db.run(
    'INSERT INTO staff_audit(id,staffId,actorLabel,action,targetType,targetId,result,ip,userAgent,meta,createdAt) VALUES(?,?,?,?,?,?,?,?,?,?,?)',
    crypto.randomUUID(), id, 'create-first-admin.mjs', 'staff.bootstrap', 'staff', id, 'ok', null, null,
    JSON.stringify({ email }), t,
  );

  console.log(`created owner ${email} (${id})`);
  console.log('2FA: this account has no authenticator yet. The first sign-in at /admin enrols one and prints ten recovery codes.');
  if (generated) {
    console.log('');
    console.log(`temporary password: ${password}`);
    console.log('Change it after the first sign-in.');
  }
  await db.close();
  process.exit(0);
} catch (e) {
  die(e.message);
}
