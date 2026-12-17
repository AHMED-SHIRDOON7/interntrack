# InternTrack — CLAUDE.md

Graduation project: **"Design and Implementation of Mobile App Internship Placement and Tracking System"**
Stack: **Flutter** (`mobile_app/`) · **PHP REST API** (`backend/`) · **MySQL** (`database/`). App name: **InternTrack**.
One Git repository: https://github.com/AHMED-SHIRDOON7/interntrack (**public** — never commit secrets, uploaded user files or personal settings).

> **`docs/SPEC.md` is the single source of truth** (roles, modules, 14 tables, business rules, API, design, screens, seed data).
> **`docs/PROGRESS.md`** = stage checklist + automated workflow test + manual test checklist.
> It replaced the old 4-role design: there is **no supervisor and no admin role** any more.

## Repository layout
```
<repo>/                        C:\Users\HP\InternTrack
├── mobile_app/                Flutter app (run every flutter command from here)
│   ├── lib/  test/  android/
│   └── tools/api_workflow_test.sh
├── backend/                   PHP REST API (index.php, .htaccess, config/, core/, routes/, lib/PHPMailer, logs/, uploads/, config.local.example.php)
├── database/                  internship_db_backup.sql = full current DB (schema + seed) · 01_… / 02_full_schema.sql · 03_remove_api_tokens.sql · 04_posts_interactions.sql · 05_password_reset.sql · internship_db.sql (OLD v1)
├── docs/                      SPEC.md, PROGRESS.md
├── README.md                  setup on a new PC
└── CLAUDE.md                  this file (mobile_app/CLAUDE.md only points here)
```
**Backend served through a junction:** Apache (XAMPP) serves `C:\xampp\htdocs\internship_api`, a directory junction
to `C:\Users\HP\InternTrack\backend` (`mklink /J C:\xampp\htdocs\internship_api C:\Users\HP\InternTrack\backend`).
Edit the files in `backend/`; the URL is `http://<host>/internship_api/index.php`.
Current PC: database `internship_db` is imported (14 tables: `api_tokens` dropped, `announcements` → `posts`, new `interactions`) and `http://localhost/internship_api/index.php/health`
returns `"database":"OK"`.

- **UI language: English only. Reply to the developer in Somali.** (SPEC section 6: every visible text — labels, buttons, validation, snackbars, dialogs, notifications, mock data, API messages, certificate PDF — is clear professional English; keep Somali person, company and city names.)
- Frontend: `mobile_app/`
- Backend: `backend/` (served as `C:\xampp\htdocs\internship_api`) — **only touch the PHP backend when the user asks.** Every SPEC §5 endpoint is implemented (PHP 8.0, MariaDB `internship_db`, all 14 tables; full DB in `database/internship_db_backup.sql`, schema also in `database/02_full_schema.sql`): `backend/core/jwt.php` (HS256 JWT, plain PHP), `backend/core/helpers.php` (stateless JWT auth + 3 roles, `store_upload`, `media_url`/`add_urls`, `notify` with ref_id, invalid JSON → 422), `backend/core/builders.php` (= same JSON keys as the mock), `backend/core/approvals.php`, `db_tx`; `backend/routes/` auth, uploads, dashboard, categories, internships, applications, progress, placements, approvals, posts, coordinator, health. DB settings: `backend/config/config.php` (env vars `DB_HOST/DB_PORT/DB_NAME/DB_USER/DB_PASS`, XAMPP defaults root / empty password — never commit a real password).
  **Auth = stateless JWT** (no token table): payload `{sub, role, iat, exp}`, 7 days (`token_days`); secret `jwt_secret` in
  `backend/config.local.php` (git-ignored, auto-created on first request, template `config.local.example.php` — never commit it);
  every request reloads the account → blocked/deleted/bad/expired token = 401 "Session expired, please sign in again".
  App: any 401 → token cleared, screens closed, snackbar, Login (`AuthProvider.onSessionExpired`, wired in `main.dart`, `rootNavigatorKey`).
  **Forgot password** (`backend/routes/password_reset.php`, rules in SPEC §4 "Password reset"): POST /auth/forgot (always the same answer,
  1 code / 60 s) → /auth/verify-code (6 digits, 10 min, 5 wrong tries cancel; returns a reset JWT `purpose: "reset"`, 10 min, one use)
  → /auth/reset. Columns `reset_code_hash` / `reset_expires` / `reset_attempts` on the 3 account tables (never returned: `hide_private()`).
  Mail = PHPMailer src in `backend/lib/PHPMailer` (LGPL-2.1, no Composer) via Gmail SMTP 587 STARTTLS (`backend/core/mailer.php`);
  `mail_username` / `mail_password` (Google App Password) / `mail_from_name` live in `backend/config.local.php` — never commit them.
  Test mode: file `backend/logs/mail_test_mode` → nothing sent, mails in `backend/logs/mail_outbox.log` (`logs/` git-ignored, HTTP-denied).
  A reset token is never accepted by `auth()`; a login token is never accepted by /auth/reset.
  **Posts** (Facebook-style, replaced Announcements; `backend/routes/posts.php`, rules in SPEC §4): table `posts` (API key `text` = column
  `body`) + `interactions` (like/love/care/comment/follow). Only the post's coordinator edits/pins/deletes; one reaction per user per post
  (same type = remove, other = replace); followers in the audience are notified of new posts; reactions = ONE grouped notification per post.
  The old v1 routes (`legacy_v1/`) were not loaded and are not in the repo. `database/internship_db.sql` is the OLD v1 dump (contains DROP DATABASE) — never import it.
- Uploads: `backend/uploads/{avatars,covers,logos,cv,internships,posts,reports}/` (random file names, images jpg/png/webp ≤ 5 MB, PDF ≤ 10 MB, old file deleted on replace; `uploads/.htaccess` blocks scripts). Git keeps only `.htaccess` and each folder's `.gitkeep` — uploaded files are ignored. DB stores `uploads/...` paths; responses add full URLs in `*_url` keys built from the request host.
- **Real API is the default.** Server URL is a runtime setting (`mobile_app/lib/services/server_config.dart`, shared_preferences keys `server_url`, `use_mock_data`; default `AppConfig.defaultBaseUrl` in `mobile_app/lib/config.dart`, currently `http://192.168.10.115/internship_api/index.php`): Settings → Server URL (also a link on Login) with **Test connection** (GET /health) and a **Demo mode** switch (in-memory mock). Tests set `use_mock_data: true`.
- API workflow test (from the repo root, Git Bash): `bash mobile_app/tools/api_workflow_test.sh` (curl against the real DB, cleans up after itself; uses `C:\xampp\htdocs\internship_api\uploads` = the junction).
- Flutter SDK: **Flutter 3.50.1** (Dart 3.14) is on PATH — use plain `flutter` / `dart`. Run them inside `mobile_app/`.
- Don't run the app; the user runs it on their emulator. Do run `flutter analyze` (0 issues) and `flutter test` in `mobile_app/`.
- Release build: `flutter build apk --release --split-per-abi` → `mobile_app/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (phones).
  Android toolchain (Flutter 3.50 minimums: Gradle ≥ 9.3.1, AGP ≥ 9.1.1, Kotlin ≥ 2.4.10, Java 17): Gradle 9.5.0
  (`android/gradle/wrapper/gradle-wrapper.properties`), AGP 9.3.1 + Kotlin 2.4.20 (`android/settings.gradle.kts`).

## 3 roles (SPEC section 1)
| Role key | UI name | Registers in app? | Does |
|---|---|---|---|
| `student` | Student | yes → `pending` until coordinator verifies | search, save, apply, interview, weekly progress reports, evaluation, certificate PDF |
| `company` | Company | yes → `pending` until coordinator approves | post vacancies, applicant pipeline, schedule interviews, select interns, review reports, evaluate |
| `coordinator` | Coordinator (`AppConfig.agencyName`, default "Placement Agency") | no — seeded only | verify students/companies, approve placements, monitor, categories, posts (Facebook-style), certificates, reports |

`pending` users can log in but see a banner and cannot act (student can't apply, company can't post). `blocked` users cannot log in.

## Status
All phases done (see `docs/PROGRESS.md`): Student, Company and Coordinator modules on the real PHP + MySQL API,
Facebook-style profiles (cover + avatar) for every role and the public views, uploads, charts, report + certificate PDFs.

## THE API RULE
`mobile_app/lib/services/mock_backend.dart` and the PHP API (`backend/`) **must follow SPEC section 5 exactly**
(same paths, methods, query params, body keys, `{success, message, data}` shape, status codes 401/403/404/409/422)
and enforce **every business rule of SPEC section 4**. Extra joined fields in responses (e.g. `company_name`,
`category_color`, `is_saved`, `my_application_status`, `progress_percent`, `inactive`, `profile_completion`) are
defined by the JSON builders in `mock_backend.dart` — the PHP version must return the same keys.
New endpoint? Add it to SPEC section 5, `mock_backend.dart` and `repository.dart` together.

## Folder structure (mobile_app/lib/)
```
config.dart                 AppConfig: baseUrl / useMockData (read from ServerConfig at runtime), defaultBaseUrl, agencyName, appName, version
main.dart                   ServerConfig.load() → MultiProvider (Auth + Theme) → Splash (~1 s, tap to skip) → RootGate (by role)
models/models.dart          tables (Coordinator, Student, Company, Category, Internship, Application, Placement,
                            ProgressReport, Evaluation, SavedInternship, AppNotification, Post/PostPage/PostComment/PostReaction/PersonRef,
                            CoordinatorPublic) + AppUser
services/api_service.dart   HTTP + Bearer token + multipart `upload()` (field `file`); routes to MockBackend in Demo mode (~400 ms delay)
services/server_config.dart Server URL + Demo mode (shared_preferences), normalize(), media(url, path), test() via GET /health
services/mock_backend.dart  in-memory fake of every SPEC endpoint + rules;  mock_seed.dart = SPEC section 8 seed
services/repository.dart    Repo: typed method for EVERY endpoint (uploads return (model, message) records)
services/data_sync.dart     DataSync (fired by ApiService after every successful write) + AutoRefresh mixin = THE refresh pattern
providers/                  auth_provider.dart (login with role, register, profile, photo / cover upload + remove, CV), theme_provider.dart
theme/app_theme.dart        AppColors, AppTokens (context.tokens), AppSpace, CategoryPalette, AppRadius, softShadow, AppTheme.light/.dark (Poppins), page transitions
utils/ui.dart               status → tone/icon/label, labels, fmtDate/timeAgo/deadlineText, showMsg, runAction, confirm, confirmLogout
utils/validators.dart       V.email / phone / password / gpa / minLength / intRange ...
utils/category_style.dart   category icon keys → IconData, categoryColor(hex)
utils/certificate_pdf.dart  certificate PDF (pdf + printing): download / share;  utils/report_pdf.dart  coordinator report PDF
utils/file_pick.dart        file_picker wrappers (PDF, image or PDF);  utils/photo_pick.dart  image_picker camera/gallery + change/remove sheet
utils/open_file.dart        openFileUrl (url_launcher: CV / PDF attachments)
widgets/common.dart         StatusChip, Pill, HeaderCard, IconBadge, AnimatedCounter, StatCard/StatGrid, NeedsAttention/CountBadge, LinkList, ProgressRing/Bar,
                            EmptyState, ErrorState, FutureView, InfoRow, SectionHeader, FormSection, AppField, PasswordField,
                            LoadingButton, FilterBar, SearchField, NoticeCard, PendingBanner, SheetHeader, showAppSheet, PickerField, showSuccess
widgets/pressable.dart      Bouncy (press effect) + .staggered(i) list entrance
widgets/cards.dart          CategoryIconBox (Hero), CompanyLogo, CategoryTile, InternshipCard, FeaturedCard, PageDots
widgets/form_widgets.dart   StepHeader/StepperScaffold, SkillsInput, SuggestField, kInstitutions, kIndustries
widgets/app_shell.dart      AppShell for all roles (AppBar + bell badge + avatar menu, NavigationBar, Drawer), ShellTab, DrawerLink
widgets/skeleton.dart       Shimmer + skeletons;  widgets/app_avatar.dart  AppAvatar (photo or initials, sizes s…xxl)
widgets/media.dart          AppImage (cached network / local file, shimmer + error placeholder), showImageViewer, mediaImageProvider
widgets/profile_header.dart ProfileHeader (Facebook-style cover + overlapping avatar + camera badge + Change cover), ProfileSection
widgets/charts.dart         fl_chart: ChartCard, SimpleBarChart, DonutChart, TrendLineChart;  widgets/evaluation_sheet.dart  5 sliders + recommendation
widgets/post_widgets.dart   PostCard (reactions, long-press picker, owner menu), CommentsPanel / showCommentsSheet, showReactionsSheet,
                            PostFeed (paginated, AutoRefresh), LatestPostBanner, ReactionStyle/ReactionIcon;  VerifiedBadge is in common.dart
widgets/approval_widgets.dart  askNote dialog, ApprovalTile, MyApprovalsCard (GET /my/approvals);  widgets/placement_widgets.dart  PlacementCard, showEditPlacementSheet
screens/placements/         placement_detail_screen (shared: coordinator + company)
screens/splash_screen.dart
screens/auth/               login (role selector + test-account chips + Server link + "Forgot password?"), forgot_password_screen (email → 6 code boxes → new password),
                            register_student / register_company (steppers)
screens/common/             notifications (+ notification_target: tap → the related screen), posts_screen (PostsScreen feed, PostFormScreen, PostDetailScreen), profile, edit_profile, change_password, settings, server_settings, about
screens/profiles/           student_profile_screen (company: own applicants, coordinator), company_profile_screen (company page + open internships),
                            coordinator_profile_screen (public coordinator profile: badge, bio, followers, Follow, posts)
screens/student/            student_shell, home_tab, explore_tab, category_screen, internship_detail_screen, apply_sheet,
                            saved_screen, applications_tab, my_internship_tab, placement_view, report_form_screen, cv_screen
screens/company/            company_shell, company_dashboard_tab, vacancies_tab, vacancy_form_screen, vacancy_detail_screen,
                            vacancy_actions (⋮ menu), applicants_tab (pipeline tabs + ApplicantsScreen), application_detail_screen
                            (+ interview sheet), interns_tab
screens/coordinator/        coordinator_shell (+ drawer: Students, Companies, Categories, Internships), coordinator_dashboard_tab,
                            approvals_tab, placements_tab (monitor), reports_tab (charts + PDF), summary_charts, students_screen,
                            companies_screen, account_actions (verify / approve / block), categories_screen, internships_admin_screen (feature)
```

## Real MySQL seed accounts
- `alta@gmail.com` / `123` exists in **all 3 roles** (student 1 verified, company 1 approved, coordinator 1) — pick the role on Login.
- also `student@internship.so`, `company@internship.so` (password123) and `coordinator@agency.so` (admin123).

## Mock seed accounts (Demo mode, SPEC section 8)
- `coordinator@agency.so` / `admin123` (also `coordinator2@agency.so`)
- `student@internship.so` / `password123` — Hodan: verified, ongoing placement (reports in all statuses) + completed placement with evaluation & certificate
- `student2@` … `student10@internship.so` / `password123` — student2 has pending/interview/shortlisted applications
- `pending.student@internship.so` (pending) · `blocked.student@internship.so` (blocked, cannot log in)
- `company@internship.so` (Geeska Tech) … `company5@internship.so` / `password123` · `pending.company@internship.so` (pending)
- 8 categories, 6 companies, 12 students, 15 internships (3 featured, 1 expired, 1 closed), 4 placements, 3 posts (+ reactions, comments, follows).
Mock data resets every time the app restarts. Tests: `mobile_app/test/widget_test.dart` (business rules), `mobile_app/test/ui_smoke_test.dart` (every screen at 360 px, text ×1.3, light/dark).

## Design rules (SPEC section 6)
- **ONE calm colour system, all in `lib/theme/app_theme.dart`** (`AppColors`, `AppTokens` via `context.tokens` = header / success / pending / error, `AppSpace` 8/12/16/24).
  **Primary** blue #2563EB (dark mode #60A5FA) ONLY for main buttons, active tab/nav, links, stat-card icons, the top header.
  **Accent** amber #F59E0B ONLY for "needs attention" (pending, interview, pinned, unread badges, action counts).
  Status chips: success #16A34A, error #DC2626, pending = amber. Neutrals: light #F8FAFC / #FFFFFF / border #E2E8F0 / text #0F172A / #64748B;
  dark #0B1220 / card #111A2E / border #1E293B / text #F1F5F9 / #94A3B8. Font: **Poppins** (google_fonts). Light / Dark / System (saved).
- **Plain cards** (card colour + 1 px border + radius 16; soft shadow light only). NO gradients, coloured card backgrounds or decorative circles.
  Only the top header (`HeaderCard`, drawer / login / splash header) is solid blue. Radius: inputs/buttons 12, chips pill.
- **Category palette** (`CategoryPalette`, from `categories.color`) ONLY on the small category icon (`CategoryIconBox`: tinted icon on a 12 % background).
- Dashboards (all roles): `HeaderCard` → `NeedsAttention` (amber counts > 0, else "All caught up") → `StatGrid` of small `StatCard`s → `LinkList` "Manage".
- Motion: Hero card→detail, fade/slide page transitions, staggered lists (`.staggered(i)`), animated counters & rings, shimmer, `Bouncy` press.
- Status chips always have an icon: success = selected/approved/verified/completed/ongoing/open; pending (amber) = pending/submitted/
  shortlisted/interview/needs_revision/pending_approval; neutral outline = withdrawn/closed/expired; error = rejected/blocked/terminated.
- No hardcoded colours in screens (no hex, no `Colors.*` except `transparent`): use `colorScheme`, `context.tokens`, `AppColors`.
- **Notifications open what they are about** (`screens/common/notification_target.dart`, SPEC §4 "Notification targets"); every notify call (PHP + mock) passes `ref_id`.
- **Time zone:** Africa/Mogadishu (+03:00) everywhere — PHP, PDO session, XAMPP my.ini `default-time-zone = '+03:00'`, SQL scripts `SET time_zone = '+03:00'`.
- **Refresh pattern:** every data screen `with AutoRefresh`: `reloadData()` assigns the new future inside a block-body `setState(() { _future = f; })` (never `setState(() => _future = f)` — returns a Future, screen is not rebuilt); call `refresh()` for pull-to-refresh / retry / filters / after actions. Writes auto-refresh all open screens via `DataSync`.
- Every list: pull-to-refresh, skeleton, EmptyState, ErrorState + retry. Every action: snackbar (`runAction`); destructive → `confirm(destructive: true)`.
- No overflow at 360 px width; text scale clamped to 1.3 (nav labels 1.1). Use short `ShellTab.nav` labels.
- Flutter 3.50 APIs (code written for 3.44, still valid): `CardThemeData`, `DialogThemeData`, `TabBarThemeData`, `WidgetStateProperty`, `Color.withValues`, `DropdownButtonFormField(initialValue:)`.
- Packages: http, provider, shared_preferences, intl, google_fonts, flutter_animate, fl_chart, file_picker, pdf, printing, image_picker, cached_network_image, url_launcher.
