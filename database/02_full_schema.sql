-- =====================================================================
--  InternTrack – step 2: all remaining tables, foreign keys and seed data
--  Database: internship_db (MariaDB 10.4 / MySQL 8)
--  Run AFTER 01_approvals_placements_announcements.sql
--  Photos: every actor has a profile photo/logo and a cover photo.
--  Columns store a relative path under the backend's uploads/ folder,
--  e.g. 'uploads/avatars/student_1.jpg'.
-- =====================================================================
USE internship_db;
-- every NOW() / CURRENT_TIMESTAMP and every literal timestamp below = Mogadishu time (UTC+3)
SET time_zone = '+03:00';

-- ---------------------------------------------------------------
-- 1. COORDINATORS (Placement Agency – admin)
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS coordinators (
  id INT AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(150) NOT NULL,
  phone VARCHAR(30) NULL,
  password_hash VARCHAR(255) NOT NULL,
  position VARCHAR(100) NULL,
  bio TEXT NULL COMMENT 'shown on the public coordinator profile',
  photo VARCHAR(255) NULL COMMENT 'profile picture path',
  cover_photo VARCHAR(255) NULL COMMENT 'Facebook-style cover path',
  status ENUM('active','blocked') NOT NULL DEFAULT 'active',
  reset_code_hash VARCHAR(255) NULL COMMENT 'password_hash of the 6-digit reset code',
  reset_expires DATETIME NULL COMMENT 'reset code expiry (Mogadishu time)',
  reset_attempts TINYINT NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_coordinator_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 2. STUDENTS
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS students (
  id INT AUTO_INCREMENT PRIMARY KEY,
  full_name VARCHAR(120) NOT NULL,
  email VARCHAR(150) NOT NULL,
  phone VARCHAR(30) NULL,
  password_hash VARCHAR(255) NOT NULL,
  gender ENUM('male','female') NULL,
  date_of_birth DATE NULL,
  institution VARCHAR(150) NULL COMMENT 'university the student comes from',
  faculty VARCHAR(120) NULL,
  department VARCHAR(120) NULL,
  level TINYINT NULL COMMENT 'year of study 1-6',
  gpa DECIMAL(3,2) NULL,
  skills TEXT NULL COMMENT 'comma separated',
  bio TEXT NULL,
  address VARCHAR(200) NULL,
  cv_file VARCHAR(255) NULL COMMENT 'uploads/cv/...pdf',
  photo VARCHAR(255) NULL COMMENT 'profile picture path',
  cover_photo VARCHAR(255) NULL COMMENT 'Facebook-style cover path',
  status ENUM('pending','verified','blocked') NOT NULL DEFAULT 'pending',
  reset_code_hash VARCHAR(255) NULL COMMENT 'password_hash of the 6-digit reset code',
  reset_expires DATETIME NULL COMMENT 'reset code expiry (Mogadishu time)',
  reset_attempts TINYINT NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_student_email (email),
  INDEX idx_student_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 3. COMPANIES
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS companies (
  id INT AUTO_INCREMENT PRIMARY KEY,
  company_name VARCHAR(150) NOT NULL,
  contact_person VARCHAR(120) NULL,
  email VARCHAR(150) NOT NULL,
  phone VARCHAR(30) NULL,
  password_hash VARCHAR(255) NOT NULL,
  industry VARCHAR(100) NULL,
  address VARCHAR(200) NULL,
  website VARCHAR(150) NULL,
  description TEXT NULL,
  logo VARCHAR(255) NULL COMMENT 'logo / profile picture path',
  cover_photo VARCHAR(255) NULL COMMENT 'Facebook-style cover path',
  status ENUM('pending','approved','blocked') NOT NULL DEFAULT 'pending',
  reset_code_hash VARCHAR(255) NULL COMMENT 'password_hash of the 6-digit reset code',
  reset_expires DATETIME NULL COMMENT 'reset code expiry (Mogadishu time)',
  reset_attempts TINYINT NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_company_email (email),
  INDEX idx_company_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 4. CATEGORIES
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS categories (
  id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(80) NOT NULL,
  icon VARCHAR(50) NOT NULL DEFAULT 'work' COMMENT 'Material icon key',
  color CHAR(7) NOT NULL DEFAULT '#1565C0' COMMENT 'hex',
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_category_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 5. INTERNSHIPS (vacancies)
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS internships (
  id INT AUTO_INCREMENT PRIMARY KEY,
  company_id INT NOT NULL,
  category_id INT NOT NULL,
  title VARCHAR(150) NOT NULL,
  description TEXT NOT NULL,
  requirements TEXT NULL,
  location VARCHAR(120) NULL,
  work_type ENUM('onsite','remote','hybrid') NOT NULL DEFAULT 'onsite',
  slots INT NOT NULL DEFAULT 1,
  duration_weeks INT NOT NULL DEFAULT 8,
  start_date DATE NULL,
  deadline DATE NULL,
  cover_image VARCHAR(255) NULL COMMENT 'optional banner image',
  is_featured TINYINT(1) NOT NULL DEFAULT 0,
  status ENUM('open','closed') NOT NULL DEFAULT 'open',
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_internship_status (status),
  INDEX idx_internship_deadline (deadline),
  CONSTRAINT fk_internship_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
  CONSTRAINT fk_internship_category FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 6. APPLICATIONS
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS applications (
  id INT AUTO_INCREMENT PRIMARY KEY,
  student_id INT NOT NULL,
  internship_id INT NOT NULL,
  cover_letter TEXT NULL,
  attach_cv TINYINT(1) NOT NULL DEFAULT 1,
  status ENUM('pending','shortlisted','interview','selected','rejected','withdrawn') NOT NULL DEFAULT 'pending',
  interview_date DATETIME NULL,
  interview_location VARCHAR(200) NULL,
  interview_note TEXT NULL,
  company_note TEXT NULL,
  applied_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_application (student_id, internship_id),
  INDEX idx_application_status (status),
  CONSTRAINT fk_application_student FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
  CONSTRAINT fk_application_internship FOREIGN KEY (internship_id) REFERENCES internships(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 7. PLACEMENTS (already created) – add foreign keys
-- ---------------------------------------------------------------
ALTER TABLE placements
  ADD CONSTRAINT fk_placement_application FOREIGN KEY (application_id) REFERENCES applications(id) ON DELETE CASCADE,
  ADD CONSTRAINT fk_placement_student FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
  ADD CONSTRAINT fk_placement_internship FOREIGN KEY (internship_id) REFERENCES internships(id) ON DELETE CASCADE,
  ADD CONSTRAINT fk_placement_company FOREIGN KEY (company_id) REFERENCES companies(id) ON DELETE CASCADE,
  ADD CONSTRAINT fk_placement_coordinator FOREIGN KEY (coordinator_id) REFERENCES coordinators(id) ON DELETE SET NULL;

-- ---------------------------------------------------------------
-- 8. PROGRESS REPORTS (weekly)
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS progress_reports (
  id INT AUTO_INCREMENT PRIMARY KEY,
  placement_id INT NOT NULL,
  week_no INT NOT NULL,
  report_date DATE NOT NULL,
  tasks TEXT NOT NULL,
  skills_learned TEXT NULL,
  challenges TEXT NULL,
  hours DECIMAL(5,1) NOT NULL DEFAULT 0,
  attachment VARCHAR(255) NULL COMMENT 'optional file/photo path',
  status ENUM('submitted','approved','needs_revision') NOT NULL DEFAULT 'submitted',
  company_comment TEXT NULL,
  coordinator_comment TEXT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_report_week (placement_id, week_no),
  INDEX idx_report_status (status),
  CONSTRAINT fk_report_placement FOREIGN KEY (placement_id) REFERENCES placements(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 9. EVALUATIONS
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS evaluations (
  id INT AUTO_INCREMENT PRIMARY KEY,
  placement_id INT NOT NULL,
  punctuality TINYINT NOT NULL,
  teamwork TINYINT NOT NULL,
  technical_skills TINYINT NOT NULL,
  communication TINYINT NOT NULL,
  attitude TINYINT NOT NULL,
  overall_score DECIMAL(5,2) NOT NULL COMMENT 'percentage',
  recommendation ENUM('highly_recommended','recommended','not_recommended') NOT NULL DEFAULT 'recommended',
  comments TEXT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_evaluation_placement (placement_id),
  CONSTRAINT fk_evaluation_placement FOREIGN KEY (placement_id) REFERENCES placements(id) ON DELETE CASCADE,
  CONSTRAINT chk_eval_scores CHECK (punctuality BETWEEN 1 AND 5 AND teamwork BETWEEN 1 AND 5
     AND technical_skills BETWEEN 1 AND 5 AND communication BETWEEN 1 AND 5 AND attitude BETWEEN 1 AND 5)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 10. SAVED INTERNSHIPS (bookmarks)
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS saved_internships (
  id INT AUTO_INCREMENT PRIMARY KEY,
  student_id INT NOT NULL,
  internship_id INT NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uq_saved (student_id, internship_id),
  CONSTRAINT fk_saved_student FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
  CONSTRAINT fk_saved_internship FOREIGN KEY (internship_id) REFERENCES internships(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 11. NOTIFICATIONS (for any actor)
-- ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS notifications (
  id INT AUTO_INCREMENT PRIMARY KEY,
  user_type ENUM('student','company','coordinator') NOT NULL,
  user_id INT NOT NULL,
  title VARCHAR(150) NOT NULL,
  message TEXT NOT NULL,
  type ENUM('application','placement','progress','evaluation','account','post') NOT NULL DEFAULT 'account',
  ref_id INT NULL COMMENT 'id of the related record',
  is_read TINYINT(1) NOT NULL DEFAULT 0,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_notification_user (user_type, user_id, is_read)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------
-- 12. POSTS (already created; the former announcements) – add foreign key + image
-- ---------------------------------------------------------------
ALTER TABLE posts
  ADD COLUMN image VARCHAR(255) NULL COMMENT 'optional post image' AFTER body,
  ADD CONSTRAINT fk_post_coordinator FOREIGN KEY (coordinator_id) REFERENCES coordinators(id) ON DELETE CASCADE;

-- ---------------------------------------------------------------
-- 13. APPROVALS (already created) – add foreign key
-- ---------------------------------------------------------------
ALTER TABLE approvals
  ADD CONSTRAINT fk_approval_reviewer FOREIGN KEY (reviewed_by) REFERENCES coordinators(id) ON DELETE SET NULL;

-- ---------------------------------------------------------------
-- 14. INTERACTIONS – reactions (like/love/care) and comments on posts,
--     follows of coordinators (post_id NULL, coordinator_id set)
-- ---------------------------------------------------------------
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

-- =====================================================================
--  SEED DATA
--  alta@gmail.com / 123          -> exists as Coordinator, Student AND Company
--                                    (pick the role on the login screen)
--  coordinator@agency.so / admin123
--  student@internship.so / password123
--  company@internship.so / password123
-- =====================================================================
INSERT INTO coordinators (id, full_name, email, phone, password_hash, position, bio, status) VALUES
 (1, 'Alta', 'alta@gmail.com', '+252610000001', '$2y$10$jeVovp1uDCsjhi5pMStpjOZAUJY7Oj9w74w5w2p8iq8Fq6d8U3CaK', 'Placement Coordinator', 'Placement coordinator at the agency. I verify students and companies and approve internship placements.', 'active'),
 (2, 'Ilhan Abdullahi Nur', 'coordinator@agency.so', '+252610000002', '$2y$10$5y8O64rbGva/bT4MyhmcfOfyYiDbtQCWwn.l0E4kyF/NoS.8IwW9W', 'Senior Placement Officer', 'Helping students find the right internship and companies find great interns. Follow for news, workshops and deadlines.', 'active');

INSERT INTO students (id, full_name, email, phone, password_hash, gender, institution, faculty, department, level, gpa, skills, bio, status) VALUES
 (1, 'Alta', 'alta@gmail.com', '+252610000003', '$2y$10$jeVovp1uDCsjhi5pMStpjOZAUJY7Oj9w74w5w2p8iq8Fq6d8U3CaK', NULL, 'University of Somalia', 'Faculty of Computing', 'Computer Science', 4, 3.50, 'Flutter, PHP, MySQL', 'Final-year computer science student.', 'verified'),
 (2, 'Hodan Mohamed Ali', 'student@internship.so', '+252610000004', '$2y$10$eB6EMnWEdxbg0HLhRLjUS.Ym8y7Zt8V/kUtGulXZVqniDedm5/./m', 'female', 'University of Somalia', 'Faculty of Computing', 'Computer Science', 4, 3.45, 'Flutter, Dart, Git, UI design', 'Passionate about mobile development.', 'verified');

INSERT INTO companies (id, company_name, contact_person, email, phone, password_hash, industry, address, website, description, status) VALUES
 (1, 'Alta Company', 'Alta', 'alta@gmail.com', '+252610000005', '$2y$10$jeVovp1uDCsjhi5pMStpjOZAUJY7Oj9w74w5w2p8iq8Fq6d8U3CaK', 'Information Technology', 'Mogadishu', NULL, 'Test company account.', 'approved'),
 (2, 'Geeska Tech Solutions', 'Abdikarim Hassan', 'company@internship.so', '+252617102037', '$2y$10$eB6EMnWEdxbg0HLhRLjUS.Ym8y7Zt8V/kUtGulXZVqniDedm5/./m', 'Information Technology', 'Maka Al-Mukarama Rd, Mogadishu', 'www.geeska.so', 'A software company building mobile apps, websites and management systems for Somali businesses.', 'approved');

INSERT INTO categories (id, name, icon, color) VALUES
 (1, 'Information Technology', 'computer', '#6366F1'),
 (2, 'Finance & Banking', 'account_balance', '#10B981'),
 (3, 'Health', 'local_hospital', '#EC4899'),
 (4, 'Engineering', 'engineering', '#F97316'),
 (5, 'Telecom', 'cell_tower', '#0EA5E9'),
 (6, 'NGO & Social Work', 'volunteer_activism', '#8B5CF6'),
 (7, 'Media & Marketing', 'campaign', '#F43F5E'),
 (8, 'Education', 'school', '#14B8A6');

INSERT INTO approvals (entity_type, entity_id, status, note, reviewed_by, reviewed_at) VALUES
 ('student', 1, 'approved', 'Seed account', 1, NOW()),
 ('student', 2, 'approved', 'Documents verified', 2, NOW()),
 ('company', 1, 'approved', 'Seed account', 1, NOW()),
 ('company', 2, 'approved', 'Company verified', 2, NOW());

INSERT INTO posts (id, coordinator_id, title, body, audience, is_pinned) VALUES
 (1, 2, 'Welcome to the new internship season!', 'New internship opportunities have been posted. Complete your profile and upload your CV to apply.', 'all', 1);

-- Hodan follows Ilhan, likes and comments on the welcome post
INSERT INTO interactions (type, user_type, user_id, post_id, coordinator_id, comment_text) VALUES
 ('follow',  'student', 2, NULL, 2, NULL),
 ('like',    'student', 2, 1, NULL, NULL),
 ('comment', 'student', 2, 1, NULL, 'Thank you! My CV is ready.');
