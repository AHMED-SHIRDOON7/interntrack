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
| `coordinator` | Coordinator (Placement Agency) | No – seeded accounts only | Verifies students & companies, approves placements, monitors progress, manages categories & announcements, issues certificates, views reports |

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
11. **Notifications & Announcements** – automatic notifications for every event; coordinator posts announcements to all / students / companies.
12. **Reports & Dashboard** – per-role dashboards; coordinator reports with charts (placements per category, per company, status distribution, monthly trend) and PDF export.

## 3. Database (13 tables)

Database name: `internship_db`. **ALL tables now exist in MySQL** (15 Dec 2026): run order `database/01_approvals_placements_announcements.sql` then `database/02_full_schema.sql` (13 tables, 15 foreign keys, seed). An older database that still has `api_tokens`: run `database/03_remove_api_tokens.sql` (17 Dec 2026, login switched to JWT — no token table). `database/02_core_tables.sql` is SUPERSEDED – do not run it.

**Photos (every actor has a profile picture AND a Facebook-style cover photo):** `coordinators.photo, cover_photo` · `students.photo, cover_photo` · `companies.logo, cover_photo`. Extra columns: students `date_of_birth, address`; internships `cover_image`; applications `attach_cv`; progress_reports `attachment`; announcements `image`; notifications `ref_id`; most tables `updated_at`. Files are stored on the server under `uploads/{avatars|covers|logos|cv|internships|announcements|reports}/` and the DB keeps the relative path; API responses return a full URL in `*_url` keys (e.g. `photo_url`, `cover_photo_url`).

**Real seed accounts (MySQL):** `alta@gmail.com / 123` exists as coordinator, student AND company (pick the role at login) · `coordinator@agency.so / admin123` · `student@internship.so / password123` · `company@internship.so / password123`. 8 categories, 1 announcement. All other tables are empty – data is created through the app.

All tables have `id INT PK AUTO_INCREMENT` and `created_at TIMESTAMP` unless noted.

1. **coordinators**: full_name, email (unique), phone, password_hash, position, photo, status(active|blocked)
2. **students**: full_name, email (unique), phone, password_hash, gender, institution, faculty, department, level (1–6), gpa (0–4), skills (comma text), bio, cv_file, photo, status(pending|verified|blocked)
3. **companies**: company_name, contact_person, email (unique), phone, password_hash, industry, address, website, description, logo, status(pending|approved|blocked)
4. **categories**: name, icon (Material icon key, e.g. `computer`), color (hex), is_active
5. **internships**: company_id FK, category_id FK, title, description, requirements, location, work_type(onsite|remote|hybrid), slots, duration_weeks, start_date, deadline, is_featured, status(open|closed)
6. **applications**: student_id FK, internship_id FK, cover_letter, status(pending|shortlisted|interview|selected|rejected|withdrawn), interview_date DATETIME, interview_location, interview_note, company_note, applied_at, updated_at. UNIQUE(student_id, internship_id)
7. **placements**: application_id FK UNIQUE, student_id FK, internship_id FK, company_id FK, coordinator_id FK NULL (approved_by), workplace_supervisor, start_date, end_date, status(pending_approval|ongoing|completed|terminated|rejected), coordinator_note, certificate_no NULL, certificate_date NULL
8. **progress_reports**: placement_id FK, week_no, report_date, tasks, skills_learned, challenges, hours, status(submitted|approved|needs_revision), company_comment, coordinator_comment. UNIQUE(placement_id, week_no)
9. **evaluations**: placement_id FK UNIQUE, punctuality, teamwork, technical_skills, communication, attitude (each 1–5), overall_score (% = avg/5*100), recommendation(highly_recommended|recommended|not_recommended), comments
10. **saved_internships**: student_id FK, internship_id FK, UNIQUE pair
11. **notifications**: user_type(student|company|coordinator), user_id, title, message, type(application|placement|progress|evaluation|account|announcement), is_read
12. **announcements**: coordinator_id FK, title, body, audience(all|students|companies)
13. **approvals**: entity_type(student|company|placement), entity_id, status(pending|approved|rejected), note, reviewed_by (coordinators.id), reviewed_at, updated_at – one row per approval request; it is the audit trail behind the student/company/placement status fields. announcements also has `is_pinned` and `updated_at`; placements also has `updated_at`.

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
- PUT `/profile` (role-specific fields) · PUT `/profile/password` {current_password, new_password}
- POST `/profile/photo` · POST `/student/cv` (multipart in PHP; mock stores the file name)

**Dashboard / notifications / announcements**
- GET `/dashboard` (role-specific counts, incl. unread_notifications)
- GET `/notifications` · PUT `/notifications/{id}/read` · PUT `/notifications/read-all`
- GET `/announcements` (filtered by audience) · POST `/announcements` · DELETE `/announcements/{id}` (coordinator)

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
- POST `/student/cv` (PDF) · POST `/internships/{id}/cover` (company owner) · POST `/announcements/{id}/image` (coordinator) · POST `/progress/{id}/attachment` (student owner)
- DELETE `/internships/{id}/cover` (company owner) · DELETE `/announcements/{id}/image` (coordinator)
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
- Extra JSON keys: approvals rows → `reviewer_name, is_latest, display_name, subtitle, email, photo, entity_status` (+ placement: `student_id, company_id, internship_title, company_name, category_icon, category_color`), detail adds `entity`; user/me → `approval_status, approval_note`; placements → `updated_at, approval_id, approval_status, approval_note`; announcements → `is_pinned, updated_at, coordinator_name`.
- GET `/my/approvals` (student or company: their own approval history, incl. placements)
- Approval rows are created automatically: student registers (student), company registers (company), company selects an applicant (placement).

**Placements (module) – extra**
- PUT `/placements/{id}` {start_date, end_date, workplace_supervisor} (company owner while pending/ongoing; coordinator any time)
- DELETE `/placements/{id}` (coordinator; only `rejected` placements; also removes its approvals, reports and evaluation)
- PUT `/placements/{id}`: at least one key (422); end_date after start_date (422); workplace_supervisor ≤ 120 chars; company not owner → 403; company on completed/terminated/rejected → 409.

**Announcements (module) – extra**
- GET `/announcements/{id}` (403 if not for the caller's audience) · PUT `/announcements/{id}` {title, body, audience, is_pinned} (coordinator; any subset, 422 if empty) · POST also accepts `is_pinned` · pinned first, then newest · create/update notify the audience (pin-only changes do not)

**Coordinator management**
- GET `/coordinator/students?status=&q=` · PUT `/coordinator/students/{id}/status` {verified|blocked}
- GET `/coordinator/companies?status=&q=` · PUT `/coordinator/companies/{id}/status` {approved|blocked}
- GET `/reports/summary` (by_category, by_company, by_status, monthly)

## 6. Design system

- **Brand colors (UI chrome):** Primary `#1565C0` (blue), Secondary `#F59E0B` (amber). Neutrals for backgrounds/text. Error red only for errors & destructive actions.
- **Category palette (vibrant accents, used only for category icons, chips, card accents and charts):**
  IT `#6366F1`, Finance `#10B981`, Health `#EC4899`, Engineering `#F97316`, Telecom `#0EA5E9`, NGO/Social `#8B5CF6`, Media/Marketing `#F43F5E`, Education `#14B8A6`.
- **Light & dark mode** (Light / Dark / System, saved). Dark: background `#0B1220`, surface `#151E2E`.
- **Typography:** Poppins (google_fonts). Rounded corners 20 cards / 14 inputs; soft shadows; glassy gradient hero cards.
- **Motion (flutter_animate + built-in):** Hero animation from card to detail, fade/slide page transitions, staggered list entrance, animated counters on stats, animated progress rings, shimmer skeletons, bouncy press effect on cards/buttons, animated bottom nav indicator.
- **Splash:** ONE screen only – animated logo + app name + thin loading bar for ~1 second, then auto-continues; tapping anywhere ("Tap to continue") skips immediately. No onboarding slides.
- **App shell (all roles):** AppBar (title + subtitle, notification bell with badge, avatar menu), bottom NavigationBar, Navigation Drawer (gradient header with avatar, name, email, role badge; role menu; Announcements; Settings; dark-mode switch; About; Logout).
- **UI language:** ENGLISH ONLY. Every visible text (labels, buttons, hints, validation messages, snackbars, dialogs, empty states, notifications, mock data, PDF certificate, API messages) is in clear professional English. No Somali text anywhere in the app.

## 7. Screens

**Common:** Splash · Login (role segmented control; test-account chips in mock mode) · Register Student (stepper: account → education → skills/CV) · Register Company (stepper) · Pending-verification banner/screen · Notifications (grouped Today / Earlier, swipe to mark read) · Announcements · Profile view · Edit profile · Change password · Settings · About.

**Student** (nav: Home · Explore · Applications · My Internship):
Home (greeting, profile-completion card, announcement banner, category grid with colored icons, Featured swipeable carousel with page indicator, Newest list) · Explore (search, filter bottom sheet, category chips, sort) · Category page · Internship detail (Hero header with category color, company card, info chips, description, requirements, Save + Apply sticky bar) · Apply sheet · Saved · Applications (status tabs, timeline incl. interview card with date/location) · My Internship (progress ring, company & workplace supervisor, weekly reports list, add/edit report, evaluation card, certificate card with Download/Share PDF) · CV screen.

**Company** (nav: Dashboard · Vacancies · Applicants · Interns):
Dashboard (stat cards, applicants-per-vacancy chart, quick actions) · Vacancies list + create/edit form (category picker with icons) · Applicants pipeline (tabs: New, Shortlisted, Interview, Selected, Rejected) · Applicant profile (skills, GPA, institution, CV, cover letter) with actions · Schedule-interview sheet (date + time pickers, location/link, note) · Interns list · Placement detail (set workplace supervisor, review weekly reports, evaluate with 5 sliders + recommendation, mark completed/terminated).

**Coordinator** (nav: Dashboard · Approvals · Placements · Reports; drawer adds Students, Companies, Categories, Announcements):
Dashboard (stat cards, charts, alerts: pending approvals, inactive placements) · Approvals center (tabs: Students, Companies, Placements – approve/reject with note) · Placements monitor (filters, "no report 7+ days" flag) · Placement detail (comment on reports, complete, issue certificate) · Students management · Companies management · Categories CRUD (icon picker + color picker) · Announcements CRUD · Reports (charts + export PDF).

## 8. Mock data (seed)

- Test accounts: `coordinator@agency.so / admin123`, `student@internship.so / password123`, `company@internship.so / password123` (all active/verified/approved), plus 1 pending student and 1 pending company.
- 8 categories (Section 6), 6 fictional Somali companies, 12 students from several universities, 15 internships across categories (3 featured, 1 expired, 1 closed), applications in every status (incl. 2 interviews scheduled), placements: 1 pending_approval, 2 ongoing (with progress reports in all statuses), 1 completed with evaluation and certificate, notifications and 3 announcements.
- Mock state lives in memory (resets on restart), ~400 ms delay, enforces every rule in Section 4.
