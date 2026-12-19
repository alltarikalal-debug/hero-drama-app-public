-- A poster taken from the series' own first episode, kept separate from the real
-- cover so a real one can replace it later without anyone guessing which is which.
ALTER TABLE series ADD COLUMN posterGeneratedUrl VARCHAR(500) NULL AFTER coverImageUrl;
ALTER TABLE series ADD COLUMN posterIsGenerated TINYINT(1) NOT NULL DEFAULT 0 AFTER posterGeneratedUrl;
