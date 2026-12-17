# Design and Implementation of Mobile App Internship Placement and Tracking System

**InternTrack** is a mobile app that connects **students**, **companies** and a **placement coordinator** (the placement agency):
students search and apply for internships, companies post vacancies and select interns, and the coordinator verifies accounts,
approves placements and monitors weekly progress reports, evaluations and certificates.

## Technology stack

| Layer | Technology |
|---|---|
| Mobile app | Flutter 3.44 (Dart 3) · provider · http · fl_chart · pdf / printing · google_fonts (Poppins) |
| Backend | PHP 8 REST API (no framework) on Apache (XAMPP) · stateless JWT auth (HS256, Bearer) |
| Database | MySQL / MariaDB 10.4 · database `internship_db` (14 tables) |

## Roles

| Role | Registers in the app? | Main features |
|---|---|---|
| Student | Yes (pending until the coordinator verifies) | search, save, apply, interviews, weekly progress reports, evaluation, certificate PDF |
| Company | Yes (pending until the coordinator approves) | post vacancies, applicant pipeline, schedule interviews, select interns, review reports, evaluate |
| Coordinator | No (seeded only) | verify students / companies, approve placements, monitor, categories, Facebook-style posts, certificates, reports |

## Folder layout

```
InternTrack/
├── mobile_app/        Flutter app (lib/, test/, android/, tools/api_workflow_test.sh)
├── backend/           PHP REST API (index.php, .htaccess, config/, core/, routes/, uploads/)
├── database/          internship_db_backup.sql  ← full current database (schema + seed data)
│                      02_full_schema.sql, 01_approvals_placements_announcements.sql (schema scripts)
│                      internship_db.sql         ← OLD v1 dump, do NOT import (it drops the database)
├── docs/              SPEC.md (full specification), PROGRESS.md (checklist + tests)
├── CLAUDE.md          developer notes
└── README.md
```

## Setup on a new PC (Windows)

### 1. Install the tools
- **Git** — https://git-scm.com
- **XAMPP** (Apache + MySQL/MariaDB + PHP 8) — https://www.apachefriends.org, installed to `C:\xampp`
- **Flutter SDK 3.44+** — https://docs.flutter.dev/get-started/install (run `flutter doctor`)
- **Android Studio** (Android SDK + an emulator) or a real Android phone with USB debugging

### 2. Clone the repository
```bat
cd C:\Users\<you>
git clone https://github.com/AHMED-SHIRDOON7/interntrack.git InternTrack
```

### 3. Link the backend into XAMPP (junction)
Apache serves `C:\xampp\htdocs`. Instead of copying, create a **directory junction** so that
`C:\xampp\htdocs\internship_api` points to the repo's `backend` folder (run in **cmd**; no admin rights needed):
```bat
mklink /J C:\xampp\htdocs\internship_api C:\Users\<you>\InternTrack\backend
```
If `C:\xampp\htdocs\internship_api` already exists, rename or remove it first.

### 4. Create the database
1. Start **Apache** and **MySQL** in the XAMPP Control Panel.
2. Open http://localhost/phpmyadmin → **New** → database name **`internship_db`**, collation **`utf8mb4_unicode_ci`** → **Create**.
3. Select `internship_db` → **Import** → choose `database/internship_db_backup.sql` → **Import**.

Or from the command line:
```bat
C:\xampp\mysql\bin\mysql.exe -uroot -e "CREATE DATABASE internship_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
C:\xampp\mysql\bin\mysql.exe -uroot internship_db < database\internship_db_backup.sql
```
The database settings are in `backend/config/config.php` (XAMPP default: user `root`, empty password; can be overridden with the
environment variables `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASS`).

**JWT secret:** login tokens are signed with `jwt_secret` from `backend/config.local.php` (never committed). It is created
automatically with a random secret on the first API request; to set it yourself copy `backend/config.local.example.php` to
`backend/config.local.php` and put a long random value in it (`php -r "echo bin2hex(random_bytes(64));"`).
Upgrading an older database (instead of importing the backup): run `database/03_remove_api_tokens.sql` and then
`database/04_posts_interactions.sql` (announcements → posts, new `interactions` table, `coordinators.bio`).

Check the API: http://localhost/internship_api/index.php/health should return `"success": true`.

### 5. Get the Flutter packages
```bat
cd C:\Users\<you>\InternTrack\mobile_app
flutter pub get
flutter run
```

### 6. Set the Server URL in the app
The server address is a setting in the app, not hard-coded: **Login → Server** link (or **Settings → Server URL**), then **Test connection**.
- Android emulator: `http://10.0.2.2/internship_api/index.php`
- Real phone on the same Wi-Fi: `http://<PC-IP>/internship_api/index.php` (find the IP with `ipconfig`, "IPv4 Address")

**Demo mode** (same screen) runs the app on built-in fake data without a server.

### 7. Allow Apache through the Windows firewall (real phone only)
Run in an **administrator** command prompt:
```bat
netsh advfirewall firewall add rule name="Apache HTTP (InternTrack)" dir=in action=allow protocol=TCP localport=80
```

### 8. Seed accounts

| Email | Password | Roles |
|---|---|---|
| `alta@gmail.com` | `123` | **Student, Company and Coordinator** — choose the role on the Login screen |
| `student@internship.so` | `password123` | Student |
| `company@internship.so` | `password123` | Company |
| `coordinator@agency.so` | `admin123` | Coordinator |

These are demo accounts for testing only.

## Tests
```bat
cd mobile_app
flutter analyze
flutter test
```
End-to-end API test against the real database (Git Bash, Apache + MySQL running, from the repo root):
```bash
bash mobile_app/tools/api_workflow_test.sh
```
