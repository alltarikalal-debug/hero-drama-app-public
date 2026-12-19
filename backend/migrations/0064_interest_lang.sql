-- Which page language the signup came from (zh or en), so the list can be split later.
ALTER TABLE interest_signups ADD COLUMN lang VARCHAR(8) NULL AFTER sourcePage;
