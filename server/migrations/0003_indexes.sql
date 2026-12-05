-- Indexes that depend on columns added in 0002_columns.sql.
-- (In the Node build this ran inside a try/catch after the ALTERs; as a
-- migration file it must run after them, not before.)

CREATE UNIQUE INDEX IF NOT EXISTS idx_users_referral_code ON users(referralCode);
