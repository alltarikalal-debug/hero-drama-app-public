-- Chinese genre names for the zh site. Additive: the English `name` stays the
-- name, this is the label the Chinese page shows when it exists.
-- Plain DDL: MySQL 8 rejects ADD COLUMN IF NOT EXISTS (MariaDB syntax), and the
-- runner applies each file once anyway (see 0060 for the failure this caused).
ALTER TABLE genres ADD COLUMN genreNameZh VARCHAR(64) NULL;
UPDATE genres SET genreNameZh = '霸总' WHERE slug = 'ceo';
UPDATE genres SET genreNameZh = '爱情' WHERE slug = 'romance';
UPDATE genres SET genreNameZh = '黑帮' WHERE slug = 'mafia';
UPDATE genres SET genreNameZh = '悬疑' WHERE slug = 'thriller';
UPDATE genres SET genreNameZh = '复仇' WHERE slug = 'revenge';
