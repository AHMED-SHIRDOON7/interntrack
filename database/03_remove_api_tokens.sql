-- =====================================================================
--  InternTrack – step 3: login security switched to stateless JWT (HS256)
--  Tokens are signed by the PHP API (backend/core/jwt.php) and are never
--  stored, so the api_tokens table is no longer needed.
--  Run once on an existing database (a fresh install from
--  02_full_schema.sql already has 13 tables).
-- =====================================================================
USE internship_db;

DROP TABLE IF EXISTS api_tokens;
