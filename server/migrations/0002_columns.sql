-- Columns added after the first release (the original code ran these as try/catch ALTERs).

ALTER TABLE reward_tasks ADD COLUMN active INTEGER DEFAULT 1;
ALTER TABLE series ADD COLUMN titleAr TEXT;
ALTER TABLE series ADD COLUMN titleEn TEXT;
ALTER TABLE series ADD COLUMN synopsisAr TEXT;
ALTER TABLE series ADD COLUMN synopsisEn TEXT;
ALTER TABLE series ADD COLUMN sourceLinks TEXT;
ALTER TABLE episodes ADD COLUMN qualityUrls TEXT;
ALTER TABLE episodes ADD COLUMN blurSegments TEXT;
ALTER TABLE image_ads ADD COLUMN repeatSeconds INTEGER NOT NULL DEFAULT 0;
ALTER TABLE sponsors ADD COLUMN body TEXT;
ALTER TABLE sponsors ADD COLUMN showInPlayer INTEGER NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN xp INTEGER DEFAULT 0;
ALTER TABLE users ADD COLUMN referralCode TEXT;
ALTER TABLE users ADD COLUMN referredBy TEXT;
ALTER TABLE users ADD COLUMN notificationsEnabled INTEGER DEFAULT 1;
ALTER TABLE users ADD COLUMN consentJson TEXT;
ALTER TABLE watch_time_daily ADD COLUMN paidCoins INTEGER DEFAULT 0;
ALTER TABLE caption_jobs ADD COLUMN targets TEXT;
ALTER TABLE orders ADD COLUMN periodEnd TEXT;
ALTER TABLE sponsors ADD COLUMN episodeNumber INTEGER;
ALTER TABLE sponsors ADD COLUMN atSeconds INTEGER DEFAULT 0;
ALTER TABLE sponsors ADD COLUMN position TEXT DEFAULT 'bottom-right';
