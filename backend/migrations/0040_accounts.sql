-- WS4 — accounts: email + password beside Firebase.
--
-- `users` is a live table and MySQL DDL does not roll back, so this file is a
-- list of small steps, one change per statement, not one wide ALTER. If a
-- statement fails the migration runner reports its index and the database is
-- left in a known state that the previous statements describe.
--
-- Firebase is NOT replaced: `firebaseUid` only becomes nullable so an account
-- that signs up with email and password can exist without one. Every existing
-- row keeps its value and its unique index.

-- 1. A password account has no Firebase uid.
ALTER TABLE `users` MODIFY COLUMN `firebaseUid` VARCHAR(191) NULL;

-- 2. Credential columns. All nullable: an existing account has none of them.
ALTER TABLE `users` ADD COLUMN `passwordHash` VARCHAR(255) NULL;

-- 3. Social identities that can be attached to the same account later.
ALTER TABLE `users` ADD COLUMN `googleId` VARCHAR(191) NULL;
ALTER TABLE `users` ADD COLUMN `appleId` VARCHAR(191) NULL;

-- 4. Password reset. Only the SHA-256 of the token is stored, never the token.
ALTER TABLE `users` ADD COLUMN `resetToken` VARCHAR(191) NULL;
ALTER TABLE `users` ADD COLUMN `resetTokenExpiry` VARCHAR(40) NULL;

-- 5. Email verification timestamp (ISO-8601 string, like every other date here).
ALTER TABLE `users` ADD COLUMN `emailVerifiedAt` VARCHAR(40) NULL;

-- 6. Case-insensitive uniqueness of the login email. `email` itself stays as
--    the user typed it; `emailKey` is the normalized form and is what the
--    unique index covers. Existing rows are NULL here, and MySQL allows many
--    NULLs in a unique index, so the index can be created on a populated table
--    without inventing a value for rows that never had a login email.
ALTER TABLE `users` ADD COLUMN `emailKey` VARCHAR(191) NULL;

-- 7. One account per email address, enforced by the database and not only by
--    a SELECT before the INSERT (two simultaneous registrations).
CREATE UNIQUE INDEX `ux_users_email_key` ON `users` (`emailKey`);

-- 8. Social ids are looked up on sign-in.
CREATE INDEX `idx_users_google_id` ON `users` (`googleId`);
CREATE INDEX `idx_users_apple_id` ON `users` (`appleId`);

-- 9. Email verification codes. One row per issued code; the code itself is
--    stored only as an HMAC, so a database dump does not hand out codes.
CREATE TABLE IF NOT EXISTS `email_verifications` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `email` VARCHAR(191) NOT NULL,
  `codeHash` VARCHAR(191) NOT NULL,
  `purpose` VARCHAR(32) NOT NULL DEFAULT 'email_verify',
  `attempts` INT NOT NULL DEFAULT 0,
  `expiresAt` VARCHAR(40) NOT NULL,
  `consumedAt` VARCHAR(40) NULL,
  `createdAt` VARCHAR(40) NOT NULL,
  KEY `idx_email_verifications_user` (`userId`, `purpose`),
  KEY `idx_email_verifications_email` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 10. Every outbound mail attempt, so "the code was sent" is a fact in a table
--     and not a claim in a log line. No message body and no code is stored.
CREATE TABLE IF NOT EXISTS `mail_log` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NULL,
  `toEmail` VARCHAR(191) NOT NULL,
  `template` VARCHAR(64) NOT NULL,
  `locale` VARCHAR(8) NOT NULL,
  `subject` VARCHAR(255) NOT NULL,
  `status` VARCHAR(32) NOT NULL,
  `providerMessageId` VARCHAR(191) NULL,
  `error` TEXT NULL,
  `createdAt` VARCHAR(40) NOT NULL,
  KEY `idx_mail_log_created` (`createdAt`),
  KEY `idx_mail_log_user` (`userId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
