-- =====================================================================
--  InternTrack – step 4: Facebook-style Posts
--  * announcements  -> posts   (rows, columns and image kept; FK/indexes renamed;
--                                title becomes optional - a post is its text)
--  * NEW interactions          (reactions like/love/care, comments, follows)
--  * coordinators.bio          (public coordinator profile)
--  * notifications.type        'announcement' -> 'post'
--  Total stays at 14 tables. Run ONCE on an existing database
--  (a fresh install from 01 + 02 already has all of this).
--  MariaDB 10.4: no RENAME INDEX, so indexes are dropped and re-created.
-- =====================================================================
USE internship_db;
-- every NOW() / CURRENT_TIMESTAMP and every literal timestamp below = Mogadishu time (UTC+3)
SET time_zone = '+03:00';

-- 1. announcements -> posts
RENAME TABLE announcements TO posts;
ALTER TABLE posts DROP FOREIGN KEY fk_announcement_coordinator;
ALTER TABLE posts
  DROP INDEX idx_announcement_audience,
  DROP INDEX idx_announcement_coordinator,
  MODIFY title VARCHAR(150) NULL COMMENT 'optional headline',
  MODIFY body TEXT NOT NULL COMMENT 'post text',
  MODIFY image VARCHAR(255) NULL COMMENT 'optional post image',
  ADD INDEX idx_post_audience (audience),
  ADD INDEX idx_post_coordinator (coordinator_id),
  ADD INDEX idx_post_feed (is_pinned, created_at);
ALTER TABLE posts
  ADD CONSTRAINT fk_post_coordinator FOREIGN KEY (coordinator_id) REFERENCES coordinators(id) ON DELETE CASCADE;

-- 2. coordinators.bio
ALTER TABLE coordinators ADD COLUMN IF NOT EXISTS bio TEXT NULL AFTER position;
UPDATE coordinators SET bio = 'Placement coordinator at the agency. I verify students and companies and approve internship placements.'
 WHERE bio IS NULL AND email = 'alta@gmail.com';
UPDATE coordinators SET bio = 'Helping students find the right internship and companies find great interns. Follow for news, workshops and deadlines.'
 WHERE bio IS NULL AND email = 'coordinator@agency.so';

-- 3. notification type 'announcement' -> 'post'
ALTER TABLE notifications MODIFY type ENUM('application','placement','progress','evaluation','account','announcement','post') NOT NULL DEFAULT 'account';
UPDATE notifications SET type = 'post' WHERE type = 'announcement';
ALTER TABLE notifications MODIFY type ENUM('application','placement','progress','evaluation','account','post') NOT NULL DEFAULT 'account';

-- 4. interactions: reactions + comments on posts, follows of coordinators
CREATE TABLE IF NOT EXISTS interactions (
  id INT AUTO_INCREMENT PRIMARY KEY,
  type ENUM('like','love','care','comment','follow') NOT NULL,
  user_type ENUM('student','company','coordinator') NOT NULL,
  user_id INT NOT NULL,
  post_id INT NULL COMMENT 'posts.id (NULL for follow)',
  coordinator_id INT NULL COMMENT 'coordinators.id (follow only)',
  comment_text TEXT NULL COMMENT 'comment only',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_interaction_post (post_id, type),
  INDEX idx_interaction_coordinator (coordinator_id, type),
  INDEX idx_interaction_user (user_type, user_id),
  CONSTRAINT fk_interaction_post FOREIGN KEY (post_id) REFERENCES posts(id) ON DELETE CASCADE,
  CONSTRAINT fk_interaction_coordinator FOREIGN KEY (coordinator_id) REFERENCES coordinators(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
