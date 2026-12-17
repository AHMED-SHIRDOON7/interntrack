-- =====================================================================
--  InternTrack – step 5: "Forgot password" with a 6-digit email code
--  Adds 3 columns to every account table (students, companies, coordinators):
--    reset_code_hash  password_hash() of the 6-digit code (never the code itself)
--    reset_expires    when the code (or the reset token made from it) stops working
--    reset_attempts   wrong codes so far; 5 wrong tries cancel the code
--  No new tables: total stays at 14.
--  Run ONCE on an existing database (02_full_schema.sql already has these columns).
-- =====================================================================
USE internship_db;
-- every NOW() / CURRENT_TIMESTAMP below = Mogadishu time (UTC+3)
SET time_zone = '+03:00';

ALTER TABLE students
  ADD COLUMN reset_code_hash VARCHAR(255) NULL COMMENT 'password_hash of the 6-digit reset code' AFTER status,
  ADD COLUMN reset_expires DATETIME NULL COMMENT 'reset code expiry (Mogadishu time)' AFTER reset_code_hash,
  ADD COLUMN reset_attempts TINYINT NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code' AFTER reset_expires;

ALTER TABLE companies
  ADD COLUMN reset_code_hash VARCHAR(255) NULL COMMENT 'password_hash of the 6-digit reset code' AFTER status,
  ADD COLUMN reset_expires DATETIME NULL COMMENT 'reset code expiry (Mogadishu time)' AFTER reset_code_hash,
  ADD COLUMN reset_attempts TINYINT NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code' AFTER reset_expires;

ALTER TABLE coordinators
  ADD COLUMN reset_code_hash VARCHAR(255) NULL COMMENT 'password_hash of the 6-digit reset code' AFTER status,
  ADD COLUMN reset_expires DATETIME NULL COMMENT 'reset code expiry (Mogadishu time)' AFTER reset_code_hash,
  ADD COLUMN reset_attempts TINYINT NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code' AFTER reset_expires;
