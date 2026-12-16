-- =====================================================================
--  Internship Placement and Tracking System - Database
--  Design and Implementation of Mobile App Internship Placement
--  and Tracking System  (Flutter + PHP + MySQL)
-- =====================================================================

DROP DATABASE IF EXISTS internship_db;
CREATE DATABASE internship_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE internship_db;

-- ---------------------------------------------------------------------
-- 1. USERS  (dhammaan isticmaalayaasha: admin, student, company, supervisor)
-- ---------------------------------------------------------------------
CREATE TABLE users (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    full_name     VARCHAR(120) NOT NULL,
    email         VARCHAR(150) NOT NULL UNIQUE,
    phone         VARCHAR(30)  NULL,
    password_hash VARCHAR(255) NOT NULL,
    role          ENUM('admin','student','company','supervisor') NOT NULL,
    status        ENUM('active','pending','blocked') NOT NULL DEFAULT 'active',
    created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 2. API TOKENS  (login sessions ee mobile app-ka)
-- ---------------------------------------------------------------------
CREATE TABLE api_tokens (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    user_id    INT NOT NULL,
    token      CHAR(64) NOT NULL UNIQUE,
    expires_at DATETIME NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 3. SUPERVISORS  (macallimiinta jaamacadda ee la socda ardayda)
-- ---------------------------------------------------------------------
CREATE TABLE supervisors (
    user_id    INT PRIMARY KEY,
    staff_no   VARCHAR(40)  NULL,
    department VARCHAR(120) NULL,
    title      VARCHAR(60)  NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 4. STUDENTS
-- ---------------------------------------------------------------------
CREATE TABLE students (
    user_id       INT PRIMARY KEY,
    student_no    VARCHAR(40)  NOT NULL UNIQUE,
    faculty       VARCHAR(120) NULL,
    department    VARCHAR(120) NULL,
    year_of_study TINYINT      NULL,
    gpa           DECIMAL(3,2) NULL,
    skills        TEXT         NULL,
    supervisor_id INT          NULL,
    FOREIGN KEY (user_id)       REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (supervisor_id) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 5. COMPANIES  (shirkadaha/hay'adaha bixiya internship)
-- ---------------------------------------------------------------------
CREATE TABLE companies (
    user_id      INT PRIMARY KEY,
    company_name VARCHAR(150) NOT NULL,
    industry     VARCHAR(100) NULL,
    address      VARCHAR(200) NULL,
    website      VARCHAR(150) NULL,
    description  TEXT         NULL,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 6. INTERNSHIPS  (fursadaha internship ee shirkaduhu soo dhigaan)
-- ---------------------------------------------------------------------
CREATE TABLE internships (
    id             INT AUTO_INCREMENT PRIMARY KEY,
    company_id     INT NOT NULL,
    title          VARCHAR(150) NOT NULL,
    description    TEXT NOT NULL,
    requirements   TEXT NULL,
    location       VARCHAR(120) NULL,
    work_type      ENUM('onsite','remote','hybrid') NOT NULL DEFAULT 'onsite',
    slots          INT NOT NULL DEFAULT 1,
    duration_weeks INT NOT NULL DEFAULT 8,
    start_date     DATE NULL,
    deadline       DATE NULL,
    status         ENUM('open','closed') NOT NULL DEFAULT 'open',
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (company_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 7. APPLICATIONS  (codsiyada ardayda)
-- ---------------------------------------------------------------------
CREATE TABLE applications (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    internship_id INT NOT NULL,
    student_id    INT NOT NULL,
    cover_letter  TEXT NULL,
    status        ENUM('pending','shortlisted','accepted','rejected','withdrawn') NOT NULL DEFAULT 'pending',
    applied_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_application (internship_id, student_id),
    FOREIGN KEY (internship_id) REFERENCES internships(id) ON DELETE CASCADE,
    FOREIGN KEY (student_id)    REFERENCES users(id)       ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 8. PLACEMENTS  (ardayga oo la meeleeyay shirkad - Placement)
-- ---------------------------------------------------------------------
CREATE TABLE placements (
    id             INT AUTO_INCREMENT PRIMARY KEY,
    application_id INT NOT NULL UNIQUE,
    student_id     INT NOT NULL,
    company_id     INT NOT NULL,
    internship_id  INT NOT NULL,
    supervisor_id  INT NULL,
    start_date     DATE NULL,
    end_date       DATE NULL,
    status         ENUM('ongoing','completed','terminated') NOT NULL DEFAULT 'ongoing',
    created_at     TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (application_id) REFERENCES applications(id) ON DELETE CASCADE,
    FOREIGN KEY (student_id)     REFERENCES users(id)        ON DELETE CASCADE,
    FOREIGN KEY (company_id)     REFERENCES users(id)        ON DELETE CASCADE,
    FOREIGN KEY (internship_id)  REFERENCES internships(id)  ON DELETE CASCADE,
    FOREIGN KEY (supervisor_id)  REFERENCES users(id)        ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 9. LOGBOOK ENTRIES  (Tracking - warbixinta toddobaadlaha ah ee ardayga)
-- ---------------------------------------------------------------------
CREATE TABLE logbook_entries (
    id                 INT AUTO_INCREMENT PRIMARY KEY,
    placement_id       INT NOT NULL,
    week_no            INT NOT NULL,
    entry_date         DATE NOT NULL,
    activities         TEXT NOT NULL,
    skills_learned     TEXT NULL,
    challenges         TEXT NULL,
    hours_worked       DECIMAL(5,1) NOT NULL DEFAULT 0,
    status             ENUM('submitted','approved','needs_revision') NOT NULL DEFAULT 'submitted',
    reviewer_comment   TEXT NULL,
    reviewed_by        INT NULL,
    created_at         TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (placement_id) REFERENCES placements(id) ON DELETE CASCADE,
    FOREIGN KEY (reviewed_by)  REFERENCES users(id)      ON DELETE SET NULL
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 10. EVALUATIONS  (qiimaynta ardayga: shirkadda iyo supervisor-ka)
-- ---------------------------------------------------------------------
CREATE TABLE evaluations (
    id               INT AUTO_INCREMENT PRIMARY KEY,
    placement_id     INT NOT NULL,
    evaluator_id     INT NOT NULL,
    evaluator_role   ENUM('company','supervisor') NOT NULL,
    punctuality      TINYINT NOT NULL,
    teamwork         TINYINT NOT NULL,
    technical_skills TINYINT NOT NULL,
    communication    TINYINT NOT NULL,
    overall_score    DECIMAL(5,2) NOT NULL,
    comments         TEXT NULL,
    created_at       TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uq_eval (placement_id, evaluator_role),
    FOREIGN KEY (placement_id) REFERENCES placements(id) ON DELETE CASCADE,
    FOREIGN KEY (evaluator_id) REFERENCES users(id)      ON DELETE CASCADE
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- 11. NOTIFICATIONS
-- ---------------------------------------------------------------------
CREATE TABLE notifications (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    user_id    INT NOT NULL,
    title      VARCHAR(150) NOT NULL,
    message    TEXT NOT NULL,
    is_read    TINYINT(1) NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- =====================================================================
--  SEED DATA (xog tijaabo ah)
--  Admin:        admin@internship.so      / admin123
--  Kuwa kale:    password123
-- =====================================================================
INSERT INTO users (id, full_name, email, phone, password_hash, role, status) VALUES
 (1, 'System Admin',        'admin@internship.so',      '+252610000000', '$2y$10$5y8O64rbGva/bT4MyhmcfOfyYiDbtQCWwn.l0E4kyF/NoS.8IwW9W', 'admin',      'active'),
 (2, 'Dr. Ahmed Ali',       'supervisor@internship.so', '+252610000001', '$2y$10$eB6EMnWEdxbg0HLhRLjUS.Ym8y7Zt8V/kUtGulXZVqniDedm5/./m', 'supervisor', 'active'),
 (3, 'Hormuud Telecom HR',  'company@internship.so',    '+252610000002', '$2y$10$eB6EMnWEdxbg0HLhRLjUS.Ym8y7Zt8V/kUtGulXZVqniDedm5/./m', 'company',    'active'),
 (4, 'Hodan Mohamed',       'student@internship.so',    '+252610000003', '$2y$10$eB6EMnWEdxbg0HLhRLjUS.Ym8y7Zt8V/kUtGulXZVqniDedm5/./m', 'student',    'active');

INSERT INTO supervisors (user_id, staff_no, department, title) VALUES
 (2, 'STF-001', 'Computer Science', 'Lecturer');

INSERT INTO companies (user_id, company_name, industry, address, website, description) VALUES
 (3, 'Hormuud Telecom', 'Telecommunications', 'Mogadishu, Somalia', 'https://hortel.net', 'Leading telecom company in Somalia.');

INSERT INTO students (user_id, student_no, faculty, department, year_of_study, gpa, skills, supervisor_id) VALUES
 (4, 'CS-2022-014', 'Faculty of Computing', 'Computer Science', 4, 3.45, 'Flutter, PHP, MySQL, Networking', 2);

INSERT INTO internships (company_id, title, description, requirements, location, work_type, slots, duration_weeks, start_date, deadline, status) VALUES
 (3, 'Mobile App Developer Intern', 'Work with our digital team on EVC Plus mobile features.', 'Basic knowledge of Flutter or Android, Git.', 'Mogadishu', 'onsite', 3, 12, '2027-01-15', '2027-01-05', 'open'),
 (3, 'Network Support Intern', 'Assist the NOC team in monitoring and troubleshooting the network.', 'CCNA basics, good communication.', 'Mogadishu', 'onsite', 2, 8, '2027-02-01', '2027-01-20', 'open'),
 (3, 'Data Analyst Intern', 'Analyze customer usage data and build reports.', 'Excel, SQL, basic statistics.', 'Remote', 'remote', 1, 10, '2027-01-20', '2027-01-10', 'open');
