-- MySQL baseline schema of the HERO DRAMA backend (WS0).
-- Generated from a real dump of the SQLite schema that src/db.js produces,
-- so it includes the tables that db.js rebuilds at boot (caption_tracks,
-- wheel_spins, watch_progress) and every column it adds imperatively.
-- TEXT primary keys became VARCHAR(64): MySQL cannot index TEXT without a
-- prefix length, and every id here is a short string, never a document.
-- Literal DEFAULTs on TEXT columns were dropped (MySQL rejects them).
-- utf8mb4 everywhere: Arabic titles, synopses and names are the norm here.

CREATE TABLE IF NOT EXISTS `ad_rewards` (
  `userId` VARCHAR(64) NOT NULL,
  `claimDate` VARCHAR(32) NOT NULL,
  `count` BIGINT DEFAULT 0,
  PRIMARY KEY (`userId`, `claimDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `arena_house_members` (
  `userId` VARCHAR(64) PRIMARY KEY,
  `houseId` TEXT NOT NULL,
  `joinedAt` TEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `arena_ladder_rounds` (
  `userId` VARCHAR(64) NOT NULL,
  `roundKey` VARCHAR(191) NOT NULL,
  `factor` DOUBLE NOT NULL,
  `outcome` TEXT,
  `ladderPoints` BIGINT DEFAULT 0,
  `settledAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `roundKey`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `arena_matches` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `roundKey` VARCHAR(191) NOT NULL,
  `opponentId` VARCHAR(191) NOT NULL,
  `pace` DOUBLE DEFAULT 0,
  `finalPower` BIGINT DEFAULT 0,
  `issueDay` TEXT NOT NULL,
  `baseCredited` BIGINT DEFAULT 0,
  `baseFinished` BIGINT DEFAULT 0,
  `issuedAt` TEXT NOT NULL,
  `settledSourceId` TEXT,
  `settledAt` TEXT,
  UNIQUE KEY (`userId`, `roundKey`, `opponentId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `arena_settlements` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `sourceId` VARCHAR(191) NOT NULL,
  `roundKey` VARCHAR(191) NOT NULL,
  `outcome` TEXT NOT NULL,
  `countedViews` BIGINT DEFAULT 0,
  `points` BIGINT DEFAULT 0,
  `factor` DOUBLE DEFAULT 1,
  `ladderPoints` BIGINT DEFAULT 0,
  `coins` BIGINT DEFAULT 0,
  `opponentId` VARCHAR(191),
  `charId` TEXT,
  `mode` TEXT,
  `createdAt` VARCHAR(32) NOT NULL,
  UNIQUE KEY (`userId`, `sourceId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `arena_social_settlements` (
  `userId` VARCHAR(64) NOT NULL,
  `roundKey` VARCHAR(191) NOT NULL,
  `sourceId` VARCHAR(191),
  `xp` BIGINT DEFAULT 0,
  `settledAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `roundKey`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `broadcasts` (
  `id` VARCHAR(64) PRIMARY KEY,
  `title` VARCHAR(255) NOT NULL,
  `body` TEXT,
  `type` VARCHAR(191) DEFAULT 'system',
  `sentCount` BIGINT DEFAULT 0,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `caption_jobs` (
  `id` VARCHAR(64) PRIMARY KEY,
  `episodeId` VARCHAR(64) NOT NULL,
  `status` VARCHAR(16) NOT NULL DEFAULT 'queued',
  `step` VARCHAR(16),
  `error` TEXT,
  `targets` TEXT,
  `createdAt` VARCHAR(32) NOT NULL,
  `finishedAt` TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `caption_tracks` (
  `id` VARCHAR(64) PRIMARY KEY,
  `episodeId` VARCHAR(64) NOT NULL,
  `lang` VARCHAR(16) NOT NULL,
  `source` VARCHAR(16) NOT NULL DEFAULT 'asr',
  `status` VARCHAR(16) NOT NULL DEFAULT 'queued',
  `vtt` TEXT,
  `label` VARCHAR(191),
  `bytes` BIGINT DEFAULT 0,
  `cueCount` BIGINT DEFAULT 0,
  `firstMs` BIGINT,
  `lastMs` BIGINT,
  `durationMs` BIGINT,
  `isLive` BIGINT NOT NULL DEFAULT 1,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `cast_members` (
  `id` VARCHAR(64) PRIMARY KEY,
  `seriesId` VARCHAR(64) NOT NULL,
  `personId` VARCHAR(64) NOT NULL,
  `characterName` TEXT,
  `sortOrder` BIGINT DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `checkins` (
  `userId` VARCHAR(64) NOT NULL,
  `claimDate` VARCHAR(32) NOT NULL,
  `dayIndex` BIGINT NOT NULL,
  `coins` BIGINT NOT NULL,
  `createdAt` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`userId`, `claimDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `chest_claims` (
  `userId` VARCHAR(64) NOT NULL,
  `chestDate` VARCHAR(32) NOT NULL,
  `threshold` BIGINT NOT NULL,
  `coins` BIGINT NOT NULL,
  `claimedAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `chestDate`, `threshold`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `coin_transactions` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `amount` BIGINT NOT NULL,
  `type` VARCHAR(191) NOT NULL,
  `refId` VARCHAR(64),
  `balanceAfter` BIGINT,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `episode_dubs` (
  `id` VARCHAR(64) PRIMARY KEY,
  `episodeId` VARCHAR(64) NOT NULL,
  `lang` VARCHAR(16) NOT NULL,
  `videoUrl` TEXT NOT NULL,
  UNIQUE KEY (`episodeId`, `lang`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `episode_progress` (
  `userId` VARCHAR(64) NOT NULL,
  `episodeId` VARCHAR(64) NOT NULL,
  `seriesId` VARCHAR(64) NOT NULL,
  `episodeNumber` BIGINT DEFAULT 1,
  `positionSeconds` BIGINT DEFAULT 0,
  `durationSeconds` BIGINT DEFAULT 0,
  `completed` BIGINT DEFAULT 0,
  `updatedAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `episodeId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `episode_unlocks` (
  `userId` VARCHAR(64) NOT NULL,
  `episodeId` VARCHAR(64) NOT NULL,
  `createdAt` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`userId`, `episodeId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `episodes` (
  `id` VARCHAR(64) PRIMARY KEY,
  `seriesId` VARCHAR(64) NOT NULL,
  `seasonId` TEXT,
  `seasonNumber` BIGINT DEFAULT 1,
  `episodeNumber` BIGINT NOT NULL,
  `title` VARCHAR(255),
  `description` TEXT,
  `videoUrl` TEXT,
  `thumbnailUrl` TEXT,
  `durationSeconds` BIGINT,
  `isFree` BIGINT DEFAULT 1,
  `coinCost` BIGINT DEFAULT 0,
  `isVipOnly` BIGINT DEFAULT 0,
  `publishedAt` TEXT,
  `viewCount` BIGINT DEFAULT 0,
  `sortOrder` BIGINT DEFAULT 0,
  `qualityUrls` TEXT,
  `blurSegments` TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `events` (
  `id` VARCHAR(64) PRIMARY KEY,
  `name` VARCHAR(255) NOT NULL,
  `multiplier` DOUBLE DEFAULT 1,
  `startsAt` TEXT,
  `endsAt` TEXT,
  `active` BIGINT DEFAULT 1,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `genres` (
  `id` VARCHAR(64) PRIMARY KEY,
  `slug` VARCHAR(191) UNIQUE NOT NULL,
  `name` VARCHAR(255) NOT NULL,
  `description` TEXT,
  `iconUrl` TEXT,
  `colorHex` TEXT,
  `sortOrder` BIGINT DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `home_section_items` (
  `sectionId` VARCHAR(64) NOT NULL,
  `seriesId` VARCHAR(64) NOT NULL,
  `sortOrder` BIGINT DEFAULT 0,
  PRIMARY KEY (`sectionId`, `seriesId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `home_sections` (
  `id` VARCHAR(64) PRIMARY KEY,
  `slug` VARCHAR(191) UNIQUE NOT NULL,
  `title` VARCHAR(255) NOT NULL,
  `subtitle` TEXT,
  `sectionType` TEXT NOT NULL,
  `sortOrder` BIGINT DEFAULT 0,
  `locale` VARCHAR(16) DEFAULT 'en'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `image_ads` (
  `id` VARCHAR(64) PRIMARY KEY,
  `title` VARCHAR(255) NOT NULL,
  `imageUrl` TEXT,
  `linkUrl` TEXT,
  `skipSeconds` BIGINT NOT NULL DEFAULT 15,
  `placement` TEXT NOT NULL,
  `everyN` BIGINT NOT NULL DEFAULT 1,
  `maxPerDay` BIGINT NOT NULL DEFAULT 3,
  `sortOrder` BIGINT DEFAULT 0,
  `active` BIGINT NOT NULL DEFAULT 1,
  `createdAt` VARCHAR(32),
  `repeatSeconds` BIGINT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `lantern_claims` (
  `userId` VARCHAR(64) NOT NULL,
  `claimDate` VARCHAR(32) NOT NULL,
  `slot` BIGINT NOT NULL,
  `createdAt` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`userId`, `claimDate`, `slot`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `meta` (
  `key` VARCHAR(191) PRIMARY KEY,
  `value` LONGTEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `mission_claims` (
  `userId` VARCHAR(64) NOT NULL,
  `slug` VARCHAR(191) NOT NULL,
  `claimDate` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`userId`, `slug`, `claimDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `missions` (
  `slug` VARCHAR(191) PRIMARY KEY,
  `title` VARCHAR(255) NOT NULL,
  `description` TEXT,
  `metric` VARCHAR(16) NOT NULL,
  `target` BIGINT DEFAULT 1,
  `coins` BIGINT DEFAULT 0,
  `sortOrder` BIGINT DEFAULT 0,
  `active` BIGINT DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `notifications` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `type` VARCHAR(191) NOT NULL,
  `title` VARCHAR(255) NOT NULL,
  `body` TEXT,
  `imageUrl` TEXT,
  `payload` TEXT,
  `readAt` TEXT,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `orders` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `provider` VARCHAR(16) NOT NULL DEFAULT 'revenuecat',
  `productId` TEXT NOT NULL,
  `kind` VARCHAR(16) NOT NULL DEFAULT 'vip',
  `amountCents` BIGINT DEFAULT 0,
  `currency` VARCHAR(16) DEFAULT 'USD',
  `status` VARCHAR(16) NOT NULL DEFAULT 'paid',
  `revenueCatTransactionId` VARCHAR(191) UNIQUE,
  `periodEnd` TEXT,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `persons` (
  `id` VARCHAR(64) PRIMARY KEY,
  `slug` VARCHAR(191) UNIQUE NOT NULL,
  `name` VARCHAR(255) NOT NULL,
  `gender` TEXT,
  `imageUrl` TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `push_log` (
  `id` VARCHAR(64) PRIMARY KEY,
  `title` VARCHAR(255),
  `body` TEXT,
  `deepLink` TEXT,
  `imageUrl` TEXT,
  `inboxCount` BIGINT,
  `pushSent` BIGINT,
  `detail` TEXT,
  `createdAt` VARCHAR(32)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `refresh_tokens` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `tokenHash` VARCHAR(191) NOT NULL,
  `expiresAt` TEXT NOT NULL,
  `revoked` BIGINT DEFAULT 0,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `reward_task_evidence` (
  `userId` VARCHAR(64) NOT NULL,
  `slug` VARCHAR(191) NOT NULL,
  `createdAt` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`userId`, `slug`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `reward_tasks` (
  `slug` VARCHAR(191) PRIMARY KEY,
  `title` VARCHAR(255) NOT NULL,
  `description` TEXT,
  `coins` BIGINT DEFAULT 0,
  `actionType` TEXT,
  `sortOrder` BIGINT DEFAULT 0,
  `target` BIGINT DEFAULT 1,
  `active` BIGINT DEFAULT 1
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `scheduled_push` (
  `id` VARCHAR(64) PRIMARY KEY,
  `title` VARCHAR(255) NOT NULL,
  `body` TEXT NOT NULL,
  `deepLink` TEXT,
  `imageUrl` TEXT,
  `sendAt` TEXT NOT NULL,
  `status` VARCHAR(16) NOT NULL DEFAULT 'pending',
  `detail` TEXT,
  `createdAt` VARCHAR(32)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `seasons` (
  `id` VARCHAR(64) PRIMARY KEY,
  `seriesId` VARCHAR(64) NOT NULL,
  `seasonNumber` BIGINT DEFAULT 1,
  `title` VARCHAR(255),
  `episodeCount` BIGINT DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `series` (
  `id` VARCHAR(64) PRIMARY KEY,
  `slug` VARCHAR(191) UNIQUE NOT NULL,
  `title` VARCHAR(255) NOT NULL,
  `synopsis` TEXT,
  `tagline` TEXT,
  `coverImageUrl` TEXT,
  `heroImageUrl` TEXT,
  `trailerUrl` TEXT,
  `gradientStart` TEXT,
  `gradientEnd` TEXT,
  `genreId` VARCHAR(64),
  `releaseYear` BIGINT,
  `totalEpisodes` BIGINT DEFAULT 0,
  `totalSeasons` BIGINT DEFAULT 1,
  `language` TEXT,
  `dubLanguages` TEXT,
  `isVipOnly` BIGINT DEFAULT 0,
  `isExclusive` BIGINT DEFAULT 0,
  `isNew` BIGINT DEFAULT 0,
  `isHot` BIGINT DEFAULT 0,
  `isCompleted` BIGINT DEFAULT 1,
  `isDubbed` BIGINT DEFAULT 0,
  `viewCount` BIGINT DEFAULT 0,
  `likeCount` BIGINT DEFAULT 0,
  `ratingAvg` DOUBLE DEFAULT 0,
  `ratingCount` BIGINT DEFAULT 0,
  `rankScore` BIGINT DEFAULT 0,
  `isFeatured` BIGINT DEFAULT 0,
  `sortOrder` BIGINT DEFAULT 0,
  `tags` TEXT,
  `createdAt` VARCHAR(32),
  `titleAr` TEXT,
  `titleZh` TEXT,
  `synopsisZh` TEXT,
  `titleEn` TEXT,
  `synopsisAr` TEXT,
  `synopsisEn` TEXT,
  `sourceLinks` TEXT,
  `releaseYearDefaulted` BIGINT DEFAULT 0,
  `srtSubtitleCount` BIGINT DEFAULT 0,
  `country` TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `series_comments` (
  `id` VARCHAR(64) PRIMARY KEY,
  `seriesId` VARCHAR(64) NOT NULL,
  `userId` VARCHAR(64) NOT NULL,
  `body` TEXT NOT NULL,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `series_ratings` (
  `userId` VARCHAR(64) NOT NULL,
  `seriesId` VARCHAR(64) NOT NULL,
  `stars` BIGINT NOT NULL,
  `updatedAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `seriesId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `settings` (
  `key` VARCHAR(191) PRIMARY KEY,
  `value` LONGTEXT NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `share_events` (
  `userId` VARCHAR(64) NOT NULL,
  `seriesId` VARCHAR(64) NOT NULL,
  `eventDate` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`userId`, `seriesId`, `eventDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `sponsors` (
  `id` VARCHAR(64) PRIMARY KEY,
  `name` VARCHAR(255) NOT NULL,
  `logoUrl` TEXT,
  `linkUrl` TEXT,
  `area` VARCHAR(16) NOT NULL DEFAULT 'both',
  `seriesId` VARCHAR(64),
  `sortOrder` BIGINT DEFAULT 0,
  `active` BIGINT NOT NULL DEFAULT 1,
  `createdAt` VARCHAR(32),
  `body` TEXT,
  `episodeNumber` BIGINT,
  `atSeconds` BIGINT DEFAULT 0,
  `position` VARCHAR(16) DEFAULT 'bottom-right',
  `showInPlayer` BIGINT NOT NULL DEFAULT 0
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `thief_log` (
  `id` VARCHAR(64) PRIMARY KEY,
  `userId` VARCHAR(64) NOT NULL,
  `dayKey` TEXT NOT NULL,
  `outcome` TEXT NOT NULL,
  `coins` BIGINT DEFAULT 0,
  `refund` BIGINT DEFAULT 0,
  `balanceAfter` BIGINT DEFAULT 0,
  `createdAt` VARCHAR(32) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `thief_state` (
  `userId` VARCHAR(64) PRIMARY KEY,
  `dayKey` TEXT,
  `state` TEXT,
  `windowStartMs` BIGINT DEFAULT 0,
  `baseCount` BIGINT DEFAULT 0,
  `seenCount` BIGINT DEFAULT 0,
  `amount` BIGINT DEFAULT 0,
  `strikeBase` BIGINT DEFAULT 0,
  `visits` BIGINT DEFAULT 0,
  `stolenTotal` BIGINT DEFAULT 0,
  `refundCoins` BIGINT DEFAULT 0,
  `refundDay` TEXT,
  `firstOpenMs` BIGINT DEFAULT 0,
  `lastOpenMs` BIGINT DEFAULT 0,
  `updatedAt` TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `user_daily_events` (
  `userId` VARCHAR(64) NOT NULL,
  `eventDate` VARCHAR(32) NOT NULL,
  `metric` VARCHAR(16) NOT NULL,
  `count` BIGINT DEFAULT 0,
  PRIMARY KEY (`userId`, `eventDate`, `metric`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `user_devices` (
  `userId` VARCHAR(64) NOT NULL,
  `deviceId` VARCHAR(191) NOT NULL,
  `platform` VARCHAR(16),
  `appVersion` TEXT,
  `locale` VARCHAR(16),
  `lastSeenAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `deviceId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `user_reward_tasks` (
  `userId` VARCHAR(64) NOT NULL,
  `slug` VARCHAR(191) NOT NULL,
  `completedAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `slug`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `user_series` (
  `userId` VARCHAR(64) NOT NULL,
  `seriesId` VARCHAR(64) NOT NULL,
  `liked` BIGINT DEFAULT 0,
  `favorite` BIGINT DEFAULT 0,
  `following` BIGINT DEFAULT 0,
  PRIMARY KEY (`userId`, `seriesId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `users` (
  `id` VARCHAR(64) PRIMARY KEY,
  `firebaseUid` VARCHAR(191) UNIQUE NOT NULL,
  `email` VARCHAR(191),
  `name` VARCHAR(255),
  `image` TEXT,
  `deviceId` VARCHAR(191),
  `isGuest` BIGINT DEFAULT 1,
  `isPro` BIGINT DEFAULT 0,
  `coinBalance` BIGINT DEFAULT 0,
  `autoplayNext` BIGINT DEFAULT 1,
  `videoQuality` VARCHAR(16) DEFAULT 'auto',
  `subscriptionExpirationDate` TEXT,
  `platform` VARCHAR(16),
  `appVersion` TEXT,
  `locale` VARCHAR(16),
  `createdAt` VARCHAR(32) NOT NULL,
  `updatedAt` TEXT NOT NULL,
  `linkedAt` TEXT,
  `xp` BIGINT DEFAULT 0,
  `referralCode` VARCHAR(191),
  `referredBy` VARCHAR(191),
  `notificationsEnabled` BIGINT DEFAULT 1,
  `consentJson` TEXT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `watch_events` (
  `userId` VARCHAR(64) NOT NULL,
  `episodeId` VARCHAR(64) NOT NULL,
  `eventDate` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`userId`, `episodeId`, `eventDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `watch_history` (
  `userId` VARCHAR(64) NOT NULL,
  `seriesId` VARCHAR(64) NOT NULL,
  `episodeId` VARCHAR(64),
  `episodeNumber` BIGINT DEFAULT 1,
  `positionSeconds` BIGINT DEFAULT 0,
  `durationSeconds` BIGINT DEFAULT 0,
  `completed` BIGINT DEFAULT 0,
  `watchedAt` TEXT NOT NULL,
  PRIMARY KEY (`userId`, `seriesId`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `watch_progress` (
  `userId` VARCHAR(64) NOT NULL,
  `episodeId` VARCHAR(64) NOT NULL,
  `eventDate` VARCHAR(32) NOT NULL,
  `maxPosition` BIGINT DEFAULT 0,
  `anchorMs` BIGINT DEFAULT 0,
  `lastReportMs` BIGINT DEFAULT 0,
  `creditedSeconds` BIGINT DEFAULT 0,
  PRIMARY KEY (`userId`, `episodeId`, `eventDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `watch_time_daily` (
  `userId` VARCHAR(64) NOT NULL,
  `watchDate` VARCHAR(32) NOT NULL,
  `seconds` BIGINT DEFAULT 0,
  `blocksClaimed` BIGINT DEFAULT 0,
  `paidCoins` BIGINT DEFAULT 0,
  PRIMARY KEY (`userId`, `watchDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `wheel_spins` (
  `userId` VARCHAR(64) NOT NULL,
  `spinDate` VARCHAR(32) NOT NULL,
  `freeUsed` BIGINT DEFAULT 0,
  `totalSpins` BIGINT DEFAULT 0,
  `paidUsed` BIGINT DEFAULT 0,
  `pendingCoins` BIGINT DEFAULT 0,
  PRIMARY KEY (`userId`, `spinDate`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX `idx_arena_matches_user_round` ON `arena_matches` (`userId`, `roundKey`);
CREATE INDEX `idx_arena_settlements_user` ON `arena_settlements` (`userId`, `createdAt`);
CREATE INDEX `idx_caption_tracks_ep` ON `caption_tracks` (`episodeId`, `lang`);
CREATE INDEX `idx_series_comments` ON `series_comments` (`seriesId`, `createdAt`);
CREATE INDEX `idx_thief_log_user` ON `thief_log` (`userId`, `createdAt`);
CREATE INDEX `idx_users_referral_code` ON `users` (`referralCode`);
