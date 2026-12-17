-- WS2: the media library on R2 (migration 0020_media.sql)
--
-- One row per file. The original filename is stored exactly as uploaded
-- (`fileName`), the bucket key is stored separately and in full
-- (`storagePath`) — the key IS the path, so "posters/My Poster #1.png" keeps its
-- spaces, its "#" and its extension. Nothing here renames, slugs or suffixes.
--
-- MySQL cannot put a UNIQUE index on a 1024-char utf8mb4 column (3072-byte key
-- limit), so the uniqueness of a key is enforced on `storagePathHash`
-- (sha256 of the key, hex) together with the provider. That is also the index
-- the duplicate check uses, so the check and the constraint are the same thing.

CREATE TABLE IF NOT EXISTS `media_assets` (
  `id` VARCHAR(64) NOT NULL,
  `provider` VARCHAR(16) NOT NULL DEFAULT 'r2',
  `storagePath` VARCHAR(1024) NOT NULL,
  `storagePathHash` CHAR(64) NOT NULL,
  `fileName` VARCHAR(255) NOT NULL,
  `dir` VARCHAR(512) NOT NULL DEFAULT '',
  `mime` VARCHAR(160) NOT NULL DEFAULT 'application/octet-stream',
  `kind` VARCHAR(16) NOT NULL DEFAULT 'other',
  `sizeBytes` BIGINT NOT NULL DEFAULT 0,
  `width` INT NULL,
  `height` INT NULL,
  `checksum` CHAR(64) NULL,
  `imageVariants` JSON NULL,
  `blurHash` VARCHAR(200) NULL,
  `optimizedAt` VARCHAR(40) NULL,
  `optimizeError` VARCHAR(500) NULL,
  `uploadedBy` VARCHAR(191) NULL,
  `origin` VARCHAR(32) NOT NULL DEFAULT 'upload',
  `createdAt` VARCHAR(40) NOT NULL,
  `updatedAt` VARCHAR(40) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `media_assets_key` (`provider`, `storagePathHash`),
  KEY `media_assets_created` (`createdAt`),
  KEY `media_assets_kind` (`kind`),
  KEY `media_assets_name` (`fileName`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Every destructive or moving operation leaves a row: who did it, to what, and
-- what happened. A media library without this is a library where a deleted
-- poster cannot be explained three weeks later.
CREATE TABLE IF NOT EXISTS `media_audit` (
  `id` BIGINT NOT NULL AUTO_INCREMENT,
  `action` VARCHAR(32) NOT NULL,
  `assetId` VARCHAR(64) NULL,
  `storagePath` VARCHAR(1024) NULL,
  `provider` VARCHAR(16) NULL,
  `detail` TEXT NULL,
  `actor` VARCHAR(191) NULL,
  `createdAt` VARCHAR(40) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `media_audit_created` (`createdAt`),
  KEY `media_audit_asset` (`assetId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
