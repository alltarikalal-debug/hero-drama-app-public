-- Daily counters for the launch page: one row per day, kind, page and series.
-- Counting by incrementing a row (never by appending an event) is what keeps the
-- table small enough that a bot cannot fill the disk with it.
CREATE TABLE IF NOT EXISTS site_events (
  day        CHAR(10)     NOT NULL,
  kind       ENUM('view','series_click') NOT NULL,
  page       VARCHAR(120) NOT NULL DEFAULT '',
  seriesSlug VARCHAR(190) NOT NULL DEFAULT '',
  n          INT UNSIGNED NOT NULL DEFAULT 0,
  updatedAt  VARCHAR(32)  NOT NULL,
  PRIMARY KEY (day, kind, page, seriesSlug),
  KEY idx_day_kind (day, kind)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
