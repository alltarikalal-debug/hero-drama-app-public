-- Episode pricing, 19 December 2026.
--
-- Every episode in the catalogue carried isFree=1 and coinCost=0, set by the
-- importer across 80 series, so nothing was unlockable: the app had no paywall
-- and the coin economy had nothing to buy. This sets the price by position for
-- every series, live and held:
--
--   episodes 1 to 3    isFree 1, price 0    the free tier (and free_episodes_count)
--   episodes 4 to 10   isFree 0, price 45
--   episodes 11 and up isFree 0, price 60
--
-- It is a pure function of episodeNumber, so running it twice changes nothing
-- the second time. The earning side is untouched: no rate, no cap, no ladder.
--
-- After this runs, free_episodes_count is read from the server's in-memory
-- settings cache, so the process keeps the old number until a restart. With the
-- old number at 10, episodes 4 to 10 still serialise as free (isFreeEp is
-- "flag OR position <= count"), so the prices look half-applied until the
-- restart. The prices themselves are in the rows and are served at once for
-- every episode past the old count.
--
-- Undo: scripts/episode-pricing.js --dump writes every episode's previous
-- isFree and coinCost to a CSV before any of this runs, and --restore <file>
-- puts them back row by row. Run the dump on the box before this migration is
-- applied; a migration cannot write a file.

UPDATE episodes
   SET isFree = CASE WHEN episodeNumber <= 3 THEN 1 ELSE 0 END,
       coinCost = CASE WHEN episodeNumber <= 3 THEN 0
                       WHEN episodeNumber <= 10 THEN 45
                       ELSE 60 END;

-- The app's own free-tier number, so a build that reads the setting instead of
-- hero_json agrees with the flags. heroEffective.unlock.freeEpisodes was
-- already 3, which is why the app's free tier and these flags now say the same
-- thing. The web keeps its own number (web_preview_episodes = 1) on purpose.
UPDATE settings SET `value` = '3' WHERE `key` = 'free_episodes_count';
