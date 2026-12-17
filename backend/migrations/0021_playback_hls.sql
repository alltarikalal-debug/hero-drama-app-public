-- Playback workstream: transcode queue + published HLS records.
-- MySQL 8 / InnoDB (the line of record). The SQLite dev database creates the
-- same two tables at boot from src/features/playback/hls/jobs.js (ensureSchema),
-- so this file is the migration for the real database only.
-- Renumber on merge if the foundation owner has taken 0021 by then.

CREATE TABLE IF NOT EXISTS transcode_jobs (
  id            VARCHAR(40)  NOT NULL PRIMARY KEY,
  episodeId     VARCHAR(64)  NOT NULL,
  status        VARCHAR(16)  NOT NULL,              -- queued | running | done | failed | canceled
  attempts      INT          NOT NULL DEFAULT 0,
  maxAttempts   INT          NOT NULL DEFAULT 3,
  progress      DOUBLE       NOT NULL DEFAULT 0,    -- 0..1, written from ffmpeg's own progress
  stage         VARCHAR(32)  NULL,                  -- download | transcode | upload | done | retry_wait
  error         TEXT         NULL,
  sourceUrl     TEXT         NULL,                  -- what the episode row pointed at
  sourceKey     VARCHAR(512) NOT NULL,              -- object key of the untouched original
  sourceHash    CHAR(64)     NULL,                  -- sha256 of the original, names the output prefix
  outputPrefix  VARCHAR(512) NULL,
  ladder        TEXT         NULL,                  -- json: the rungs that were built
  nextRunAt     BIGINT       NOT NULL DEFAULT 0,    -- epoch ms; retry backoff lands here
  leaseUntil    BIGINT       NULL,                  -- epoch ms; a dead worker's lease expires
  workerId      VARCHAR(64)  NULL,
  createdAt     VARCHAR(32)  NOT NULL,
  updatedAt     VARCHAR(32)  NOT NULL,
  startedAt     VARCHAR(32)  NULL,
  finishedAt    VARCHAR(32)  NULL,
  KEY idx_transcode_jobs_status (status, nextRunAt),
  KEY idx_transcode_jobs_episode (episodeId, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- One row per episode: the ONLY thing playback reads. It is written after every
-- segment is uploaded, so a half-finished transcode is never visible, and its
-- absence is what makes the endpoint fall back to the original MP4.
CREATE TABLE IF NOT EXISTS episode_hls (
  episodeId       VARCHAR(64)  NOT NULL PRIMARY KEY,
  manifestKey     VARCHAR(512) NOT NULL,            -- storage key of master.m3u8
  prefix          VARCHAR(512) NOT NULL,
  sourceKey       VARCHAR(512) NOT NULL,
  sourceHash      CHAR(64)     NOT NULL,
  ladder          TEXT         NOT NULL,            -- json
  durationSeconds DOUBLE       NULL,
  renditions      INT          NULL,
  totalBytes      BIGINT       NULL,
  createdAt       VARCHAR(32)  NOT NULL,
  updatedAt       VARCHAR(32)  NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
