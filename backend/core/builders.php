<?php
// =============================================================
//  JSON builders - MUST return the same keys as the JSON builders
//  in the app's lib/services/mock_backend.dart (THE API RULE).
// =============================================================

const STUDENT_PROFILE_FIELDS = ['phone', 'gender', 'institution', 'faculty', 'department', 'level', 'gpa', 'skills', 'bio', 'cv_file', 'photo'];

/** Latest approval row of an entity (highest id) or null. */
function latest_approval(string $type, int $entityId): ?array
{
    return db_one('SELECT * FROM approvals WHERE entity_type = ? AND entity_id = ? ORDER BY id DESC LIMIT 1', [$type, $entityId]);
}

/** Student / company / coordinator row without the password + role (+ profile_completion, approval_status, approval_note). */
function user_json(string $type, array $r): array
{
    unset($r['password_hash']);
    $r = cast_row($r, ['level'], ['gpa']);
    $r['role'] = $type;
    if ($type === 'student') {
        $filled = count(array_filter(STUDENT_PROFILE_FIELDS, fn($k) => isset($r[$k]) && trim((string) $r[$k]) !== ''));
        $r['profile_completion'] = (int) round(($filled + 2) / (count(STUDENT_PROFILE_FIELDS) + 2) * 100);
    }
    if ($type !== 'coordinator') {
        $a = latest_approval($type, (int) $r['id']);
        $r['approval_status'] = $a['status'] ?? null;
        $r['approval_note'] = $a['note'] ?? null;
    }
    if ($type === 'company') $r['photo_url'] = media_url($r['logo'] ?? null);   // company photo = logo
    if ($type === 'coordinator') $r['verified'] = true;                          // blue badge
    return add_urls($r);
}

function student_json(array $s): array
{
    return user_json('student', $s);
}

function company_json(array $c): array
{
    unset($c['password_hash']);
    $c = cast_row($c);
    $c['open_internships'] = (int) db_value(
        "SELECT COUNT(*) FROM internships WHERE company_id = ? AND status = 'open' AND (deadline IS NULL OR deadline >= CURDATE())",
        [(int) $c['id']]
    );
    $c['photo_url'] = media_url($c['logo'] ?? null);
    return add_urls($c);
}

/** Placements that take a slot: ongoing + completed (+ pending_approval when $includePending). */
function taken_slots(int $internshipId, bool $includePending = false): int
{
    $statuses = $includePending ? "('ongoing','completed','pending_approval')" : "('ongoing','completed')";
    return (int) db_value("SELECT COUNT(*) FROM placements WHERE internship_id = ? AND status IN $statuses", [$internshipId]);
}

/**
 * Internship with company/category joins. With a student $caller: is_saved, my_application_status/id.
 * $withCompany adds the nested `company` object (detail screen).
 */
function internship_json(array $i, ?array $caller = null, bool $withCompany = false): array
{
    $j = db_one(
        'SELECT c.company_name, c.logo AS company_logo, c.industry AS company_industry,
                cat.name AS category_name, cat.icon AS category_icon, cat.color AS category_color
           FROM internships i
           LEFT JOIN companies c ON c.id = i.company_id
           LEFT JOIN categories cat ON cat.id = i.category_id
          WHERE i.id = ?',
        [(int) $i['id']]
    ) ?? [];
    $m = cast_row($i, ['slots', 'duration_weeks', 'is_featured']);
    $m['company_name'] = $j['company_name'] ?? '';
    $m['company_logo'] = $j['company_logo'] ?? null;
    $m['company_industry'] = $j['company_industry'] ?? null;
    $m['category_name'] = $j['category_name'] ?? '';
    $m['category_icon'] = $j['category_icon'] ?? 'work';
    $m['category_color'] = $j['category_color'] ?? '#2563EB';
    $m['applicants'] = (int) db_value("SELECT COUNT(*) FROM applications WHERE internship_id = ? AND status <> 'withdrawn'", [(int) $i['id']]);
    $m['remaining_slots'] = max(0, (int) $i['slots'] - taken_slots((int) $i['id']));
    $m['is_saved'] = false;
    $m['my_application_status'] = null;
    $m['my_application_id'] = null;
    if ($caller !== null && $caller['type'] === 'student') {
        $m['is_saved'] = db_value('SELECT id FROM saved_internships WHERE student_id = ? AND internship_id = ?', [$caller['id'], (int) $i['id']]) !== null;
        $app = db_one('SELECT id, status FROM applications WHERE student_id = ? AND internship_id = ?', [$caller['id'], (int) $i['id']]);
        $m['my_application_status'] = $app['status'] ?? null;
        $m['my_application_id'] = $app ? (int) $app['id'] : null;
    }
    if ($withCompany) {
        $c = db_one('SELECT * FROM companies WHERE id = ?', [(int) $i['company_id']]);
        $m['company'] = $c ? company_json($c) : null;
    }
    return add_urls($m);
}

/** Internship row (internships table only) or 404. */
function internship_row(int $id, bool $lock = false): array
{
    $i = db_one('SELECT * FROM internships WHERE id = ?' . ($lock ? ' FOR UPDATE' : ''), [$id]);
    if (!$i) fail(404, 'Internship not found');
    return $i;
}

// ---------------------------------------------------------------
//  Categories, applications, reports, evaluations, notifications
// ---------------------------------------------------------------
function category_json(array $c): array
{
    $m = cast_row($c);
    $m['is_active'] = (int) $c['is_active'];
    $m['open_internships'] = (int) db_value(
        "SELECT COUNT(*) FROM internships WHERE category_id = ? AND status = 'open' AND (deadline IS NULL OR deadline >= CURDATE())",
        [(int) $c['id']]
    );
    return $m;
}

/** Application with internship + student joins; $nested adds `student` and `internship` objects. */
function application_json(array $a, bool $nested = false): array
{
    $j = db_one(
        'SELECT i.title, i.location, i.work_type, c.company_name, c.logo AS company_logo,
                cat.name AS category_name, cat.icon AS category_icon, cat.color AS category_color,
                s.full_name, s.photo, s.institution, s.department, s.gpa, s.skills, s.cv_file
           FROM applications a
           LEFT JOIN internships i ON i.id = a.internship_id
           LEFT JOIN companies c ON c.id = i.company_id
           LEFT JOIN categories cat ON cat.id = i.category_id
           LEFT JOIN students s ON s.id = a.student_id
          WHERE a.id = ?',
        [(int) $a['id']]
    ) ?? [];
    $p = db_one('SELECT id, status FROM placements WHERE application_id = ?', [(int) $a['id']]);
    $m = cast_row($a, ['attach_cv']);
    $m['internship_title'] = $j['title'] ?? '';
    $m['company_name'] = $j['company_name'] ?? '';
    $m['company_logo'] = $j['company_logo'] ?? null;
    $m['location'] = $j['location'] ?? null;
    $m['work_type'] = $j['work_type'] ?? null;
    $m['category_name'] = $j['category_name'] ?? '';
    $m['category_icon'] = $j['category_icon'] ?? 'work';
    $m['category_color'] = $j['category_color'] ?? '#2563EB';
    $m['student_name'] = $j['full_name'] ?? null;
    $m['student_photo'] = $j['photo'] ?? null;
    $m['student_institution'] = $j['institution'] ?? null;
    $m['student_department'] = $j['department'] ?? null;
    $m['student_gpa'] = isset($j['gpa']) ? (float) $j['gpa'] : null;
    $m['student_skills'] = $j['skills'] ?? null;
    $m['student_cv'] = $j['cv_file'] ?? null;
    $m['placement_id'] = $p ? (int) $p['id'] : null;
    $m['placement_status'] = $p['status'] ?? null;
    if ($nested) {
        $s = db_one('SELECT * FROM students WHERE id = ?', [(int) $a['student_id']]);
        $i = db_one('SELECT * FROM internships WHERE id = ?', [(int) $a['internship_id']]);
        $m['student'] = $s ? student_json($s) : null;
        $m['internship'] = $i ? internship_json($i) : null;
    }
    return add_urls($m);
}

function report_json(array $r): array
{
    return add_urls(cast_row($r, ['week_no', 'hours']));
}

function evaluation_json(?array $e): ?array
{
    return cast_row($e, ['punctuality', 'teamwork', 'technical_skills', 'communication', 'attitude'], ['overall_score']);
}

function notification_json(array $n): array
{
    $m = cast_row($n);
    $m['is_read'] = (int) $n['is_read'];
    return $m;
}

// ---------------------------------------------------------------
//  Placements
// ---------------------------------------------------------------

/** SELECT used for every placement (list and detail). Add WHERE / ORDER BY after it. */
const PLACEMENT_SELECT = "
    SELECT p.*,
           s.full_name AS student_name, s.photo AS student_photo, s.institution,
           i.title AS internship_title, i.duration_weeks,
           c.company_name, c.logo AS company_logo,
           cat.name AS category_name, cat.icon AS category_icon, cat.color AS category_color,
           (SELECT COUNT(*) FROM progress_reports r WHERE r.placement_id = p.id AND r.status = 'approved') AS approved_reports,
           (SELECT COUNT(*) FROM progress_reports r WHERE r.placement_id = p.id) AS total_reports,
           (SELECT MAX(r.report_date) FROM progress_reports r WHERE r.placement_id = p.id) AS last_report_date,
           e.id AS evaluation_id, e.overall_score,
           ap.id AS approval_id, ap.status AS approval_status, ap.note AS approval_note
      FROM placements p
      LEFT JOIN students s ON s.id = p.student_id
      LEFT JOIN internships i ON i.id = p.internship_id
      LEFT JOIN companies c ON c.id = p.company_id
      LEFT JOIN categories cat ON cat.id = i.category_id
      LEFT JOIN evaluations e ON e.placement_id = p.id
      LEFT JOIN approvals ap ON ap.id = (SELECT MAX(a2.id) FROM approvals a2 WHERE a2.entity_type = 'placement' AND a2.entity_id = p.id)
";

/** Raw placement row (only the placements table) or 404. */
function placement_row(int $id): array
{
    $p = db_one('SELECT * FROM placements WHERE id = ?', [$id]);
    if (!$p) fail(404, 'Placement not found');
    return $p;
}

/** Turns a PLACEMENT_SELECT row into the API shape (progress, inactive flag, approval). */
function placement_finish(array $row, bool $detail = false): array
{
    $weeks = max(1, (int) ($row['duration_weeks'] ?? 1));
    $approved = (int) $row['approved_reports'];
    $since = $row['last_report_date'] ?: $row['start_date'];
    $days = null;
    if ($since) {
        $days = (int) (new DateTime(date('Y-m-d', strtotime($since))))->diff(new DateTime(today()))->format('%r%a');
    }
    $hasEval = $row['evaluation_id'] !== null;
    unset($row['evaluation_id']);

    $m = cast_row($row, ['duration_weeks', 'approved_reports', 'total_reports'], ['overall_score']);
    $m['student_name'] = $row['student_name'] ?? '';
    $m['internship_title'] = $row['internship_title'] ?? '';
    $m['company_name'] = $row['company_name'] ?? '';
    $m['category_name'] = $row['category_name'] ?? '';
    $m['category_icon'] = $row['category_icon'] ?? 'work';
    $m['category_color'] = $row['category_color'] ?? '#2563EB';
    $m['duration_weeks'] = $weeks;
    $m['progress_percent'] = max(0, min(100, (int) round($approved / $weeks * 100)));
    $m['last_report_date'] = $row['last_report_date'] ?: null;
    $m['days_since_last_report'] = $days;
    $m['inactive'] = $row['status'] === 'ongoing' && $days !== null && $days >= 7;
    $m['has_evaluation'] = $hasEval;
    $m['updated_at'] = $row['updated_at'] ?? $row['created_at'];

    if ($detail) {
        $id = (int) $row['id'];
        $m['progress_reports'] = array_map(
            'report_json',
            db_all('SELECT * FROM progress_reports WHERE placement_id = ? ORDER BY week_no', [$id])
        );
        $m['evaluation'] = evaluation_json(db_one('SELECT * FROM evaluations WHERE placement_id = ?', [$id]));
        $s = db_one('SELECT * FROM students WHERE id = ?', [(int) $row['student_id']]);
        $c = db_one('SELECT * FROM companies WHERE id = ?', [(int) $row['company_id']]);
        $i = db_one('SELECT * FROM internships WHERE id = ?', [(int) $row['internship_id']]);
        $m['student'] = $s ? student_json($s) : null;
        $m['company'] = $c ? company_json($c) : null;
        $m['internship'] = $i ? internship_json($i) : null;
    }
    return add_urls($m);
}

/** Placement in API shape by id (404 when missing). */
function placement_json(int $id, bool $detail = false): array
{
    $row = db_one(PLACEMENT_SELECT . ' WHERE p.id = ?', [$id]);
    if (!$row) fail(404, 'Placement not found');
    return placement_finish($row, $detail);
}

/** Placement visible to the caller (student owner, company owner, any coordinator) or 403/404. */
function placement_for(array $caller, int $id): array
{
    $p = placement_row($id);
    $allowed = match ($caller['type']) {
        'student' => (int) $p['student_id'] === $caller['id'],
        'company' => (int) $p['company_id'] === $caller['id'],
        default => true,
    };
    if (!$allowed) fail(403, 'This placement does not belong to you');
    return $p;
}

// ---------------------------------------------------------------
//  Approvals
// ---------------------------------------------------------------
function approval_json(array $a, bool $detail = false): array
{
    $m = cast_row($a);
    $m['reviewer_name'] = $a['reviewed_by'] === null ? null
        : db_value('SELECT full_name FROM coordinators WHERE id = ?', [(int) $a['reviewed_by']]);
    $latest = latest_approval($a['entity_type'], (int) $a['entity_id']);
    $m['is_latest'] = $latest !== null && (int) $latest['id'] === (int) $a['id'];
    $id = (int) $a['entity_id'];

    switch ($a['entity_type']) {
        case 'student':
            $s = db_one('SELECT * FROM students WHERE id = ?', [$id]);
            $m['display_name'] = $s['full_name'] ?? 'Deleted student';
            $m['subtitle'] = implode(' · ', array_filter([$s['institution'] ?? null, $s['department'] ?? null], fn($x) => $x !== null));
            $m['email'] = $s['email'] ?? null;
            $m['photo'] = $s['photo'] ?? null;
            $m['entity_status'] = $s['status'] ?? null;
            if ($detail) $m['entity'] = $s ? student_json($s) : null;
            break;
        case 'company':
            $c = db_one('SELECT * FROM companies WHERE id = ?', [$id]);
            $m['display_name'] = $c['company_name'] ?? 'Deleted company';
            $m['subtitle'] = implode(' · ', array_filter([$c['industry'] ?? null, $c['address'] ?? null], fn($x) => $x !== null));
            $m['email'] = $c['email'] ?? null;
            $m['photo'] = $c['logo'] ?? null;
            $m['entity_status'] = $c['status'] ?? null;
            if ($detail) $m['entity'] = $c ? company_json($c) : null;
            break;
        default:
            $row = db_one(PLACEMENT_SELECT . ' WHERE p.id = ?', [$id]);
            $pj = $row ? placement_finish($row, $detail) : [];
            $m['display_name'] = $pj['student_name'] ?? 'Deleted placement';
            $m['subtitle'] = $row ? $pj['internship_title'] . ' · ' . $pj['company_name'] : '';
            $m['email'] = null;
            $m['photo'] = $pj['student_photo'] ?? null;
            $m['entity_status'] = $pj['status'] ?? null;
            $m['student_id'] = $pj['student_id'] ?? null;
            $m['company_id'] = $pj['company_id'] ?? null;
            $m['internship_title'] = $pj['internship_title'] ?? null;
            $m['company_name'] = $pj['company_name'] ?? null;
            $m['category_icon'] = $pj['category_icon'] ?? null;
            $m['category_color'] = $pj['category_color'] ?? null;
            if ($detail) $m['entity'] = $row ? $pj : null;
    }
    $m['photo_url'] = media_url($m['photo'] ?? null);
    return $m;
}

/** Does this approval row concern the student/company caller (own account or own placements)? */
function approval_concerns(array $a, array $caller): bool
{
    if ($a['entity_type'] === $caller['type']) return (int) $a['entity_id'] === $caller['id'];
    if ($a['entity_type'] !== 'placement') return false;
    $p = db_one('SELECT student_id, company_id FROM placements WHERE id = ?', [(int) $a['entity_id']]);
    if (!$p) return false;
    return $caller['type'] === 'student' ? (int) $p['student_id'] === $caller['id'] : (int) $p['company_id'] === $caller['id'];
}

// ---------------------------------------------------------------
//  Posts (Facebook-style, the former announcements) + interactions
// ---------------------------------------------------------------
const REACTIONS = ['like', 'love', 'care'];

/** Small public card of any account: {type, id, name, photo_url, verified}. Coordinators are always verified. */
function person_json(string $type, int $id): array
{
    $row = match ($type) {
        'student' => db_one('SELECT full_name AS name, photo FROM students WHERE id = ?', [$id]),
        'company' => db_one('SELECT company_name AS name, logo AS photo FROM companies WHERE id = ?', [$id]),
        default => db_one('SELECT full_name AS name, photo, position FROM coordinators WHERE id = ?', [$id]),
    };
    $p = [
        'type' => $type,
        'id' => $id,
        'name' => $row['name'] ?? 'Deleted account',
        'photo_url' => media_url($row['photo'] ?? null),
        'verified' => $type === 'coordinator',
    ];
    if ($type === 'coordinator') $p['position'] = $row['position'] ?? null;
    return $p;
}

/** Coordinator ids the caller follows (empty for coordinators). */
function followed_coordinators(array $caller): array
{
    if ($caller['type'] === 'coordinator') return [];
    $rows = db_all("SELECT coordinator_id FROM interactions WHERE type = 'follow' AND user_type = ? AND user_id = ?",
        [$caller['type'], $caller['id']]);
    return array_map(fn($r) => (int) $r['coordinator_id'], $rows);
}

/**
 * JSON of several post rows for the caller, with reaction counts per type, my_reaction,
 * comment_count, is_following and the author card. Batched: 3 queries for the whole page.
 */
function posts_json(array $rows, array $caller): array
{
    if (!$rows) return [];
    $ids = array_map(fn($r) => (int) $r['id'], $rows);
    $marks = implode(',', array_fill(0, count($ids), '?'));
    $counts = [];
    foreach (db_all("SELECT post_id, type, COUNT(*) AS n FROM interactions WHERE post_id IN ($marks) GROUP BY post_id, type", $ids) as $r) {
        $counts[(int) $r['post_id']][$r['type']] = (int) $r['n'];
    }
    $mine = [];
    foreach (db_all("SELECT post_id, type FROM interactions WHERE post_id IN ($marks) AND user_type = ? AND user_id = ? AND type IN ('like','love','care')",
        [...$ids, $caller['type'], $caller['id']]) as $r) {
        $mine[(int) $r['post_id']] = $r['type'];
    }
    $following = followed_coordinators($caller);
    $authors = [];
    $out = [];
    foreach ($rows as $r) {
        $id = (int) $r['id'];
        $cid = (int) $r['coordinator_id'];
        $authors[$cid] ??= person_json('coordinator', $cid);
        $reactions = [];
        foreach (REACTIONS as $t) $reactions[$t] = $counts[$id][$t] ?? 0;
        $updated = $r['updated_at'] ?? $r['created_at'];
        $out[] = add_urls([
            'id' => $id,
            'coordinator_id' => $cid,
            'coordinator' => $authors[$cid],
            'title' => $r['title'] ?? null,
            'text' => $r['body'],
            'image' => $r['image'] ?? null,
            'audience' => $r['audience'],
            'pinned' => (int) $r['is_pinned'] === 1,
            'created_at' => $r['created_at'],
            'updated_at' => $updated,
            'edited' => $updated !== $r['created_at'],
            'reactions' => $reactions,
            'reaction_count' => array_sum($reactions),
            'my_reaction' => $mine[$id] ?? null,
            'comment_count' => $counts[$id]['comment'] ?? 0,
            'is_following' => in_array($cid, $following, true),
            'is_mine' => $caller['type'] === 'coordinator' && $caller['id'] === $cid,
        ]);
    }
    return $out;
}

function post_json(array $row, array $caller): array
{
    return posts_json([$row], $caller)[0];
}

/** Comment JSON: author card, text, edited, can_edit (author), can_delete (author or the post's coordinator). */
function comment_json(array $c, array $caller, int $postOwner): array
{
    $mine = $c['user_type'] === $caller['type'] && (int) $c['user_id'] === $caller['id'];
    $updated = $c['updated_at'] ?? $c['created_at'];
    return [
        'id' => (int) $c['id'],
        'post_id' => (int) $c['post_id'],
        'user' => person_json($c['user_type'], (int) $c['user_id']),
        'text' => $c['comment_text'],
        'created_at' => $c['created_at'],
        'updated_at' => $updated,
        'edited' => $updated !== $c['created_at'],
        'can_edit' => $mine,
        'can_delete' => $mine || ($caller['type'] === 'coordinator' && $caller['id'] === $postOwner),
    ];
}

/** Audiences a caller can read. */
function audience_of(array $caller): array
{
    return match ($caller['type']) {
        'student' => ['all', 'students'],
        'company' => ['all', 'companies'],
        default => ['all', 'students', 'companies'],
    };
}
