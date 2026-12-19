-- A shelf says its own name, in both languages.
--
-- The home feed's text lived in code. routes.js built the computed For You
-- section with the literal 'For You' / 'Picked from your taste', and seed.js
-- wrote the same English pair for every shelf it created, so a Chinese viewer
-- read an English shelf title over a Chinese screen and every shelf added later
-- would repeat it. A string in code cannot be translated.
--
-- The row now carries both languages in the shape genres and series already use
-- (name / nameZh, title / titleZh), and the home handler picks by ?locale= with
-- an English fallback. These updates give an existing database the Chinese it
-- was missing; seed.js writes both for a fresh one.
--
-- Plain DDL, no IF NOT EXISTS: MySQL 8 has no ADD COLUMN IF NOT EXISTS, and the
-- runner records each file in schema_migrations and applies it once, so the
-- guard was never what made a re-run safe.
ALTER TABLE `home_sections`
  ADD COLUMN `titleZh` VARCHAR(255) NULL,
  ADD COLUMN `subtitleZh` VARCHAR(255) NULL;

-- The computed For You shelf must have a row of its own to read its text from.
-- IGNORE keeps this safe on a database that already has it (the id is fixed).
INSERT IGNORE INTO `home_sections` (id, slug, title, subtitle, titleZh, subtitleZh, sectionType, sortOrder, locale)
VALUES ('sec-foryou', 'for-you', 'For You', 'Picked from your taste', '为你推荐', '按你的口味挑的', 'for_you', 2, 'en');

UPDATE `home_sections` SET `titleZh` = '为你推荐', `subtitleZh` = '按你的口味挑的' WHERE `sectionType` = 'for_you';
UPDATE `home_sections` SET `titleZh` = '精选推荐', `subtitleZh` = '为你挑的好剧' WHERE `slug` = 'featured-hero';
UPDATE `home_sections` SET `titleZh` = '正在热播', `subtitleZh` = '大家都在看' WHERE `slug` = 'trending-now';
UPDATE `home_sections` SET `titleZh` = '排行榜', `subtitleZh` = '观众票选' WHERE `slug` = 'top-ranking';
UPDATE `home_sections` SET `titleZh` = '最新上线', `subtitleZh` = '本周新剧' WHERE `slug` = 'new-releases';
UPDATE `home_sections` SET `titleZh` = '当下最火' WHERE `slug` = 'hot-grid';
UPDATE `home_sections` SET `titleZh` = '全部短剧', `subtitleZh` = '浏览全部片库' WHERE `slug` = 'all-dramas';
UPDATE `home_sections` SET `titleZh` = '按类型浏览' WHERE `slug` = 'browse-genres';
