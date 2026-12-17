<?php
// =============================================================
//  Dashboard (role-specific counts) + notifications (SPEC section 5)
// =============================================================

/** @var Router $router */

const OPEN_INTERNSHIP_SQL = "status = 'open' AND (deadline IS NULL OR deadline >= CURDATE())";

// GET /dashboard
$router->get('/dashboard', function () {
    $c = auth();
    $id = $c['id'];
    $unread = (int) db_value('SELECT COUNT(*) FROM notifications WHERE user_type = ? AND user_id = ? AND is_read = 0', [$c['type'], $id]);

    if ($c['type'] === 'student') {
        $count = fn(string $where) => (int) db_value("SELECT COUNT(*) FROM applications WHERE student_id = ? $where", [$id]);
        $current = db_one(
            "SELECT id, status FROM placements WHERE student_id = ? AND status IN ('ongoing','pending_approval') ORDER BY id DESC LIMIT 1",
            [$id]
        );
        $me = account_row('student', $id);
        json_response([
            'applications' => $count(''),
            'open_applications' => $count("AND status IN ('pending','shortlisted','interview')"),
            'interviews' => $count("AND status = 'interview'"),
            'saved' => (int) db_value('SELECT COUNT(*) FROM saved_internships WHERE student_id = ?', [$id]),
            'placement_status' => $current['status'] ?? null,
            'placement_id' => $current ? (int) $current['id'] : null,
            'progress_percent' => $current ? placement_json((int) $current['id'])['progress_percent'] : 0,
            'profile_completion' => user_json('student', $me)['profile_completion'],
            'unread_notifications' => $unread,
        ]);
    }

    if ($c['type'] === 'company') {
        $apps = fn(string $where) => (int) db_value(
            "SELECT COUNT(*) FROM applications a JOIN internships i ON i.id = a.internship_id WHERE i.company_id = ? $where",
            [$id]
        );
        $pl = fn(string $status) => (int) db_value('SELECT COUNT(*) FROM placements WHERE company_id = ? AND status = ?', [$id, $status]);
        $perVacancy = array_map(fn($r) => [
            'internship_id' => (int) $r['id'],
            'title' => $r['title'],
            'count' => (int) $r['cnt'],
        ], db_all(
            "SELECT i.id, i.title,
                    (SELECT COUNT(*) FROM applications a WHERE a.internship_id = i.id AND a.status <> 'withdrawn') AS cnt
               FROM internships i WHERE i.company_id = ? ORDER BY i.created_at DESC, i.id DESC",
            [$id]
        ));
        json_response([
            'vacancies' => (int) db_value('SELECT COUNT(*) FROM internships WHERE company_id = ?', [$id]),
            'open_vacancies' => (int) db_value('SELECT COUNT(*) FROM internships WHERE company_id = ? AND ' . OPEN_INTERNSHIP_SQL, [$id]),
            'applicants' => $apps("AND a.status <> 'withdrawn'"),
            'new_applicants' => $apps("AND a.status = 'pending'"),
            'interviews' => $apps("AND a.status = 'interview'"),
            'interns' => $pl('ongoing'),
            'pending_placements' => $pl('pending_approval'),
            'pending_reports' => (int) db_value(
                "SELECT COUNT(*) FROM progress_reports r JOIN placements p ON p.id = r.placement_id
                  WHERE p.company_id = ? AND r.status = 'submitted'",
                [$id]
            ),
            'applicants_per_vacancy' => $perVacancy,
            'unread_notifications' => $unread,
        ]);
    }

    // coordinator
    $n = fn(string $sql, array $params = []) => (int) db_value($sql, $params);
    $inactive = 0;
    foreach (db_all(PLACEMENT_SELECT . " WHERE p.status = 'ongoing'") as $row) {
        if (placement_finish($row)['inactive']) $inactive++;
    }
    json_response([
        'students' => $n('SELECT COUNT(*) FROM students'),
        'pending_students' => $n("SELECT COUNT(*) FROM students WHERE status = 'pending'"),
        'companies' => $n('SELECT COUNT(*) FROM companies'),
        'pending_companies' => $n("SELECT COUNT(*) FROM companies WHERE status = 'pending'"),
        'open_internships' => $n('SELECT COUNT(*) FROM internships WHERE ' . OPEN_INTERNSHIP_SQL),
        'pending_placements' => $n("SELECT COUNT(*) FROM placements WHERE status = 'pending_approval'"),
        'pending_approvals' => $n("SELECT COUNT(*) FROM approvals WHERE status = 'pending'"),
        'ongoing_placements' => $n("SELECT COUNT(*) FROM placements WHERE status = 'ongoing'"),
        'completed_placements' => $n("SELECT COUNT(*) FROM placements WHERE status = 'completed'"),
        'inactive_placements' => $inactive,
        'certificates_issued' => $n('SELECT COUNT(*) FROM placements WHERE certificate_no IS NOT NULL'),
        'pending_reports' => $n("SELECT COUNT(*) FROM progress_reports WHERE status = 'submitted'"),
        'posts' => $n('SELECT COUNT(*) FROM posts'),
        'certificates_ready' => $n(
            "SELECT COUNT(*) FROM placements p WHERE p.status = 'completed' AND p.certificate_no IS NULL
               AND EXISTS (SELECT 1 FROM evaluations e WHERE e.placement_id = p.id)"
        ),
        'unread_notifications' => $unread,
    ]);
});

// GET /notifications   (newest first)
$router->get('/notifications', function () {
    $c = auth();
    $rows = db_all(
        'SELECT * FROM notifications WHERE user_type = ? AND user_id = ? ORDER BY created_at DESC, id DESC LIMIT 300',
        [$c['type'], $c['id']]
    );
    json_response(array_map('notification_json', $rows));
});

// PUT /notifications/read-all
$router->put('/notifications/read-all', function () {
    $c = auth();
    db_query('UPDATE notifications SET is_read = 1 WHERE user_type = ? AND user_id = ? AND is_read = 0', [$c['type'], $c['id']]);
    json_response(null, 'All notifications marked as read');
});

// PUT /notifications/{id}/read
$router->put('/notifications/{id}/read', function ($p) {
    $c = auth();
    $n = db_one('SELECT * FROM notifications WHERE id = ?', [$p['id']]);
    if (!$n) fail(404, 'Notification not found');
    if ($n['user_type'] !== $c['type'] || (int) $n['user_id'] !== $c['id']) fail(403, 'This notification does not belong to you');
    db_query('UPDATE notifications SET is_read = 1 WHERE id = ?', [(int) $n['id']]);
    json_response(null, 'Marked as read');
});
