# InternTrack – Project Specification (v2)

**Project:** Design and Implementation of Mobile App Internship Placement and Tracking System
**Stack:** Flutter (mobile) · PHP REST API · MySQL
**Concept:** Students want work experience, companies want interns (unpaid internship), and a
**Placement Agency** is the middleman that verifies both sides, approves placements and monitors progress.
This file is the single source of truth. Frontend is built first on MOCK DATA, then the real PHP/MySQL backend.

---

## 1. Roles (exactly 3)

| Role key | Name in UI | Can register in app? | Description |
|---|---|---|---|
| `student` | Student | Yes – starts `pending`, coordinator verifies | Searches, saves, applies, attends interview, submits weekly progress reports, sees evaluation, downloads certificate |
| `company` | Company | Yes – starts `pending`, coordinator approves | Posts vacancies, reviews applicants, schedules interviews, selects interns, reviews weekly reports, evaluates |
| `coordinator` | Coordinator (Placement Agency) | No – seeded accounts only | Verifies students & companies, approves placements, monitors progress, manages categories & posts (Facebook-style feed), issues certificates, views reports |

- Agency name is configurable in one place: `AppConfig.agencyName` (default: "Placement Agency").
- A `pending` user CAN log in, but sees a banner and cannot act (student cannot apply, company cannot post) until verified/approved. A `blocked` user cannot log in.
- There is NO academic supervisor role. The company's workplace supervisor is just a text field on the placement.

## 2. Modules (12)

1. **Authentication** – login with role selector (Student / Company / Coordinator), register student, register company, logout (confirm), change password.
2. **Student Profile & CV** – photo, personal info, institution (university the student comes from), faculty, department, level, GPA, skills (chips), bio, CV upload (PDF), profile-completion %.
3. **Company Management** – logo, company info, contact person, industry, address, website, description; approval by coordinator.
4. **Categories** – internship fields, each with icon + color (coordinator CRUD).
5. **Internship Vacancies** – company CRUD: title, category, description, requirements, location, work type, slots, duration, start date, deadline, status open/closed; coordinator can mark `featured`.
6. **Search & Discovery** – search, filters (category, location, work type), featured carousel, newest list, category pages, saved/bookmarked internships.
7. **Applications & Interviews** – apply with cover letter (+CV), status pipeline, interview scheduling (date/time, location/online link, note), withdraw.
8. **Placement Management** – company selects applicant ⇒ placement `pending_approval` ⇒ coordinator approves (⇒ `ongoing`) or rejects; company sets workplace supervisor; completion/termination.
9. **Progress Tracking** – weekly progress reports by student; company reviews (approve / needs revision + comment); coordinator comments & monitors (flags placements with no report for 7+ days).
10. **Evaluation & Certificate** – company evaluates on 5 criteria (1–5); coordinator issues certificate (certificate_no) for completed placements with an evaluation; student downloads/shares certificate PDF.
11. **Notifications & Posts** – automatic notifications for every event; Facebook-style **Posts** (the former announcements): coordinators publish to everyone / students / companies (optional image, pin); everyone who can see a post reacts (like / love / care) and comments; students and companies follow coordinators (followers get a notification for new posts); public coordinator profile with bio, followers, posts and a blue verified badge.
12. **Reports & Dashboard** – per-role dashboards; coordinator reports with charts (placements per category, per company, status distribution, monthly trend) and PDF export.

## 3. Database (14 tables)

Database name: `internship_db`. **ALL tables now exist in MySQL** (15 Dec 2026): run order `database/01_approvals_placements_announcements.sql` then `database/02_full_schema.sql` (14 tables, 17 foreign keys, seed). Upgrading an older database: `database/03_remove_api_tokens.sql` (17 Dec 2026, login switched to JWT — no token table), then `database/04_posts_interactions.sql` (announcements → posts, new `interactions`, `coordinators.bio`, notification type `post`), then `database/05_password_reset.sql` (17 Dec 2026: reset columns below; still 14 tables). `database/02_core_tables.sql` is SUPERSEDED – do not run it.

**Photos (every actor has a profile picture AND a Facebook-style cover photo):** `coordinators.photo, cover_photo` · `students.photo, cover_photo` · `companies.logo, cover_photo`. Extra columns: students `date_of_birth, address`; internships `cover_image`; applications `attach_cv`; progress_reports `attachment`; posts `image`; coordinators `bio`; notifications `ref_id`; most tables `updated_at`. **Password reset** (students, companies, coordinators): `reset_code_hash VARCHAR(255) NULL` (password_hash of the 6-digit code; after a right code: of the reset token's nonce), `reset_expires DATETIME NULL` (Mogadishu time), `reset_attempts TINYINT NOT NULL DEFAULT 0` — never returned by the API. Files are stored on the server under `uploads/{avatars|covers|logos|cv|internships|posts|reports}/` and the DB keeps the relative path; API responses return a full URL in `*_url` keys (e.g. `photo_url`, `cover_photo_url`).

**Real seed accounts (MySQL):** `alta@gmail.com / 123` exists as coordinator, student AND company (pick the role at login) · `coordinator@agency.so / admin123` · `student@internship.so / password123` · `company@internship.so / password123`. 8 categories, 1 post (by coordinator@agency.so; Hodan follows that coordinator, likes and comments on the post). All other tables are empty – data is created through the app.

All tables have `id INT PK AUTO_INCREMENT` and `created_at TIMESTAMP` unless noted.

1. **coordinators**: full_name, email (unique), phone, password_hash, position, bio (public profile), photo, cover_photo, status(active|blocked)
2. **students**: full_name, email (unique), phone, password_hash, gender, institution, faculty, department, level (1–6), gpa (0–4), skills (comma text), bio, cv_file, photo, status(pending|verified|blocked)
3. **companies**: company_name, contact_person, email (unique), phone, password_hash, industry, address, website, description, logo, status(pending|approved|blocked)
4. **categories**: name, icon (Material icon key, e.g. `computer`), color (hex), is_active
5. **internships**: company_id FK, category_id FK, title, description, requirements, location, work_type(onsite|remote|hybrid), slots, duration_weeks, start_date, deadline, is_featured, status(open|closed)
6. **applications**: student_id FK, internship_id FK, cover_letter, status(pending|shortlisted|interview|selected|rejected|withdrawn), interview_date DATETIME, interview_location, interview_note, company_note, applied_at, updated_at. UNIQUE(student_id, internship_id)
7. **placements**: application_id FK UNIQUE, student_id FK, internship_id FK, company_id FK, coordinator_id FK NULL (approved_by), workplace_supervisor, start_date, end_date, status(pending_approval|ongoing|completed|terminated|rejected), coordinator_note, certificate_no NULL, certificate_date NULL
8. **progress_reports**: placement_id FK, week_no, report_date, tasks, skills_learned, challenges, hours, status(submitted|approved|needs_revision), company_comment, coordinator_comment. UNIQUE(placement_id, week_no)
9. **evaluations**: placement_id FK UNIQUE, punctuality, teamwork, technical_skills, communication, attitude (each 1–5), overall_score (% = avg/5*100), recommendation(highly_recommended|recommended|not_recommended), comments
10. **saved_internships**: student_id FK, internship_id FK, UNIQUE pair
11. **notifications**: user_type(student|company|coordinator), user_id, title, message, type(application|placement|progress|evaluation|account|post), ref_id, is_read
12. **posts** (the former announcements, renamed 17 Dec 2026 – rows, columns and image kept): coordinator_id FK (CASCADE), title (optional headline), body (the post text, API key `text`), image, audience(all|students|companies), is_pinned, updated_at. Indexes: audience, coordinator_id, (is_pinned, created_at)
13. **approvals**: entity_type(student|company|placement), entity_id, status(pending|approved|rejected), note, reviewed_by (coordinators.id), reviewed_at, updated_at – one row per approval request; it is the audit trail behind the student/company/placement status fields. placements also has `updated_at`.
14. **interactions**: type(like|love|care|comment|follow), user_type(student|company|coordinator), user_id, post_id FK posts NULL (CASCADE; NULL for follow), coordinator_id FK coordinators NULL (CASCADE; follow only), comment_text (comment only), created_at, updated_at. Indexes (post_id, type), (coordinator_id, type), (user_type, user_id). One table for reactions, comments and follows; "one reaction per user per post" and "one follow per user per coordinator" are enforced by the API (in a transaction).

*No session/token table:* login tokens are stateless JWTs (section 5 "Authentication"); the former `api_tokens` table was dropped.

## 4. Business rules

- Students cannot apply if: not verified, internship closed, deadline passed, already applied (not withdrawn), or already have a placement in `pending_approval`/`ongoing`.
- Company actions on applications: pending → shortlisted → interview (requires interview_date + location) → selected; or rejected at any open step. Only `pending`/`shortlisted` can be withdrawn by the student.
- `selected` ⇒ create placement `pending_approval` (start = internship start_date or today, end = start + duration_weeks) and notify coordinator.
- Coordinator approves ⇒ placement `ongoing`; student's other open applications become `withdrawn`; when accepted placements reach `slots`, internship becomes `closed`. Reject ⇒ placement `rejected`, application `rejected`, with coordinator_note.
- Progress reports: only for `ongoing` placements; one per week_no; `approved` reports are locked; editing a `needs_revision` report sets it back to `submitted`.
- Progress % = approved reports / duration_weeks × 100 (max 100).
- Evaluation only by the placement's company, once (can be updated). Certificate only when placement `completed` AND evaluation exists; certificate_no format `ITP-YYYY-0001`.
- Every event creates a notification for the affected user(s). Coordinators are notified of new registrations and selections.
- **Notification targets:** every notification carries `ref_id` and opens what it is about when tapped (and is marked read):
  `application` → that application (student: application screen, company: applicant detail; "Internship featured" → that vacancy; coordinator "New internship" → Internships) ·
  `placement` → student: My Internship, company / coordinator: placement detail · `progress` (ref_id = placement id) → the placement with the "Week N" report from the message opened ·
  `evaluation` (new evaluation, certificate issued / ready) → the placement (evaluation + certificate) · `account` → student / company: Home; coordinator ("New student" / "New company") → Approvals on the Students / Companies list · `post` → that post.
- **Password reset (forgot password, 6-digit e-mail code):** POST `/auth/forgot` {email, role} ALWAYS answers 200 "If this email is registered, a code has been sent" (unknown, blocked or wrong-role e-mails get the same answer and no mail). For a real account: random 6-digit code, only `password_hash(code)` stored, expires in **10 minutes**, attempts = 0, e-mailed (HTML + plain text: "Your InternTrack code is 123456. It expires in 10 minutes. If you didn't ask for this, ignore this email."). Max **1 code per 60 s** per account (a second request inside 60 s gets the same answer, no new mail). If the mail cannot be sent → 503 "Couldn't send the email, try again later" (reason in the server log `backend/logs/mail_errors.log`). POST `/auth/verify-code`: wrong code → attempts + 1 ("Wrong code. N tries left."); the **5th wrong try cancels the code**; expired → 422 and the code is cleared; a right code is used up and returns a **reset token** = JWT {sub, role, purpose: "reset", nonce, iat, exp = 10 min}. POST `/auth/reset` accepts ONLY a reset token (a login token → 422), works once (the nonce is checked against `reset_code_hash` and the columns are cleared), new password ≥ 6 characters. A reset token is never a login token (every protected endpoint → 401). Mail: PHPMailer (`backend/lib/PHPMailer`, LGPL-2.1) over Gmail SMTP `smtp.gmail.com:587` STARTTLS with `mail_username` / `mail_password` (Google App Password) / `mail_from_name` from `backend/config.local.php`. Test mode: while `backend/logs/mail_test_mode` exists nothing is sent and every mail is appended to `backend/logs/mail_outbox.log` (used by the workflow test; `logs/` is git-ignored and not served). Demo mode (mock): no mail; the code screen shows the code.
- **Time zone:** every timestamp is Africa/Mogadishu (UTC+3, no DST): PHP `date_default_timezone_set('Africa/Mogadishu')`, every PDO session `SET time_zone = '+03:00'`, MySQL server `default-time-zone = '+03:00'` (XAMPP my.ini) so phpMyAdmin / CLI show the same time; SQL scripts start with `SET time_zone = '+03:00'`.
- **Posts:** only coordinators create posts; only the coordinator who wrote a post edits, pins / unpins, changes the image or deletes it (others 403; deleting removes its reactions and comments). Students see audience `all` + `students`, companies `all` + `companies`, coordinators everything (403 on a single post / reaction / comment outside the caller's audience). Feed order: pinned first, then newest. Pin-only changes do not mark a post as edited.
- **Reactions:** like | love | care, max ONE per user per post: the same type again removes it, another type replaces it. Any logged-in user who can see the post (coordinators too).
- **Comments:** any logged-in user who can see the post (≤ 1000 chars). The author edits / deletes own comments; the coordinator who owns the post can delete (not edit) any comment on it.
- **Follow:** students and companies follow / unfollow a coordinator (toggle; one row per user per coordinator); coordinators cannot follow (403).
- **Post notifications:** a new post notifies the author's followers inside the audience (not blocked), type `post`, ref_id = post id. A new comment notifies the post's coordinator (not for own comments). Reactions are grouped: ONE unread "New reactions on your post" notification per post, updated in place ("Hodan and 3 others reacted to your post") instead of one per reaction. Every coordinator shows a blue verified badge.

## 5. API (mock and PHP must match exactly)

Response shape always: `{ "success": bool, "message": string, "data": any }`. Auth: `Authorization: Bearer <token>`.

**Authentication (JWT, stateless — nothing stored in the database)**
- The token returned by login / register is a **JWT signed with HS256** (plain PHP, `backend/core/jwt.php`): payload `{ sub: user id, role: "student"|"company"|"coordinator", iat, exp }`, valid **7 days** (`config.php` `token_days`).
- Secret key: `backend/config.local.php` (`jwt_secret`, git-ignored; template `backend/config.local.example.php`). If the file is missing the API creates it with a random 128-hex-character secret on the first request (or stops with a clear setup message if it cannot write it). Changing the secret signs everybody out.
- Every protected request: verify signature (only `alg: HS256`), `exp`, then load the account from `students` / `companies` / `coordinators` by `sub` → must exist and not be `blocked`. Missing, malformed, tampered or expired token, or a deleted / blocked account → **401** `"Session expired, please sign in again"`. Wrong role for the endpoint → 403.
- POST `/auth/logout` just returns success (nothing to delete server-side); the app forgets the token. On any 401 the app clears the saved token, shows "Session expired, please sign in again" and returns to Login.
- Consequence of stateless tokens: blocking takes effect on the next request (the account check), but a password change does not sign out other devices — their tokens stay valid until `exp` (max 7 days).
A JSON body that cannot be parsed → 422 "Invalid JSON body …".

**Server**
- GET `/health` (no auth) → {app, version, database: "OK", server_time, base_url} — used by the app's "Test connection" (Settings → Server URL)

**Auth & profile**
- POST `/auth/login` {email, password, role} → {token, user}
- POST `/auth/register/student` · POST `/auth/register/company` → {token, user}
- POST `/auth/logout` · GET `/auth/me`
- POST `/auth/forgot` {email, role} → 200 always the same message (503 if the mail could not be sent) · POST `/auth/verify-code` {email, role, code} → {reset_token, expires_in: 600} (422 wrong / expired / cancelled) · POST `/auth/reset` {reset_token, new_password} → {email, role} (422 invalid / used / expired token or short password). No Authorization header; rules in Section 4 "Password reset".
- PUT `/profile` (role-specific fields) · PUT `/profile/password` {current_password, new_password}
- POST `/profile/photo` · POST `/student/cv` (multipart in PHP; mock stores the file name)

**Dashboard / notifications**
- GET `/dashboard` (role-specific counts, incl. unread_notifications). Coordinator: students, pending_students, companies, pending_companies, open_internships, pending_placements, pending_approvals, ongoing_placements, completed_placements, inactive_placements, certificates_issued, certificates_ready, pending_reports (submitted weekly reports), posts. Company: vacancies, open_vacancies, applicants, new_applicants, interviews, interns, pending_placements, pending_reports, applicants_per_vacancy. Student: applications, open_applications, interviews, saved, placement_status, placement_id, progress_percent, profile_completion.
- GET `/notifications` · PUT `/notifications/{id}/read` · PUT `/notifications/read-all`

**Categories**
- GET `/categories` (with open_internships count) · POST `/categories` · PUT `/categories/{id}` · DELETE `/categories/{id}` (coordinator)

**Internships**
- GET `/internships?q=&category_id=&work_type=&location=&featured=1&sort=newest|deadline` (open + not expired; includes company_name, company_logo, category name/icon/color, applicants, remaining_slots, is_saved, my_application_status)
- GET `/internships/{id}`
- GET `/company/internships` · POST `/internships` · PUT `/internships/{id}` · PUT `/internships/{id}/status` · DELETE `/internships/{id}` (company owner)
- PUT `/internships/{id}/feature` {is_featured} (coordinator)
- GET `/student/saved` · POST `/internships/{id}/save` · DELETE `/internships/{id}/save`

**Applications**
- POST `/internships/{id}/apply` {cover_letter, attach_cv}
- GET `/student/applications` · PUT `/applications/{id}/withdraw`
- GET `/company/applications?internship_id=&status=` · GET `/applications/{id}`
- PUT `/applications/{id}/status` {status, interview_date?, interview_location?, interview_note?, company_note?}

**Placements & progress**
- GET `/placements?status=&company_id=&inactive=1&q=` (filtered by role; `inactive=1` = ongoing with no report for 7+ days; `q` searches student, internship, company, institution) · GET `/placements/{id}` (incl. progress_reports, evaluation, student, company)
- PUT `/placements/{id}/approve` · PUT `/placements/{id}/reject` {note} (coordinator)
- PUT `/placements/{id}/supervisor` {workplace_supervisor} (company)
- PUT `/placements/{id}/status` {completed|terminated} (company or coordinator)
- GET `/placements/{id}/progress` · POST `/placements/{id}/progress` (student)
- PUT `/progress/{id}` (student edit) · PUT `/progress/{id}/review` {status, comment} (company) · PUT `/progress/{id}/comment` {comment} (coordinator)
- POST `/placements/{id}/evaluate` (company) · POST `/placements/{id}/certificate` (coordinator)

**Uploads (multipart/form-data, field `file`; max 5 MB images jpg/png/webp, 10 MB PDF)**
- POST `/profile/photo` · POST `/profile/cover` (any role; company photo = logo) · DELETE `/profile/photo` · DELETE `/profile/cover`
- POST `/student/cv` (PDF) · POST `/internships/{id}/cover` (company owner) · POST `/posts/{id}/image` (post owner) · POST `/progress/{id}/attachment` (student owner)
- DELETE `/internships/{id}/cover` (company owner) · DELETE `/posts/{id}/image` (post owner)
- Returns the updated object with `*_url`. Old file is deleted when replaced.
- Every file key gets a full URL next to it: `photo_url, cover_photo_url, logo_url, cv_file_url, cover_image_url, image_url, attachment_url, company_logo_url, student_photo_url, student_cv_url`; companies (and company users) also get `photo_url` (= logo). Notifications carry `ref_id` (id of the related application / placement / internship / account).

**Profiles (public views)**
- GET `/companies/{id}` (any role: company page + its open `internships`; email/phone hidden from non-coordinators)
- GET `/coordinator/students/{id}` (coordinator any student; company only a student who applied to it)
- GET `/coordinator/internships?q=&status=&featured=1` (coordinator: every internship incl. closed/expired, featured first)

**Approvals (module)**
- GET `/approvals?entity_type=&status=&q=` (coordinator; each row includes the entity's display name/details) · GET `/approvals/{id}`
- PUT `/approvals/{id}` {status: approved|rejected|pending, note} (coordinator) – updates the approval row AND the entity: approved: student→verified, company→approved, placement→ongoing; rejected: student/company stay pending and see the note, placement→rejected (same rules as Section 4) and notifies the owner
- DELETE `/approvals/{id}` (coordinator; only approved/rejected rows – history clean-up)
- Rules: only the latest row of an entity can be changed (else 409); same status again → 409; `rejected` needs a note (422); a blocked account cannot be changed here (409); a placement can be reopened (`pending`) only from `rejected` and only if the student is free and slots remain (409). GET `/approvals/{id}`: coordinator, or the student/company it concerns.
- Extra JSON keys: approvals rows → `reviewer_name, is_latest, display_name, subtitle, email, photo, entity_status` (+ placement: `student_id, company_id, internship_title, company_name, category_icon, category_color`), detail adds `entity`; user/me → `approval_status, approval_note`; placements → `updated_at, approval_id, approval_status, approval_note`; coordinator user/me → `bio, verified: true`.
- GET `/my/approvals` (student or company: their own approval history, incl. placements)
- Approval rows are created automatically: student registers (student), company registers (company), company selects an applicant (placement).

**Placements (module) – extra**
- PUT `/placements/{id}` {start_date, end_date, workplace_supervisor} (company owner while pending/ongoing; coordinator any time)
- DELETE `/placements/{id}` (coordinator; only `rejected` placements; also removes its approvals, reports and evaluation)
- PUT `/placements/{id}`: at least one key (422); end_date after start_date (422); workplace_supervisor ≤ 120 chars; company not owner → 403; company on completed/terminated/rejected → 409.

**Posts (Facebook-style; replaces Announcements)** — rules in Section 4
- GET `/posts?page=1&per_page=10&coordinator_id=` (per_page 1–50) → `{items, page, per_page, total, has_more}`; pinned first, then newest; caller's audience only
- Post JSON: `id, coordinator_id, coordinator {type, id, name, photo_url, position, verified: true}, title, text, image, image_url, audience, pinned (bool), created_at, updated_at, edited, reactions {like, love, care}, reaction_count, my_reaction (null|like|love|care), comment_count, is_following, is_mine`
- GET `/posts/{id}` · POST `/posts` {text, title?, audience?=all, pinned?} (coordinator → 201, followers notified) · PUT `/posts/{id}` {text?, title?, audience?, pinned?} (owner; 422 if empty) · DELETE `/posts/{id}` (owner) · POST `/posts/{id}/pin` (owner; toggles → "Post pinned to the top" / "Post unpinned")
- POST `/posts/{id}/react` {type: like|love|care} → the updated post; message "Reaction added" / "Reaction changed" / "Reaction removed" · GET `/posts/{id}/reactions` → `{reactions {like, love, care}, total, items [{id, type, user, created_at}]}` (newest first)
- GET `/posts/{id}/comments` (oldest first) → `[{id, post_id, user {type, id, name, photo_url, verified}, text, created_at, updated_at, edited, can_edit, can_delete}]` · POST `/posts/{id}/comments` {text} → 201 · PUT `/comments/{id}` {text} (author) · DELETE `/comments/{id}` (author or the post's coordinator)
- GET `/coordinators/{id}/public?per_page=` (any role; 404 if blocked/unknown) → `{id, full_name, position, bio, photo, photo_url, cover_photo, cover_photo_url, cover_url, verified: true, follower_count, post_count, is_following, is_me, can_follow, posts [first page, caller's audience], has_more_posts, created_at}`
- POST `/coordinators/{id}/follow` (student | company; toggle) → `{coordinator_id, is_following, follower_count}`; message "You are now following …" / "You unfollowed …"
- PUT `/profile` (coordinator) also accepts `bio` (≤ 1000)

**Coordinator management**
- GET `/coordinator/students?status=&q=` · PUT `/coordinator/students/{id}/status` {verified|blocked}
- GET `/coordinator/companies?status=&q=` · PUT `/coordinator/companies/{id}/status` {approved|blocked}
- GET `/reports/summary` (by_category, by_company, by_status, monthly)

## 6. Design system

ONE calm colour system: every colour lives in `lib/theme/app_theme.dart` (`AppColors`, `AppTokens` theme extension = `context.tokens`, `AppTheme`). Screens use `colorScheme` / `context.tokens` only — no hex values or `Colors.*` in screens.
- **Primary (blue):** light `#2563EB`, dark mode `#60A5FA`. ONLY for main buttons, the active tab / nav item, links, icons in stat cards and the top header (header background in dark mode `#1D4ED8` so white text stays readable).
- **Accent (amber) `#F59E0B`:** ONLY for things that need attention — Pending, Interview, Pinned, unread badges, "needs action" counts (amber number / count badge).
- **Status colours (only on small status chips / badges):** Success `#16A34A`, Error `#DC2626`, Pending = amber; withdrawn / closed / expired = grey outline. Chips = 12 % tint + coloured icon and text (dark mode uses the lighter `#4ADE80` / `#F87171` for readability). Error red otherwise only for validation and destructive actions.
- **Neutrals:** light — background `#F8FAFC`, cards `#FFFFFF`, borders `#E2E8F0`, text `#0F172A`, secondary text `#64748B`; dark — background `#0B1220`, cards `#111A2E`, borders `#1E293B`, text `#F1F5F9`, secondary text `#94A3B8`.
- **Cards are plain:** card colour + 1 px border + radius 16, very soft shadow in light mode, none in dark. No gradients, no coloured card backgrounds, no decorative bubbles / circles. Only the top header / greeting area (`HeaderCard`, login / splash / drawer header) is solid primary blue.
- **Category colours** (IT `#6366F1`, Finance `#10B981`, Health `#EC4899`, Engineering `#F97316`, Telecom `#0EA5E9`, NGO/Social `#8B5CF6`, Media/Marketing `#F43F5E`, Education `#14B8A6`; stored in `categories.color`) appear ONLY on the small category icon (`CategoryIconBox`: icon tinted, background = same colour at 12 %). Category chips, cards, headers and charts use the neutral / primary colours.
- **Spacing** 8 / 12 / 16 / 24 (`AppSpace`); radius: cards 16, inputs / buttons 12, chips pill. One font family (Poppins, google_fonts); text sizes: title 18 / 15, body 14, caption 12.
- **Dashboards (all roles, same pattern):** solid blue header (greeting, name, one short line) → "Needs attention" card listing only items with count > 0 (amber count, tap → the right list; otherwise one small "All caught up" line) → 2-column grid of small equal stat cards (blue icon, big number, short label; no arrows, no per-card colours) → "Manage" list (icon + label + chevron).
  Coordinator: attention = student accounts to verify, companies to approve, placements to approve, weekly reports waiting, placements with no report 7+ days, certificates ready; stats = Students, Companies, Open internships, Ongoing placements, Completed, Posts; Manage = Categories, Internships, Posts, Reports (charts are on the Reports tab).
  Company: attention = new applications, interviews scheduled, weekly reports to review; stats = Vacancies, Open vacancies, Applicants, Interviews, Active interns, Awaiting approval; latest post; Manage = Post vacancy, Review applicants, Weekly reports, Posts; applicants-per-vacancy chart.
  Student Home: header, search, attention = interviews scheduled; stats = Applications, Open applications, Saved, Interviews; placement card, profile completion, latest post, categories, Featured, Newest.
- **Light & dark mode** (Light / Dark / System, saved) — both tested at 360 px with text ×1.3.
- **Motion (flutter_animate + built-in):** Hero animation from card to detail, fade/slide page transitions, staggered list entrance, animated counters on stats, animated progress rings, shimmer skeletons, bouncy press effect on cards/buttons, animated bottom nav indicator.
- **Splash:** ONE screen only – animated logo + app name + thin loading bar for ~1 second, then auto-continues; tapping anywhere ("Tap to continue") skips immediately. No onboarding slides.
- **App shell (all roles):** AppBar (title + subtitle, notification bell with badge, avatar menu), bottom NavigationBar, Navigation Drawer (solid blue header with avatar, name, email, role badge; role menu; Posts; Settings; dark-mode switch; About; Logout).
- **UI language:** ENGLISH ONLY. Every visible text (labels, buttons, hints, validation messages, snackbars, dialogs, empty states, notifications, mock data, PDF certificate, API messages) is in clear professional English. No Somali text anywhere in the app.

## 7. Screens

**Common:** Splash · Login (role segmented control; test-account chips in mock mode; "Forgot password?" under the password field, uses the selected role) · Forgot password (3 steps: email → "Send code"; 6 separate digit boxes with auto-advance, backspace back, paste of the whole code, 10:00 countdown, "Resend code" after 60 s; new password + confirm with show/hide → "Reset password" → success dialog → Login with the email filled in) · Register Student (stepper: account → education → skills/CV) · Register Company (stepper) · Pending-verification banner/screen · Notifications (grouped Today / Earlier; tap = mark read + open what it is about (Section 4 "Notification targets"); swipe = mark read) · Posts feed (Facebook-style cards: avatar + name + blue badge + Follow + time + pinned chip, text with See more, image, reaction icons + count, "N comments", Like (long-press: like / love / care picker) and Comment buttons; owner ⋮ edit / pin / delete; comments sheet; reactions sheet; infinite scroll) · Coordinator public profile (cover, photo, name + badge, position, bio, followers, posts, Follow / Following, their posts) · Profile view · Edit profile · Change password · Settings · About.

**Student** (nav: Home · Explore · Applications · My Internship):
Home (blue header, search, Needs attention, stat grid, placement card, profile-completion card, latest-post banner, category grid with colored icons, Featured swipeable carousel with page indicator, Newest list) · Explore (search, filter bottom sheet, category chips, sort) · Category page · Internship detail (category icon (Hero) + title, optional cover image, company card, info chips, description, requirements, Save + Apply sticky bar) · Apply sheet · Saved · Applications (status tabs, timeline incl. interview card with date/location) · My Internship (progress ring, company & workplace supervisor, weekly reports list, add/edit report, evaluation card, certificate card with Download/Share PDF) · CV screen.

**Company** (nav: Dashboard · Vacancies · Applicants · Interns):
Dashboard (blue header, Needs attention, stat grid, latest post, Manage list, applicants-per-vacancy chart) · Vacancies list + create/edit form (category picker with icons) · Applicants pipeline (tabs: New, Shortlisted, Interview, Selected, Rejected) · Applicant profile (skills, GPA, institution, CV, cover letter) with actions · Schedule-interview sheet (date + time pickers, location/link, note) · Interns list · Placement detail (set workplace supervisor, review weekly reports, evaluate with 5 sliders + recommendation, mark completed/terminated).

**Coordinator** (nav: Dashboard · Approvals · Placements · Reports; drawer adds Students, Companies, Categories, Internships, Posts):
Dashboard (blue header, Needs attention → Approvals / Placements, stat grid, Manage list) · Approvals center (tabs: Students, Companies, Placements – approve/reject with note) · Placements monitor (filters, "no report 7+ days" flag) · Placement detail (comment on reports, complete, issue certificate) · Students management · Companies management · Categories CRUD (icon picker + color picker) · Posts (composer card, create / edit / pin / delete own posts, optional image; reactions + comments) · Own public profile (View public profile; bio in Edit profile) · Reports (charts + export PDF).

## 8. Mock data (seed)

- Test accounts: `coordinator@agency.so / admin123`, `student@internship.so / password123`, `company@internship.so / password123` (all active/verified/approved), plus 1 pending student and 1 pending company.
- 8 categories (Section 6), 6 fictional Somali companies, 12 students from several universities, 15 internships across categories (3 featured, 1 expired, 1 closed), applications in every status (incl. 2 interviews scheduled), placements: 1 pending_approval, 2 ongoing (with progress reports in all statuses), 1 completed with evaluation and certificate, notifications, 3 posts with reactions + comments, and follows (Hodan and student2 follow coordinator 1, Geeska Tech follows coordinator 2).
- Mock state lives in memory (resets on restart), ~400 ms delay, enforces every rule in Section 4.
