-- WS1: staff accounts, roles, sessions, recovery codes and the audit trail.
--
-- Replaces the single shared X-Admin-Token with real people: every row in
-- `staff` is one human who can sign in to the dashboard, and `role` is what
-- they may do (owner manages staff, admin and editor work the dashboard).
--
-- Nothing here reuses a name from the old system: this is a rebuild, not a
-- rename of another product's tables.
CREATE TABLE IF NOT EXISTS `staff` (
  `id` VARCHAR(64) PRIMARY KEY,
  `email` VARCHAR(191) NOT NULL,
  `name` VARCHAR(255) NOT NULL,
  `passwordHash` VARCHAR(255) NOT NULL,
  `role` VARCHAR(16) NOT NULL DEFAULT 'editor',
  `totpSecret` VARCHAR(64) NULL,
  `totpPendingSecret` VARCHAR(64) NULL,
  `totpConfirmedAt` VARCHAR(40) NULL,
  `lastLoginAt` VARCHAR(40) NULL,
  `disabledAt` VARCHAR(40) NULL,
  `createdAt` VARCHAR(40) NOT NULL,
  `updatedAt` VARCHAR(40) NOT NULL,
  UNIQUE KEY `uniq_staff_email` (`email`),
  KEY `idx_staff_role` (`role`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- One row per signed-in browser. The token itself is never stored: only its
-- SHA-256, so a database copy cannot be replayed as a dashboard login.
CREATE TABLE IF NOT EXISTS `staff_sessions` (
  `id` VARCHAR(64) PRIMARY KEY,
  `staffId` VARCHAR(64) NOT NULL,
  `tokenHash` CHAR(64) NOT NULL,
  `createdAt` VARCHAR(40) NOT NULL,
  `expiresAt` VARCHAR(40) NOT NULL,
  `lastSeenAt` VARCHAR(40) NULL,
  `revokedAt` VARCHAR(40) NULL,
  `ip` VARCHAR(64) NULL,
  `userAgent` VARCHAR(255) NULL,
  UNIQUE KEY `uniq_staff_session_token` (`tokenHash`),
  KEY `idx_staff_session_staff` (`staffId`),
  KEY `idx_staff_session_expiry` (`expiresAt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- Ten single-use recovery codes per staff member, shown once at enrolment and
-- stored only as SHA-256. A lost phone must not mean a locked-out dashboard.
CREATE TABLE IF NOT EXISTS `staff_recovery_codes` (
  `id` VARCHAR(64) PRIMARY KEY,
  `staffId` VARCHAR(64) NOT NULL,
  `codeHash` CHAR(64) NOT NULL,
  `usedAt` VARCHAR(40) NULL,
  `createdAt` VARCHAR(40) NOT NULL,
  UNIQUE KEY `uniq_staff_recovery_hash` (`codeHash`),
  KEY `idx_staff_recovery_staff` (`staffId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
-- Who did what. staffId is NULL only for the retired shared token, which has no
-- person behind it; actorLabel then says so. Append-only by convention: no code
-- path updates or deletes a row here.
CREATE TABLE IF NOT EXISTS `staff_audit` (
  `id` VARCHAR(64) PRIMARY KEY,
  `staffId` VARCHAR(64) NULL,
  `actorLabel` VARCHAR(191) NULL,
  `action` VARCHAR(64) NOT NULL,
  `targetType` VARCHAR(32) NULL,
  `targetId` VARCHAR(191) NULL,
  `result` VARCHAR(16) NOT NULL,
  `ip` VARCHAR(64) NULL,
  `userAgent` VARCHAR(255) NULL,
  `meta` TEXT NULL,
  `createdAt` VARCHAR(40) NOT NULL,
  KEY `idx_staff_audit_created` (`createdAt`),
  KEY `idx_staff_audit_staff` (`staffId`),
  KEY `idx_staff_audit_action` (`action`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
