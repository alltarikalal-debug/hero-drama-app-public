-- Operations: one row per "import this series now" request from the dashboard.
--
-- The dashboard never executes anything. It writes a row here; the importer
-- (scripts/watch-import.js, through scripts/import-queue.cjs) claims the row
-- before its normal sweep and writes the outcome back. That keeps importing in
-- the one script that owns it, and it leaves a record of who asked for what and
-- what actually happened - which is the whole point of the screen.
--
-- Status is the request's life, not the series': queued -> running -> done,
-- refused (the importer said no, with the reason) or failed (it threw). A
-- series may have only one queued or running request at a time; that is
-- enforced by the INSERT in src/features/ops/routes.js, not by an index,
-- because MySQL has no partial index.
CREATE TABLE IF NOT EXISTS `ops_import_requests` (
  `id` VARCHAR(64) NOT NULL,
  `seriesSlug` VARCHAR(191) NOT NULL,
  `status` ENUM('queued','running','done','refused','failed') NOT NULL DEFAULT 'queued',
  `requestedBy` VARCHAR(191) NOT NULL,
  `requestedAt` VARCHAR(32) NOT NULL,
  `startedAt` VARCHAR(32) NULL,
  `finishedAt` VARCHAR(32) NULL,
  `attempt` INT NOT NULL DEFAULT 0,
  `result` TEXT NULL,
  PRIMARY KEY (`id`),
  KEY `ops_import_series` (`seriesSlug`,`status`),
  KEY `ops_import_requested` (`requestedAt`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
