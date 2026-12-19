-- Arena real-user matchmaking.
-- Two real players waiting in the same round and the same bands are paired; the
-- seeded cast is dealt only when nobody is waiting. pairKind is written on every
-- match row so a simulated opponent can never be read as a person, and a real
-- pair pins no power: each side's power comes from that side's own credited
-- watch at settle time.
-- Plain DDL, no IF NOT EXISTS: MySQL 8 has no ADD COLUMN IF NOT EXISTS and no
-- CREATE INDEX IF NOT EXISTS (that is MariaDB syntax), so this file could not
-- run at all on a fresh MySQL 8 database - the CI database boot failed at
-- statement 1/3 with a syntax error before this was fixed on 2026-12-18. The
-- runner records each file in schema_migrations and applies it once, so the
-- guard was never what made a re-run safe.
ALTER TABLE arena_matches
  ADD COLUMN opponentUserId VARCHAR(64) NULL,
  ADD COLUMN pairState VARCHAR(16) NOT NULL DEFAULT 'issued',
  ADD COLUMN pairKind VARCHAR(16) NOT NULL DEFAULT 'simulated';
CREATE INDEX idx_arena_match_real ON arena_matches (roundKey, opponentUserId);
CREATE TABLE IF NOT EXISTS arena_queue(
  userId VARCHAR(64) PRIMARY KEY,
  roundKey VARCHAR(191) NOT NULL,
  level INT NOT NULL DEFAULT 1,
  pace DOUBLE NOT NULL DEFAULT 1,
  joinedAt TEXT NOT NULL,
  KEY idx_arena_queue_round (roundKey, level)
);
