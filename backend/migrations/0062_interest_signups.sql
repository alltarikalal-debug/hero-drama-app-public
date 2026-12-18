-- Launch-page interest signups: an email or a phone number, one row per person.
-- contactKey is the normalised form used for de-duplication (lowercased email,
-- digits-only phone with a leading + when one was given); contact keeps what the
-- person actually typed. No IP is stored, only a salted hash for abuse review.
CREATE TABLE IF NOT EXISTS interest_signups (
  id          VARCHAR(40)  NOT NULL,
  kind        ENUM('email','phone') NOT NULL,
  contact     VARCHAR(190) NOT NULL,
  contactKey  VARCHAR(190) NOT NULL,
  sourcePage  VARCHAR(120) NULL,
  ipHash      CHAR(32)     NULL,
  createdAt   VARCHAR(32)  NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uniq_contact (contactKey),
  KEY idx_created (createdAt)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
