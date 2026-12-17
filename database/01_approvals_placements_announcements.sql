-- InternTrack database - step 1: approvals, placements, posts
-- (posts = the former announcements table, renamed on 17 Dec 2026 - see 04_posts_interactions.sql)
-- Executed in phpMyAdmin on 13 Dec 2026. Foreign keys to students, companies,
-- internships, applications and coordinators are added in a later step,
-- once those tables exist.
CREATE DATABASE IF NOT EXISTS internship_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE internship_db;
-- every NOW() / CURRENT_TIMESTAMP and every literal timestamp below = Mogadishu time (UTC+3)
SET time_zone = '+03:00';

CREATE TABLE IF NOT EXISTS approvals (
  id INT AUTO_INCREMENT PRIMARY KEY,
  entity_type ENUM('student','company','placement') NOT NULL,
  entity_id INT NOT NULL,
  status ENUM('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  note TEXT NULL,
  reviewed_by INT NULL COMMENT 'coordinators.id',
  reviewed_at DATETIME NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_approval_entity (entity_type, entity_id),
  INDEX idx_approval_status (status),
  INDEX idx_approval_reviewer (reviewed_by)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS placements (
  id INT AUTO_INCREMENT PRIMARY KEY,
  application_id INT NOT NULL COMMENT 'applications.id',
  student_id INT NOT NULL COMMENT 'students.id',
  internship_id INT NOT NULL COMMENT 'internships.id',
  company_id INT NOT NULL COMMENT 'companies.id',
  coordinator_id INT NULL COMMENT 'coordinators.id (approved by)',
  workplace_supervisor VARCHAR(120) NULL,
  start_date DATE NULL,
  end_date DATE NULL,
  status ENUM('pending_approval','ongoing','completed','terminated','rejected') NOT NULL DEFAULT 'pending_approval',
  coordinator_note TEXT NULL,
  certificate_no VARCHAR(30) NULL,
  certificate_date DATE NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_placement_application (application_id),
  UNIQUE KEY uq_placement_certificate (certificate_no),
  INDEX idx_placement_student (student_id),
  INDEX idx_placement_company (company_id),
  INDEX idx_placement_internship (internship_id),
  INDEX idx_placement_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS posts (
  id INT AUTO_INCREMENT PRIMARY KEY,
  coordinator_id INT NOT NULL COMMENT 'coordinators.id',
  title VARCHAR(150) NULL COMMENT 'optional headline',
  body TEXT NOT NULL COMMENT 'post text',
  audience ENUM('all','students','companies') NOT NULL DEFAULT 'all',
  is_pinned TINYINT(1) NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_post_audience (audience),
  INDEX idx_post_coordinator (coordinator_id),
  INDEX idx_post_feed (is_pinned, created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
