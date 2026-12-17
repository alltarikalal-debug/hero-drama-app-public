-- WS3 — content & CMS.
--
-- Publication windows and SEO live on `series` as extra columns, so the
-- existing catalogue queries keep working untouched (a query that ignores them
-- still returns every row; the publish filter is added where a stream owns the
-- query, see src/features/content/publish.js).
--
-- One ALTER, one table rebuild: MySQL cannot roll back DDL, so the columns
-- land together or not at all.
ALTER TABLE `series`
  ADD COLUMN `isActive` TINYINT NOT NULL DEFAULT 1,
  ADD COLUMN `publishedAt` VARCHAR(40) NULL,
  ADD COLUMN `unpublishedAt` VARCHAR(40) NULL,
  ADD COLUMN `seoTitle` VARCHAR(255) NULL,
  ADD COLUMN `seoDescription` TEXT NULL,
  ADD COLUMN `seoKeywords` TEXT NULL,
  ADD COLUMN `seoImageUrl` TEXT NULL,
  ADD COLUMN `seoCanonical` VARCHAR(500) NULL,
  ADD COLUMN `seoNoindex` TINYINT NOT NULL DEFAULT 0;

-- CMS pages (privacy, terms, blog, about...). One row per (slug, locale), so a
-- page can exist in Arabic and English at the same time; GET /pages/:slug
-- picks the requested locale and falls back to the default one.
CREATE TABLE IF NOT EXISTS `pages` (
  `id` VARCHAR(64) PRIMARY KEY,
  `slug` VARCHAR(191) NOT NULL,
  `locale` VARCHAR(10) NOT NULL DEFAULT 'ar',
  `title` VARCHAR(255) NOT NULL,
  `body` LONGTEXT,
  `isActive` TINYINT NOT NULL DEFAULT 1,
  `sortOrder` INT NOT NULL DEFAULT 0,
  `seoTitle` VARCHAR(255) NULL,
  `seoDescription` TEXT NULL,
  `seoKeywords` TEXT NULL,
  `seoImageUrl` TEXT NULL,
  `seoCanonical` VARCHAR(500) NULL,
  `seoNoindex` TINYINT NOT NULL DEFAULT 0,
  `createdAt` VARCHAR(40) NULL,
  `updatedAt` VARCHAR(40) NULL,
  UNIQUE KEY `uq_pages_slug_locale` (`slug`, `locale`),
  KEY `ix_pages_active` (`isActive`, `sortOrder`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `faqs` (
  `id` VARCHAR(64) PRIMARY KEY,
  `locale` VARCHAR(10) NOT NULL DEFAULT 'ar',
  `question` TEXT NOT NULL,
  `answer` LONGTEXT NOT NULL,
  `isActive` TINYINT NOT NULL DEFAULT 1,
  `sortOrder` INT NOT NULL DEFAULT 0,
  `createdAt` VARCHAR(40) NULL,
  `updatedAt` VARCHAR(40) NULL,
  KEY `ix_faqs_locale` (`locale`, `isActive`, `sortOrder`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `footer_links` (
  `id` VARCHAR(64) PRIMARY KEY,
  `locale` VARCHAR(10) NOT NULL DEFAULT 'ar',
  `label` VARCHAR(255) NOT NULL,
  `url` VARCHAR(500) NOT NULL,
  `section` VARCHAR(60) NOT NULL DEFAULT 'site',
  `isActive` TINYINT NOT NULL DEFAULT 1,
  `sortOrder` INT NOT NULL DEFAULT 0,
  `createdAt` VARCHAR(40) NULL,
  `updatedAt` VARCHAR(40) NULL,
  KEY `ix_footer_locale` (`locale`, `isActive`, `sortOrder`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Translations for languages beyond Arabic and English. `titleAr`/`titleEn`
-- (and their synopsis twins) stay the source of truth: a row here only ADDS a
-- locale, and the resolver falls back to those columns when a row is missing.
CREATE TABLE IF NOT EXISTS `translations` (
  `id` VARCHAR(64) PRIMARY KEY,
  `entity` VARCHAR(40) NOT NULL,
  `entityId` VARCHAR(64) NOT NULL,
  `field` VARCHAR(40) NOT NULL,
  `locale` VARCHAR(10) NOT NULL,
  `value` LONGTEXT NOT NULL,
  `createdAt` VARCHAR(40) NULL,
  `updatedAt` VARCHAR(40) NULL,
  UNIQUE KEY `uq_translations_slot` (`entity`, `entityId`, `field`, `locale`),
  KEY `ix_translations_lookup` (`entity`, `entityId`, `locale`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `locales` (
  `code` VARCHAR(10) PRIMARY KEY,
  `name` VARCHAR(80) NOT NULL,
  `dir` VARCHAR(3) NOT NULL DEFAULT 'ltr',
  `isDefault` TINYINT NOT NULL DEFAULT 0,
  `isActive` TINYINT NOT NULL DEFAULT 1,
  `sortOrder` INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `countries` (
  `code` CHAR(2) PRIMARY KEY,
  `name` VARCHAR(120) NOT NULL,
  `nameAr` VARCHAR(120) NULL,
  `isActive` TINYINT NOT NULL DEFAULT 1,
  `sortOrder` INT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
