-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Host: 127.0.0.1
-- Generation Time: Dec 16, 2026 at 01:13 PM
-- Server version: 10.4.32-MariaDB
-- PHP Version: 8.0.30

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Database: `internship_db`
--

-- --------------------------------------------------------

--
-- Table structure for table `posts`
--

CREATE TABLE `posts` (
  `id` int(11) NOT NULL,
  `coordinator_id` int(11) NOT NULL COMMENT 'coordinators.id',
  `title` varchar(150) DEFAULT NULL COMMENT 'optional headline',
  `body` text NOT NULL COMMENT 'post text',
  `image` varchar(255) DEFAULT NULL COMMENT 'optional post image',
  `audience` enum('all','students','companies') NOT NULL DEFAULT 'all',
  `is_pinned` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `posts`
--

INSERT INTO `posts` (`id`, `coordinator_id`, `title`, `body`, `image`, `audience`, `is_pinned`, `created_at`, `updated_at`) VALUES
(1, 2, 'Welcome to the new internship season!', 'New internship opportunities have been posted. Complete your profile and upload your CV to apply.', NULL, 'all', 1, '2026-12-15 09:30:38', '2026-12-15 09:30:38');

-- --------------------------------------------------------

--
-- Table structure for table `interactions`
--

CREATE TABLE `interactions` (
  `id` int(11) NOT NULL,
  `type` enum('like','love','care','comment','follow') NOT NULL,
  `user_type` enum('student','company','coordinator') NOT NULL,
  `user_id` int(11) NOT NULL,
  `post_id` int(11) DEFAULT NULL COMMENT 'posts.id (NULL for follow)',
  `coordinator_id` int(11) DEFAULT NULL COMMENT 'coordinators.id (follow only)',
  `comment_text` text DEFAULT NULL COMMENT 'comment only',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `interactions`
--

INSERT INTO `interactions` (`id`, `type`, `user_type`, `user_id`, `post_id`, `coordinator_id`, `comment_text`, `created_at`, `updated_at`) VALUES
(1, 'follow', 'student', 2, NULL, 2, NULL, '2026-12-15 10:00:00', '2026-12-15 10:00:00'),
(2, 'like', 'student', 2, 1, NULL, NULL, '2026-12-15 10:05:00', '2026-12-15 10:05:00'),
(3, 'comment', 'student', 2, 1, NULL, 'Thank you! My CV is ready.', '2026-12-15 10:06:00', '2026-12-15 10:06:00');

-- --------------------------------------------------------

--
-- Table structure for table `applications`
--

CREATE TABLE `applications` (
  `id` int(11) NOT NULL,
  `student_id` int(11) NOT NULL,
  `internship_id` int(11) NOT NULL,
  `cover_letter` text DEFAULT NULL,
  `attach_cv` tinyint(1) NOT NULL DEFAULT 1,
  `status` enum('pending','shortlisted','interview','selected','rejected','withdrawn') NOT NULL DEFAULT 'pending',
  `interview_date` datetime DEFAULT NULL,
  `interview_location` varchar(200) DEFAULT NULL,
  `interview_note` text DEFAULT NULL,
  `company_note` text DEFAULT NULL,
  `applied_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `approvals`
--

CREATE TABLE `approvals` (
  `id` int(11) NOT NULL,
  `entity_type` enum('student','company','placement') NOT NULL,
  `entity_id` int(11) NOT NULL,
  `status` enum('pending','approved','rejected') NOT NULL DEFAULT 'pending',
  `note` text DEFAULT NULL,
  `reviewed_by` int(11) DEFAULT NULL COMMENT 'coordinators.id',
  `reviewed_at` datetime DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `approvals`
--

INSERT INTO `approvals` (`id`, `entity_type`, `entity_id`, `status`, `note`, `reviewed_by`, `reviewed_at`, `created_at`, `updated_at`) VALUES
(1, 'student', 1, 'approved', 'Seed account', 1, '2026-12-15 01:30:38', '2026-12-15 09:30:38', '2026-12-15 09:30:38'),
(2, 'student', 2, 'approved', 'Documents verified', 2, '2026-12-15 01:30:38', '2026-12-15 09:30:38', '2026-12-15 09:30:38'),
(3, 'company', 1, 'approved', 'Seed account', 1, '2026-12-15 01:30:38', '2026-12-15 09:30:38', '2026-12-15 09:30:38'),
(4, 'company', 2, 'approved', 'Company verified', 2, '2026-12-15 01:30:38', '2026-12-15 09:30:38', '2026-12-15 09:30:38');

-- --------------------------------------------------------

--
-- Table structure for table `categories`
--

CREATE TABLE `categories` (
  `id` int(11) NOT NULL,
  `name` varchar(80) NOT NULL,
  `icon` varchar(50) NOT NULL DEFAULT 'work' COMMENT 'Material icon key',
  `color` char(7) NOT NULL DEFAULT '#1565C0' COMMENT 'hex',
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `categories`
--

INSERT INTO `categories` (`id`, `name`, `icon`, `color`, `is_active`, `created_at`, `updated_at`) VALUES
(1, 'Information Technology', 'computer', '#6366F1', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37'),
(2, 'Finance & Banking', 'account_balance', '#10B981', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37'),
(3, 'Health', 'local_hospital', '#EC4899', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37'),
(4, 'Engineering', 'engineering', '#F97316', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37'),
(5, 'Telecom', 'cell_tower', '#0EA5E9', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37'),
(6, 'NGO & Social Work', 'volunteer_activism', '#8B5CF6', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37'),
(7, 'Media & Marketing', 'campaign', '#F43F5E', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37'),
(8, 'Education', 'school', '#14B8A6', 1, '2026-12-15 09:30:37', '2026-12-15 09:30:37');

-- --------------------------------------------------------

--
-- Table structure for table `companies`
--

CREATE TABLE `companies` (
  `id` int(11) NOT NULL,
  `company_name` varchar(150) NOT NULL,
  `contact_person` varchar(120) DEFAULT NULL,
  `email` varchar(150) NOT NULL,
  `phone` varchar(30) DEFAULT NULL,
  `password_hash` varchar(255) NOT NULL,
  `industry` varchar(100) DEFAULT NULL,
  `address` varchar(200) DEFAULT NULL,
  `website` varchar(150) DEFAULT NULL,
  `description` text DEFAULT NULL,
  `logo` varchar(255) DEFAULT NULL COMMENT 'logo / profile picture path',
  `cover_photo` varchar(255) DEFAULT NULL COMMENT 'Facebook-style cover path',
  `status` enum('pending','approved','blocked') NOT NULL DEFAULT 'pending',
  `reset_code_hash` varchar(255) DEFAULT NULL COMMENT 'password_hash of the 6-digit reset code',
  `reset_expires` datetime DEFAULT NULL COMMENT 'reset code expiry (Mogadishu time)',
  `reset_attempts` tinyint(4) NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `companies`
--

INSERT INTO `companies` (`id`, `company_name`, `contact_person`, `email`, `phone`, `password_hash`, `industry`, `address`, `website`, `description`, `logo`, `cover_photo`, `status`, `created_at`, `updated_at`) VALUES
(1, 'Alta Company', 'Alta', 'alta@gmail.com', '+252610000005', '$2y$10$jeVovp1uDCsjhi5pMStpjOZAUJY7Oj9w74w5w2p8iq8Fq6d8U3CaK', 'Information Technology', 'Mogadishu', NULL, 'Test company account.', NULL, NULL, 'approved', '2026-12-15 09:30:37', '2026-12-15 10:53:18'),
(2, 'Geeska Tech Solutions', 'Abdikarim Hassan', 'company@internship.so', '+252617102037', '$2y$10$eB6EMnWEdxbg0HLhRLjUS.Ym8y7Zt8V/kUtGulXZVqniDedm5/./m', 'Information Technology', 'Maka Al-Mukarama Rd, Mogadishu', 'www.geeska.so', 'A software company building mobile apps, websites and management systems for Somali businesses.', NULL, NULL, 'approved', '2026-12-15 09:30:37', '2026-12-15 09:30:37');

-- --------------------------------------------------------

--
-- Table structure for table `coordinators`
--

CREATE TABLE `coordinators` (
  `id` int(11) NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `email` varchar(150) NOT NULL,
  `phone` varchar(30) DEFAULT NULL,
  `password_hash` varchar(255) NOT NULL,
  `position` varchar(100) DEFAULT NULL,
  `bio` text DEFAULT NULL COMMENT 'shown on the public coordinator profile',
  `photo` varchar(255) DEFAULT NULL COMMENT 'profile picture path',
  `cover_photo` varchar(255) DEFAULT NULL COMMENT 'Facebook-style cover path',
  `status` enum('active','blocked') NOT NULL DEFAULT 'active',
  `reset_code_hash` varchar(255) DEFAULT NULL COMMENT 'password_hash of the 6-digit reset code',
  `reset_expires` datetime DEFAULT NULL COMMENT 'reset code expiry (Mogadishu time)',
  `reset_attempts` tinyint(4) NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `coordinators`
--

INSERT INTO `coordinators` (`id`, `full_name`, `email`, `phone`, `password_hash`, `position`, `bio`, `photo`, `cover_photo`, `status`, `created_at`, `updated_at`) VALUES
(1, 'Alta', 'alta@gmail.com', '+252610000001', '$2y$10$jeVovp1uDCsjhi5pMStpjOZAUJY7Oj9w74w5w2p8iq8Fq6d8U3CaK', 'Placement Coordinator', 'Placement coordinator at the agency. I verify students and companies and approve internship placements.', NULL, NULL, 'active', '2026-12-15 09:30:37', '2026-12-15 10:53:18'),
(2, 'Ilhan Abdullahi Nur', 'coordinator@agency.so', '+252610000002', '$2y$10$5y8O64rbGva/bT4MyhmcfOfyYiDbtQCWwn.l0E4kyF/NoS.8IwW9W', 'Senior Placement Officer', 'Helping students find the right internship and companies find great interns. Follow for news, workshops and deadlines.', NULL, NULL, 'active', '2026-12-15 09:30:37', '2026-12-15 09:30:37');

-- --------------------------------------------------------

--
-- Table structure for table `evaluations`
--

CREATE TABLE `evaluations` (
  `id` int(11) NOT NULL,
  `placement_id` int(11) NOT NULL,
  `punctuality` tinyint(4) NOT NULL,
  `teamwork` tinyint(4) NOT NULL,
  `technical_skills` tinyint(4) NOT NULL,
  `communication` tinyint(4) NOT NULL,
  `attitude` tinyint(4) NOT NULL,
  `overall_score` decimal(5,2) NOT NULL COMMENT 'percentage',
  `recommendation` enum('highly_recommended','recommended','not_recommended') NOT NULL DEFAULT 'recommended',
  `comments` text DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ;

-- --------------------------------------------------------

--
-- Table structure for table `internships`
--

CREATE TABLE `internships` (
  `id` int(11) NOT NULL,
  `company_id` int(11) NOT NULL,
  `category_id` int(11) NOT NULL,
  `title` varchar(150) NOT NULL,
  `description` text NOT NULL,
  `requirements` text DEFAULT NULL,
  `location` varchar(120) DEFAULT NULL,
  `work_type` enum('onsite','remote','hybrid') NOT NULL DEFAULT 'onsite',
  `slots` int(11) NOT NULL DEFAULT 1,
  `duration_weeks` int(11) NOT NULL DEFAULT 8,
  `start_date` date DEFAULT NULL,
  `deadline` date DEFAULT NULL,
  `cover_image` varchar(255) DEFAULT NULL COMMENT 'optional banner image',
  `is_featured` tinyint(1) NOT NULL DEFAULT 0,
  `status` enum('open','closed') NOT NULL DEFAULT 'open',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `notifications`
--

CREATE TABLE `notifications` (
  `id` int(11) NOT NULL,
  `user_type` enum('student','company','coordinator') NOT NULL,
  `user_id` int(11) NOT NULL,
  `title` varchar(150) NOT NULL,
  `message` text NOT NULL,
  `type` enum('application','placement','progress','evaluation','account','post') NOT NULL DEFAULT 'account',
  `ref_id` int(11) DEFAULT NULL COMMENT 'id of the related record',
  `is_read` tinyint(1) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `placements`
--

CREATE TABLE `placements` (
  `id` int(11) NOT NULL,
  `application_id` int(11) NOT NULL COMMENT 'applications.id',
  `student_id` int(11) NOT NULL COMMENT 'students.id',
  `internship_id` int(11) NOT NULL COMMENT 'internships.id',
  `company_id` int(11) NOT NULL COMMENT 'companies.id',
  `coordinator_id` int(11) DEFAULT NULL COMMENT 'coordinators.id (approved by)',
  `workplace_supervisor` varchar(120) DEFAULT NULL,
  `start_date` date DEFAULT NULL,
  `end_date` date DEFAULT NULL,
  `status` enum('pending_approval','ongoing','completed','terminated','rejected') NOT NULL DEFAULT 'pending_approval',
  `coordinator_note` text DEFAULT NULL,
  `certificate_no` varchar(30) DEFAULT NULL,
  `certificate_date` date DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `progress_reports`
--

CREATE TABLE `progress_reports` (
  `id` int(11) NOT NULL,
  `placement_id` int(11) NOT NULL,
  `week_no` int(11) NOT NULL,
  `report_date` date NOT NULL,
  `tasks` text NOT NULL,
  `skills_learned` text DEFAULT NULL,
  `challenges` text DEFAULT NULL,
  `hours` decimal(5,1) NOT NULL DEFAULT 0.0,
  `attachment` varchar(255) DEFAULT NULL COMMENT 'optional file/photo path',
  `status` enum('submitted','approved','needs_revision') NOT NULL DEFAULT 'submitted',
  `company_comment` text DEFAULT NULL,
  `coordinator_comment` text DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `saved_internships`
--

CREATE TABLE `saved_internships` (
  `id` int(11) NOT NULL,
  `student_id` int(11) NOT NULL,
  `internship_id` int(11) NOT NULL,
  `created_at` timestamp NOT NULL DEFAULT current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Table structure for table `students`
--

CREATE TABLE `students` (
  `id` int(11) NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `email` varchar(150) NOT NULL,
  `phone` varchar(30) DEFAULT NULL,
  `password_hash` varchar(255) NOT NULL,
  `gender` enum('male','female') DEFAULT NULL,
  `date_of_birth` date DEFAULT NULL,
  `institution` varchar(150) DEFAULT NULL COMMENT 'university the student comes from',
  `faculty` varchar(120) DEFAULT NULL,
  `department` varchar(120) DEFAULT NULL,
  `level` tinyint(4) DEFAULT NULL COMMENT 'year of study 1-6',
  `gpa` decimal(3,2) DEFAULT NULL,
  `skills` text DEFAULT NULL COMMENT 'comma separated',
  `bio` text DEFAULT NULL,
  `address` varchar(200) DEFAULT NULL,
  `cv_file` varchar(255) DEFAULT NULL COMMENT 'uploads/cv/...pdf',
  `photo` varchar(255) DEFAULT NULL COMMENT 'profile picture path',
  `cover_photo` varchar(255) DEFAULT NULL COMMENT 'Facebook-style cover path',
  `status` enum('pending','verified','blocked') NOT NULL DEFAULT 'pending',
  `reset_code_hash` varchar(255) DEFAULT NULL COMMENT 'password_hash of the 6-digit reset code',
  `reset_expires` datetime DEFAULT NULL COMMENT 'reset code expiry (Mogadishu time)',
  `reset_attempts` tinyint(4) NOT NULL DEFAULT 0 COMMENT 'wrong codes; 5 cancel the code',
  `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
  `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Dumping data for table `students`
--

INSERT INTO `students` (`id`, `full_name`, `email`, `phone`, `password_hash`, `gender`, `date_of_birth`, `institution`, `faculty`, `department`, `level`, `gpa`, `skills`, `bio`, `address`, `cv_file`, `photo`, `cover_photo`, `status`, `created_at`, `updated_at`) VALUES
(1, 'Alta', 'alta@gmail.com', '+252610000003', '$2y$10$jeVovp1uDCsjhi5pMStpjOZAUJY7Oj9w74w5w2p8iq8Fq6d8U3CaK', NULL, NULL, 'University of Somalia', 'Faculty of Computing', 'Computer Science', 4, 3.50, 'Flutter, PHP, MySQL', 'Final-year computer science student.', NULL, NULL, NULL, NULL, 'verified', '2026-12-15 09:30:37', '2026-12-15 10:53:18'),
(2, 'Hodan Mohamed Ali', 'student@internship.so', '+252610000004', '$2y$10$eB6EMnWEdxbg0HLhRLjUS.Ym8y7Zt8V/kUtGulXZVqniDedm5/./m', 'female', NULL, 'University of Somalia', 'Faculty of Computing', 'Computer Science', 4, 3.45, 'Flutter, Dart, Git, UI design', 'Passionate about mobile development.', NULL, NULL, NULL, NULL, 'verified', '2026-12-15 09:30:37', '2026-12-15 09:30:37');

--
-- Indexes for dumped tables
--

--
-- Indexes for table `posts`
--
ALTER TABLE `posts`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_post_audience` (`audience`),
  ADD KEY `idx_post_coordinator` (`coordinator_id`),
  ADD KEY `idx_post_feed` (`is_pinned`,`created_at`);

--
-- Indexes for table `interactions`
--
ALTER TABLE `interactions`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_interaction_post` (`post_id`,`type`),
  ADD KEY `idx_interaction_coordinator` (`coordinator_id`,`type`),
  ADD KEY `idx_interaction_user` (`user_type`,`user_id`);

--
-- Indexes for table `applications`
--
ALTER TABLE `applications`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_application` (`student_id`,`internship_id`),
  ADD KEY `idx_application_status` (`status`),
  ADD KEY `fk_application_internship` (`internship_id`);

--
-- Indexes for table `approvals`
--
ALTER TABLE `approvals`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_approval_entity` (`entity_type`,`entity_id`),
  ADD KEY `idx_approval_status` (`status`),
  ADD KEY `idx_approval_reviewer` (`reviewed_by`);

--
-- Indexes for table `categories`
--
ALTER TABLE `categories`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_category_name` (`name`);

--
-- Indexes for table `companies`
--
ALTER TABLE `companies`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_company_email` (`email`),
  ADD KEY `idx_company_status` (`status`);

--
-- Indexes for table `coordinators`
--
ALTER TABLE `coordinators`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_coordinator_email` (`email`);

--
-- Indexes for table `evaluations`
--
ALTER TABLE `evaluations`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_evaluation_placement` (`placement_id`);

--
-- Indexes for table `internships`
--
ALTER TABLE `internships`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_internship_status` (`status`),
  ADD KEY `idx_internship_deadline` (`deadline`),
  ADD KEY `fk_internship_company` (`company_id`),
  ADD KEY `fk_internship_category` (`category_id`);

--
-- Indexes for table `notifications`
--
ALTER TABLE `notifications`
  ADD PRIMARY KEY (`id`),
  ADD KEY `idx_notification_user` (`user_type`,`user_id`,`is_read`);

--
-- Indexes for table `placements`
--
ALTER TABLE `placements`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_placement_application` (`application_id`),
  ADD UNIQUE KEY `uq_placement_certificate` (`certificate_no`),
  ADD KEY `idx_placement_student` (`student_id`),
  ADD KEY `idx_placement_company` (`company_id`),
  ADD KEY `idx_placement_internship` (`internship_id`),
  ADD KEY `idx_placement_status` (`status`),
  ADD KEY `fk_placement_coordinator` (`coordinator_id`);

--
-- Indexes for table `progress_reports`
--
ALTER TABLE `progress_reports`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_report_week` (`placement_id`,`week_no`),
  ADD KEY `idx_report_status` (`status`);

--
-- Indexes for table `saved_internships`
--
ALTER TABLE `saved_internships`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_saved` (`student_id`,`internship_id`),
  ADD KEY `fk_saved_internship` (`internship_id`);

--
-- Indexes for table `students`
--
ALTER TABLE `students`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `uq_student_email` (`email`),
  ADD KEY `idx_student_status` (`status`);

--
-- AUTO_INCREMENT for dumped tables
--

--
-- AUTO_INCREMENT for table `posts`
--
ALTER TABLE `posts`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT for table `interactions`
--
ALTER TABLE `interactions`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT for table `applications`
--
ALTER TABLE `applications`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `approvals`
--
ALTER TABLE `approvals`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=5;

--
-- AUTO_INCREMENT for table `categories`
--
ALTER TABLE `categories`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

--
-- AUTO_INCREMENT for table `companies`
--
ALTER TABLE `companies`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `coordinators`
--
ALTER TABLE `coordinators`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT for table `evaluations`
--
ALTER TABLE `evaluations`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `internships`
--
ALTER TABLE `internships`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `notifications`
--
ALTER TABLE `notifications`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `placements`
--
ALTER TABLE `placements`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `progress_reports`
--
ALTER TABLE `progress_reports`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `saved_internships`
--
ALTER TABLE `saved_internships`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT for table `students`
--
ALTER TABLE `students`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- Constraints for dumped tables
--

--
-- Constraints for table `posts`
--
ALTER TABLE `posts`
  ADD CONSTRAINT `fk_post_coordinator` FOREIGN KEY (`coordinator_id`) REFERENCES `coordinators` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `interactions`
--
ALTER TABLE `interactions`
  ADD CONSTRAINT `fk_interaction_post` FOREIGN KEY (`post_id`) REFERENCES `posts` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_interaction_coordinator` FOREIGN KEY (`coordinator_id`) REFERENCES `coordinators` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `applications`
--
ALTER TABLE `applications`
  ADD CONSTRAINT `fk_application_internship` FOREIGN KEY (`internship_id`) REFERENCES `internships` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_application_student` FOREIGN KEY (`student_id`) REFERENCES `students` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `approvals`
--
ALTER TABLE `approvals`
  ADD CONSTRAINT `fk_approval_reviewer` FOREIGN KEY (`reviewed_by`) REFERENCES `coordinators` (`id`) ON DELETE SET NULL;

--
-- Constraints for table `evaluations`
--
ALTER TABLE `evaluations`
  ADD CONSTRAINT `fk_evaluation_placement` FOREIGN KEY (`placement_id`) REFERENCES `placements` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `internships`
--
ALTER TABLE `internships`
  ADD CONSTRAINT `fk_internship_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`),
  ADD CONSTRAINT `fk_internship_company` FOREIGN KEY (`company_id`) REFERENCES `companies` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `placements`
--
ALTER TABLE `placements`
  ADD CONSTRAINT `fk_placement_application` FOREIGN KEY (`application_id`) REFERENCES `applications` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_placement_company` FOREIGN KEY (`company_id`) REFERENCES `companies` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_placement_coordinator` FOREIGN KEY (`coordinator_id`) REFERENCES `coordinators` (`id`) ON DELETE SET NULL,
  ADD CONSTRAINT `fk_placement_internship` FOREIGN KEY (`internship_id`) REFERENCES `internships` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_placement_student` FOREIGN KEY (`student_id`) REFERENCES `students` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `progress_reports`
--
ALTER TABLE `progress_reports`
  ADD CONSTRAINT `fk_report_placement` FOREIGN KEY (`placement_id`) REFERENCES `placements` (`id`) ON DELETE CASCADE;

--
-- Constraints for table `saved_internships`
--
ALTER TABLE `saved_internships`
  ADD CONSTRAINT `fk_saved_internship` FOREIGN KEY (`internship_id`) REFERENCES `internships` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_saved_student` FOREIGN KEY (`student_id`) REFERENCES `students` (`id`) ON DELETE CASCADE;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
