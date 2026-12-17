# InternTrack – Progress checklist (real PHP + MySQL backend)

Resume from the first unticked item. Source of truth: `docs/SPEC.md`.

## Stage 1 – PHP backend (`backend/`, served as `C:\xampp\htdocs\internship_api`)
- [x] core: media URLs (`*_url`), uploads helper, notify(ref_id), JWT auth (no token table — see Stage 8)
- [x] uploads/ folders + `.htaccess` (no PHP execution)
- [x] routes/auth.php – login, register student/company, logout, me, PUT /profile, PUT /profile/password
- [x] routes/uploads.php – photo, cover (POST/DELETE), CV, internship cover, announcement image, report attachment
- [x] routes/dashboard.php – dashboard per role + notifications
- [x] routes/categories.php – CRUD
- [x] routes/internships.php – list/detail/company list/CRUD/status/feature/saved
- [x] routes/applications.php – apply, student list, withdraw, company list, detail, status pipeline
- [x] routes/progress.php – reports list/add/edit/review/comment + evaluate
- [x] routes/coordinator.php – students/companies management + reports summary
- [x] curl test of every endpoint (alta@gmail.com / 123, 3 roles) + test data cleaned up — 203 checks passed (15 Dec 2026)

## Stage 2 – Flutter on the real API
- [x] default = real API; mock kept as "Demo mode" switch (Server URL screen), `GET /health` added
- [x] Server URL setting (Settings + Login link), saved, "Test connection"
- [x] ApiService multipart upload; mock accepts the same upload endpoints
- [x] image_picker (gallery + camera); network images with placeholders

## Stage 3 – Facebook-style profiles
- [x] ProfileHeader (cover + overlapping avatar + camera badge + change/remove sheets)
- [x] own profile for 3 roles
- [x] public views: student (company/coordinator), company page (student/coordinator)

## Stage 4 – Company module
- [x] Dashboard (stats, applicants-per-vacancy chart, quick actions)
- [x] Vacancies CRUD (FAB, form with category picker + cover image, ⋮ menu, detail actions)
- [x] Applicants pipeline (5 tabs with counts) + applicant profile + actions (shortlist / interview sheet / select / reject)
- [x] Interns: placement detail – review reports, evaluate (5 sliders), complete / terminate

## Stage 5 – Coordinator module
- [x] Dashboard (stats, charts, alerts)
- [x] Approvals + Placements on real API
- [x] Students management, Companies management (search/filter, profile, verify/approve, block/unblock)
- [x] Categories CRUD (icon grid + color picker)
- [x] Announcements CRUD with image, audience, pin; Feature/Unfeature internships
- [x] Reports: charts + Export PDF
- [x] Issue certificate

## Stage 6 – Verify
- [x] `flutter analyze` → No issues · `flutter test` → 22 tests passed (incl. new company + coordinator smoke tests at 360 px, text ×1.3, light/dark) · `php -l` on all 19 PHP files → no syntax errors
- [x] full workflow with curl against the real DB: `bash mobile_app/tools/api_workflow_test.sh` → **54 passed, 0 failed**; all test rows/files removed afterwards (15 Dec 2026)
- [x] CLAUDE.md updated

## Stage 7 – Bug-fix round from real-device testing (16 Dec 2026)
- [x] **Stale UI after actions (all roles).** Root cause: every screen reloaded with `setState(() => _future = f)` —
      the arrow returns the Future, Flutter (debug builds) throws "setState() callback argument returned a Future" and the
      screen is never rebuilt, so lists only changed after reopening. Fixed with ONE pattern (`lib/services/data_sync.dart`):
      - `ApiService` fires `DataSync.changed()` after every successful POST / PUT / DELETE / upload (except `/auth/*`);
      - every data screen mixes in `AutoRefresh` (`reloadData()` assigns the new future in a block-body `setState`,
        call sites use `refresh()`), so the current screen, the screens underneath (lists, dashboards, profiles) and the
        bell badge re-fetch by themselves; the screen that made the change refreshes itself and the 250 ms delayed
        auto-refresh is skipped (no double fetch);
      - `FutureView` keeps the old data on screen while re-fetching (thin progress bar, no skeleton flash, scroll kept);
      - pull-to-refresh always calls the server; requests send `Cache-Control: no-cache`, the API answers `no-store`;
      - student Home / company Dashboard refresh also re-reads the account (`/auth/me`: pending → verified banner).
      Screens: announcements, notifications, applicants, application detail, company dashboard, interns, vacancies,
      vacancy detail, approvals (+ detail sheet retry), categories, companies, coordinator dashboard, internships admin,
      placements monitor (+ company picker retry), reports, students, placement detail, company profile, student profile,
      student home, explore, category, internship detail, applications, my internship + placement screen, saved,
      MyApprovalsCard, app shell badge. Regression test: `test/refresh_test.dart`.
- [x] **Wrong timestamps (11 h behind).** MySQL on this PC runs in `America/Los_Angeles`; the PDO connection now runs
      `SET time_zone = '+03:00'` (`config.php` `db_timezone`), PHP uses `Africa/Mogadishu` → `NOW()` and `date()` agree.
      Rows created before the fix keep their old (11 h early) times.
- [x] **Coordinator Announcements.** Role drawer entry + dashboard "Manage" link (list, create / edit / pin / delete,
      optional image); students and companies keep the drawer entry (read only) and the Home banner.

- [x] **BUG 4 – broken full-height "Applied · Interview" card (17 Dec 2026).** It was the sticky bottom bar of
      Internship Detail: a `Container(alignment: center)` inside the bar's Row took the whole screen height and hid the
      internship. New bar keeps its natural height: "Your application" + coloured `StatusChip` + **View application**
      (new `StudentApplicationScreen`: GET /applications/{id} → same card as Applications: timeline, interview card,
      withdraw); can't-apply reasons in a compact bar; Save = bookmark icon top-right in the app bar only. Internship info
      (category icon, title, company + logo, location, deadline) stays visible. Explore / Category / Saved cards already
      use `StatusChip`. Test: `ui_smoke_test` "applied internship" (360 px, text ×1.3, light + dark).

## Stage 8 – Stateless JWT login, `api_tokens` removed (17 Dec 2026)
- [x] `backend/core/jwt.php`: HS256 JWT in plain PHP (hash_hmac sha256 + base64url, `hash_equals`, only `alg` HS256, `exp` checked); payload `{sub, role, iat, exp}`, 7 days
- [x] `auth()` (core/helpers.php) verifies the token, reloads the account from its role table, blocked / deleted / bad token → 401 "Session expired, please sign in again"; login / register return the JWT in the same `token` field; logout just returns success
- [x] secret in `backend/config.local.php` (git-ignored, denied by `.htaccess`, auto-generated on first request); `backend/config.local.example.php` committed
- [x] `database/03_remove_api_tokens.sql` run on the local DB (13 tables); `api_tokens` removed from `02_full_schema.sql` and `internship_db_backup.sql`
- [x] app: on any 401 → token cleared, every screen closed, snackbar "Session expired, please sign in again", Login (also at start-up if the saved token expired); logout = delete token
- [x] tests: workflow test section 12 (no token, garbage, tampered payload/role, tampered signature, `alg: none`, expired with valid signature, blocked user → 401; blocked login → 403) → **73 passed, 0 failed**; `widget_test` "401 = session expired"; `flutter analyze` 0 issues; `flutter test` 28 passed
- Note: stateless → a password change no longer signs out other devices (their token lasts until it expires, max 7 days); blocking still works immediately.

## Stage 9 – Facebook-style Posts replace Announcements (17 Dec 2026)
- [x] DB (still 14 tables): `database/04_posts_interactions.sql` run on the local DB — `announcements` → `posts` (rows / columns / image kept, title optional, FK + indexes renamed), new `interactions` (like / love / care / comment / follow, FKs with CASCADE, indexes (post_id, type), (coordinator_id, type)), `coordinators.bio`, notification type `announcement` → `post`; `01`/`02` schema + `internship_db_backup.sql` updated (fresh install and backup import both tested → 14 tables)
- [x] PHP: `routes/posts.php` (feed with pagination, CRUD + pin owner-only, react toggle / replace in a transaction, reactions list, comments CRUD with permissions, public coordinator profile, follow toggle), builders `posts_json` (batched counts) / `comment_json` / `person_json`, `POST/DELETE /posts/{id}/image` (uploads/posts/), bio in PUT /profile, `verified: true` for coordinators; follower notifications on new posts, comment notification, ONE grouped reaction notification per post
- [x] Mock backend + seed: same endpoints, rules and JSON keys (3 posts, reactions, comments, follows)
- [x] App: Posts feed (drawer for every role, coordinator dashboard link, latest-post banner on student Home and company Dashboard), `PostCard` (avatar, name + blue badge, Follow, time, edited, audience, pinned chip, See more, image, reaction summary, comment count, Like with long-press picker, Comment, owner ⋮), comments sheet (edit / delete per rules), reactions sheet, `PostFormScreen`, `PostDetailScreen` (post notifications open it), `CoordinatorProfileScreen` (cover, photo, badge, position, bio, followers, posts, Follow / Following + their posts), bio in Edit profile, "View public profile" on the coordinator's Profile
- [x] Tests: `widget_test` 4 new post tests (audience / pagination / owner-only, reactions + grouped notification, comments permissions, follow + follower notifications); `ui_smoke_test` posts feed, coordinator profile, post form, post detail + an interaction test (like, long-press picker → Love, add comment, follow) at 360 px, text ×1.3, light + dark → `flutter test` **32 passed**; workflow test section 13 → **155 passed, 0 failed**

## Stage 10 – One calm colour system, dashboards, notification targets, time zone (17 Dec 2026)
- [x] Design (SPEC §6): every colour in `lib/theme/app_theme.dart` (`AppColors`, `AppTokens` / `context.tokens`, `AppSpace`); primary `#2563EB` / dark `#60A5FA`, amber `#F59E0B` only for attention, status chips success / pending / error (12 % tint); neutrals per SPEC; plain cards (1 px border, radius 16, soft shadow light only); no gradients / glass circles / coloured card backgrounds anywhere (hero cards, featured carousel, category / internship / vacancy headers, interview card, notices, latest-post banner, pinned posts, drawer, login, splash, profile cover); category colours only on `CategoryIconBox`; charts use primary + status colours; no `Colors.*` / hex values in screens; PDFs read their colours from `AppColors`
- [x] Dashboards: `HeaderCard` (solid blue) + `NeedsAttention` (amber counts > 0, "All caught up") + small `StatCard` grid (blue icon, no arrows) + `LinkList` "Manage" for coordinator, company and student Home; "Needs attention" opens Approvals on the right list (`ApprovalsTab.focus`) / Placements / Applicants / Interns; GET /dashboard (coordinator) now also returns `pending_reports` and `posts` (PHP + mock)
- [x] Bug: notifications open what they are about (`screens/common/notification_target.dart`, table in SPEC §4): application / placement / progress (+ that week's report sheet) / evaluation + certificate / account → Home or Approvals / post; tap also marks read. Mock notifications now carry the same `ref_id` as PHP (seed too)
- [x] Bug: timestamps were shown ~11 h early in phpMyAdmin — the XAMPP MySQL server ran with `system_time_zone = America/Los_Angeles` (global `SYSTEM`), so every session that did not set its own zone (phpMyAdmin, mysql CLI, SQL scripts) showed / wrote LA time. The API was already right (PDO `SET time_zone='+03:00'` + PHP Africa/Mogadishu; all `created_at` / `updated_at` are TIMESTAMP, stored as UTC). Fix: `default-time-zone = '+03:00'` in `C:\xampp\mysql\bin\my.ini` + `SET GLOBAL time_zone='+03:00'` (active now, no restart needed); SQL scripts 01/02/04 start with `SET time_zone = '+03:00'`; workflow test CLI uses `+03:00`
- [x] Tests: `ui_smoke_test` dashboards (header, needs attention → Approvals lists, stat grid, manage, no gradients; light + dark, 360 px, text ×1.3) + notification targets (every type, student / company / coordinator) → `flutter test` **34 passed**; workflow sections 15 (time zone) + 16 (notification ref_id) → **170 passed, 0 failed**; `flutter analyze` 0 issues

## Stage 11 – Forgot password with a 6-digit e-mail code (17 Dec 2026)
- [x] DB: `database/05_password_reset.sql` (run on the local DB) adds `reset_code_hash`, `reset_expires`, `reset_attempts` to students, companies, coordinators; `02_full_schema.sql` + `internship_db_backup.sql` updated; still **14 tables**; the columns are never returned (`hide_private()`)
- [x] Mail: PHPMailer 7.5.0 src (`backend/lib/PHPMailer`, LGPL-2.1 licence file kept; no Composer), Gmail SMTP 587 STARTTLS, `backend/core/mailer.php` (HTML + plain text); `mail_username` / `mail_password` / `mail_from_name` in the git-ignored `backend/config.local.php` (placeholders in `config.local.example.php`); failures → 503 "Couldn't send the email, try again later" + `backend/logs/mail_errors.log`; test mode = file `backend/logs/mail_test_mode` (mails captured in `mail_outbox.log`); `lib/` and `logs/` blocked from HTTP
- [x] API (`backend/routes/password_reset.php` + mock): POST /auth/forgot (same answer always, 1 code / 60 s), /auth/verify-code (5 wrong → cancelled, expiry, reset JWT purpose "reset" 10 min, one use), /auth/reset; login tokens rejected there, reset tokens rejected everywhere else (`auth()`)
- [x] App: Login "Forgot password?" (selected role) → `screens/auth/forgot_password_screen.dart` (email → 6 code boxes with auto-advance / paste / 10:00 countdown / resend after 60 s → new password + confirm) → Login with the email pre-filled; Demo mode shows the code on the code screen
- [x] Tests: `widget_test` forgot-password rules; `ui_smoke_test` whole flow (paste, wrong code, auto-advance, resend after 60 s, mismatch, success → Login) light + dark at 360 px, text ×1.3; workflow section 17

## Automated workflow test (real API)
`bash mobile_app/tools/api_workflow_test.sh` (Git Bash; Apache + MySQL running). It snapshots the DB, runs the steps below
with curl, then deletes every row and uploaded file it created and restores the seed accounts' photos.

0. GET /health → database OK
1. Login alta@gmail.com / 123 as student, company and coordinator
2. Upload profile photo + cover photo for each role (URLs reachable) + student CV (PDF)
3. Company posts a vacancy + cover image
4. Student applies (CV attached)
5. Company: shortlist → schedule interview → select (placement = pending_approval)
6. Coordinator approves the placement (→ ongoing)
7. Student submits weekly report + image attachment
8. Company approves the report
9. Company evaluates (5 criteria → 92 %) and marks the placement completed
10. Coordinator issues the certificate (ITP-YYYY-0001); student sees the certificate number
11. New student + new company register (pending: cannot apply / post) → coordinator verifies / approves → status changes; photo / cover upload
12. JWT security: `api_tokens` table gone; token = 3 parts, payload role/sub, 7 days; no token / garbage / tampered payload (role → coordinator) / tampered signature / `alg: none` / expired (correctly signed, exp in the past) → 401 "Session expired, please sign in again"; blocked user's token → 401 and login → 403; logout → 200
13. Posts: follow toggle (coordinator 403, unknown 404), student / company cannot post (403), 422 for empty text / bad audience, students-only post → follower notified, non-follower company not; audience filtering (company 403 on the post, not in its feed), pagination, other coordinator cannot edit / pin / delete / change image (403), pin first + not "edited", edit, image upload; reactions: like → same type removes → love replaces (still one row per user), company 403, another coordinator reacts, ONE grouped reaction notification; comments: add (owner notified), company 403, empty 422, edit own, owner cannot edit others (403), other coordinator cannot delete (403), post owner deletes, author deletes own; bio + public profile (verified, is_following, posts by audience); delete post → reactions + comments cascade
14. Company + coordinator dashboards (coordinator has `posts`, `pending_reports`), reports summary (certificates = existing + 1)
15. Time zone: MySQL global time_zone = +03:00; saving an internship (DEFAULT CURRENT_TIMESTAMP), applications.updated_at (PHP NOW()), notifications.created_at, placements.updated_at and the API's saved_at are all within 2 min of Mogadishu "now"
16. Notifications carry the right ref_id: application → application id, placement / evaluation / progress → placement id, no notification without ref_id
17. Forgot password (mail TEST MODE — nothing is sent, codes read from `backend/logs/mail_outbox.log`): unknown / blocked email → same answer, no mail; registered → 6-digit code, mail text, only the hash stored; 2nd request within 60 s → no new mail; invalid role 422; 4 wrong codes → "1 try left", 5th cancels the code (right code then refused); expired code fails; right code → reset token (purpose reset, 10 min), code works once; reset token on /auth/me and /dashboard → 401; login token as reset token → 422; short password 422; reset → 200, token works once, columns cleared; old password 401, new password logs in; reset columns never in API answers

## Manual test checklist (phone / emulator, real API)
Before: XAMPP Apache + MySQL on; phone on the same Wi-Fi; Login → "Server: … · Change" → enter the laptop IP → **Test connection** → Save.

**Student (alta@gmail.com / 123, role Student)**
- [ ] Profile → camera badge → take / choose photo; "Change cover" → cover photo; remove both again
- [ ] Profile → My CV → upload PDF → "Open / download CV"
- [ ] Explore → open a vacancy → tap the company card → company page (cover, logo, open internships)
- [ ] Apply (attach CV) → Applications shows "Pending"
- [ ] After selection + approval: My internship → weekly report with Camera / Gallery / PDF attachment
- [ ] After completion + certificate: download the certificate PDF

**Company (alta@gmail.com / 123, role Company)**
- [ ] Home: blue header, "Needs attention" (new applications, interviews, reports), stat grid, Manage list, "Applicants per vacancy" chart
- [ ] Notification "New progress report" → placement opens with that week's report
- [ ] Vacancies → "+ Post vacancy": category picker grid, cover image, dates → Publish
- [ ] Vacancy ⋮ menu: Edit · Close / Reopen · View applicants · Delete (confirm)
- [ ] Applicants tabs New / Shortlisted / Interview / Selected / Rejected (counts change)
- [ ] Applicant: View full profile, open CV, Shortlist → Interview (date, time, location) → Select ("awaiting coordinator approval") / Reject with note
- [ ] Interns → placement: approve / request revision of a weekly report, Evaluate (5 sliders + recommendation, then "Update evaluation"), Complete / Terminate

**Coordinator (alta@gmail.com / 123, role Coordinator)**
- [ ] Home: blue header, "Needs attention" (amber counts; tap "Companies to approve" → Approvals on Companies), small stat grid, Manage list; light + dark look calm (no gradients)
- [ ] Notifications: tap each one → it opens what it is about (placement / post / Approvals list) and becomes read
- [ ] phpMyAdmin → saved_internships / notifications: created_at shows the same time as the phone (Mogadishu)
- [ ] Approvals: approve the selected placement
- [ ] Drawer → Students / Companies: search, filter, view profile, Verify / Approve, Block (confirm) / Unblock
- [ ] Drawer → Categories: add (icon grid + colour), edit, deactivate, delete a used category → clear "used by N internship(s)" message
- [ ] Drawer → Posts: composer card / New post with image, audience, pin; ⋮ edit, pin / unpin, delete own posts; another coordinator's post has no ⋮ menu
- [ ] Drawer → Internships: star = Feature / Unfeature (company gets a notification)
- [ ] Placements → completed + evaluated placement → Issue certificate
- [ ] Reports: charts + Export PDF / Share

**All roles**
- [ ] After every action (add / edit / delete / approve / block / upload) the screen updates at once, and the list or dashboard behind it is already updated when going back
- [ ] Student with an application (e.g. Interview) → internship detail: normal bottom bar, coloured status chip, "View application" opens the application
- [ ] Dates of new rows (applications, reports, posts, comments, notifications) show the phone's local time
- [ ] Posts as student / company: Follow on a card, Like (tap) and long-press → Love / Care, change and remove the reaction, open "N comments", add / edit / delete own comment, tap the coordinator → public profile → Following / Unfollow; a new post from a followed coordinator gives a notification that opens the post
- [ ] Coordinator: notification "New reactions on your post" stays ONE row while several people react; delete any comment on own post; Edit profile → Bio → shown on the public profile
- [ ] Forgot password (after the Gmail address + App Password are in `backend/config.local.php`): Login → pick the role → "Forgot password?" → Send code → the e-mail arrives (HTML, code, 10 minutes) → type / paste the code (boxes advance) → new password → Login shows the email → sign in with the new password; a wrong code shows "N tries left"; "Resend code" unlocks after 60 s; an unknown email shows the same message
- [ ] Login works for all 3 roles; Logout → Login screen; block a logged-in student from the coordinator account → on the student's next action: "Session expired, please sign in again" and the Login screen
- [ ] Register a new student and a new company (pending banner) → coordinator verifies → they can act
- [ ] Settings → Server URL → wrong IP → Test connection shows a clear error; Demo mode switch works offline
