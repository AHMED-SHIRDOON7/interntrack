<?php
// =============================================================
//  Coordinator management + reports (SPEC section 5 "Coordinator management")
//  GET /coordinator/students?status=&q=  ·  PUT /coordinator/students/{id}/status {verified|blocked}
//  GET /coordinator/companies?status=&q= ·  PUT /coordinator/companies/{id}/status {approved|blocked}
//  GET /coordinator/students/{id} · GET /coordinator/companies/{id}  (public profile views)
//  GET /reports/summary
// =============================================================

/** @var Router $router */

/** status + q filter over a role table (newest first). $search: whitelisted columns. */
function people_query(string $table, array $search, array $statuses): array
{
    $where = [];
    $params = [];
    $st = query('status');
    if ($st !== '') {
        if (!in_array($st, $statuses, true)) fail(422, 'Invalid status');
        $where[] = 'status = ?';
        $params[] = $st;
    }
    $q = query('q');
    if ($q !== '') {
        $where[] = '(' . implode(' OR ', array_map(fn($c) => "$c LIKE ?", $search)) . ')';
        foreach ($search as $_) $params[] = '%' . $q . '%';
    }
    return db_all("SELECT * FROM $table" . ($where ? ' WHERE ' . implode(' AND ', $where) : '') . ' ORDER BY created_at DESC, id DESC', $params);
}

/**
 * verified/approved or blocked. Verifying a pending account resolves its approval request;
 * blocking logs the account out everywhere. Unblocking = verify/approve again.
 */
function set_account_status(string $type, int $id, string $st, array $caller): array
{
    $student = $type === 'student';
    $ok = $student ? 'verified' : 'approved';
    if (!in_array($st, [$ok, 'blocked'], true)) fail(422, "status must be $ok or blocked");
    $agency = config()['agency_name'];
    db_tx(function () use ($type, $id, $st, $ok, $student, $caller, $agency) {
        $acc = db_one('SELECT * FROM ' . role_table($type) . ' WHERE id = ? FOR UPDATE', [$id]);
        if (!$acc) fail(404, $student ? 'Student not found' : 'Company not found');
        if ($acc['status'] === $st) fail(409, ($student ? 'Student' : 'Company') . " is already $st");
        $wasPending = $acc['status'] === 'pending';
        db_query('UPDATE ' . role_table($type) . ' SET status = ?, updated_at = NOW() WHERE id = ?', [$st, $id]);
        if ($st === 'blocked') revoke_tokens($type, $id);
        if ($st === $ok && $wasPending) record_decision($type, $id, 'approved', null, $caller['id']);
        if ($st === $ok) {
            $wasBlocked = $acc['status'] === 'blocked';
            notify($type, $id,
                $wasBlocked ? 'Your account has been unblocked' : ($student ? 'Your account has been verified' : 'Your company has been approved'),
                $student ? 'You can now apply for internships.' : 'You can now post internships.', 'account', $id);
        } else {
            notify($type, $id, 'Your account has been blocked', "Please contact $agency.", 'account', $id);
        }
    });
    return db_one('SELECT * FROM ' . role_table($type) . ' WHERE id = ?', [$id]);
}

// GET /coordinator/students?status=&q=
$router->get('/coordinator/students', function () {
    auth(['coordinator']);
    $rows = people_query('students', ['full_name', 'email', 'institution', 'department'], ['pending', 'verified', 'blocked']);
    json_response(array_map('student_json', $rows));
});

// GET /coordinator/students/{id}   (coordinator any; company only for its own applicants/interns)
$router->get('/coordinator/students/{id}', function ($p) {
    $c = auth(['coordinator', 'company']);
    $s = db_one('SELECT * FROM students WHERE id = ?', [$p['id']]);
    if (!$s) fail(404, 'Student not found');
    if ($c['type'] === 'company') {
        $related = db_value(
            'SELECT a.id FROM applications a JOIN internships i ON i.id = a.internship_id WHERE a.student_id = ? AND i.company_id = ? LIMIT 1',
            [(int) $s['id'], $c['id']]
        );
        if ($related === null) fail(403, 'This student has not applied to your company');
    }
    json_response(student_json($s));
});

// PUT /coordinator/students/{id}/status {status: verified|blocked}
$router->put('/coordinator/students/{id}/status', function ($p) {
    $c = auth(['coordinator']);
    $st = str('status');
    $row = set_account_status('student', $p['id'], $st, $c);
    json_response(student_json($row), $st === 'verified' ? 'Student verified' : 'Student blocked');
});

// GET /coordinator/companies?status=&q=
$router->get('/coordinator/companies', function () {
    auth(['coordinator']);
    $rows = people_query('companies', ['company_name', 'email', 'industry', 'contact_person'], ['pending', 'approved', 'blocked']);
    json_response(array_map('company_json', $rows));
});

// GET /companies/{id}   (any logged-in user: public company page; blocked companies only for the coordinator)
$router->get('/companies/{id}', function ($p) {
    $c = auth();
    $co = db_one('SELECT * FROM companies WHERE id = ?', [$p['id']]);
    if (!$co || ($co['status'] === 'blocked' && $c['type'] !== 'coordinator')) fail(404, 'Company not found');
    $m = company_json($co);
    if ($c['type'] !== 'coordinator') unset($m['email'], $m['phone']);   // contact details stay with the agency
    $rows = db_all(
        "SELECT * FROM internships WHERE company_id = ? AND status = 'open' AND (deadline IS NULL OR deadline >= CURDATE())
          ORDER BY created_at DESC, id DESC",
        [(int) $co['id']]
    );
    $m['internships'] = array_map(fn($i) => internship_json($i, $c), $rows);
    json_response($m);
});

// PUT /coordinator/companies/{id}/status {status: approved|blocked}
$router->put('/coordinator/companies/{id}/status', function ($p) {
    $c = auth(['coordinator']);
    $st = str('status');
    $row = set_account_status('company', $p['id'], $st, $c);
    json_response(company_json($row), $st === 'approved' ? 'Company approved' : 'Company blocked');
});

// GET /reports/summary   {totals, by_category, by_company, by_status, monthly}
$router->get('/reports/summary', function () {
    auth(['coordinator']);
    $count = fn(string $sql) => (int) db_value($sql);
    $byCategory = array_map(fn($r) => [
        'category_id' => (int) $r['id'],
        'name' => $r['name'],
        'color' => $r['color'],
        'icon' => $r['icon'],
        'count' => (int) $r['cnt'],
    ], db_all(
        "SELECT cat.id, cat.name, cat.color, cat.icon,
                (SELECT COUNT(*) FROM placements p JOIN internships i ON i.id = p.internship_id
                  WHERE i.category_id = cat.id AND p.status <> 'rejected') AS cnt
           FROM categories cat ORDER BY cat.id"
    ));
    $byCompany = array_map(fn($r) => [
        'company_id' => (int) $r['id'],
        'company_name' => $r['company_name'],
        'count' => (int) $r['cnt'],
    ], db_all(
        "SELECT co.id, co.company_name,
                (SELECT COUNT(*) FROM placements p WHERE p.company_id = co.id AND p.status <> 'rejected') AS cnt
           FROM companies co ORDER BY cnt DESC, co.company_name"
    ));
    $byStatus = [];
    foreach (PLACEMENT_STATUSES as $s) {
        $byStatus[$s] = (int) db_value('SELECT COUNT(*) FROM placements WHERE status = ?', [$s]);
    }
    $monthly = [];
    for ($k = 5; $k >= 0; $k--) {
        $first = new DateTime('first day of this month');
        $first->modify("-$k month");
        $key = $first->format('Y-m');
        $monthly[] = [
            'month' => $key,
            'label' => $first->format('M'),
            'placements' => (int) db_value("SELECT COUNT(*) FROM placements WHERE DATE_FORMAT(created_at, '%Y-%m') = ?", [$key]),
            'applications' => (int) db_value("SELECT COUNT(*) FROM applications WHERE DATE_FORMAT(applied_at, '%Y-%m') = ?", [$key]),
        ];
    }
    json_response([
        'totals' => [
            'students' => $count('SELECT COUNT(*) FROM students'),
            'companies' => $count('SELECT COUNT(*) FROM companies'),
            'internships' => $count('SELECT COUNT(*) FROM internships'),
            'applications' => $count('SELECT COUNT(*) FROM applications'),
            'placements' => $count('SELECT COUNT(*) FROM placements'),
            'certificates' => $count('SELECT COUNT(*) FROM placements WHERE certificate_no IS NOT NULL'),
        ],
        'by_category' => $byCategory,
        'by_company' => $byCompany,
        'by_status' => $byStatus,
        'monthly' => $monthly,
    ]);
});
