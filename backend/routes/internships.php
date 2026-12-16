<?php
// =============================================================
//  Internships (vacancies) + saved internships (SPEC section 5)
//  Everybody: browse open + not expired, detail.
//  Company (owner, approved): create / update / open-close / delete, own list.
//  Coordinator: feature / unfeature.  Student: save / unsave / saved list.
// =============================================================

/** @var Router $router */

const WORK_TYPES = ['onsite', 'remote', 'hybrid'];

function own_internship(array $c, int $id, bool $lock = false): array
{
    $i = internship_row($id, $lock);
    if ((int) $i['company_id'] !== $c['id']) fail(403, 'This internship does not belong to you');
    return $i;
}

function require_approved_company(array $c): void
{
    if (($c['row']['status'] ?? '') !== 'approved') {
        fail(403, 'Your company has not been approved yet. Please wait for coordinator approval.');
    }
}

/**
 * Validates the internship keys present in the body (all required ones when creating)
 * and returns column => value. Same rules as the mock backend.
 */
function internship_fields(?array $current): array
{
    if ($current === null) {
        require_fields(['title', 'category_id', 'description', 'location', 'work_type', 'slots', 'duration_weeks', 'deadline']);
    }
    $in = input();
    $f = [];
    foreach (['title', 'description', 'requirements', 'location'] as $k) {
        if (!has($k)) continue;
        if (in_array($k, ['title', 'description', 'location'], true) && str($k) === '') fail(422, "$k is required");
        $f[$k] = str_or_null($k);
    }
    if (isset($f['title']) && mb_strlen($f['title']) > 150) fail(422, 'title must be at most 150 characters');
    if (isset($f['location']) && mb_strlen($f['location']) > 120) fail(422, 'location must be at most 120 characters');
    if (has('category_id')) {
        $cid = int_value($in['category_id'], 'category_id');
        $cat = db_one('SELECT * FROM categories WHERE id = ?', [$cid]);
        if (!$cat || (int) $cat['is_active'] !== 1) fail(422, 'Category not found');
        $f['category_id'] = $cid;
    }
    if (has('work_type')) {
        if (!in_array(str('work_type'), WORK_TYPES, true)) fail(422, 'Invalid work_type');
        $f['work_type'] = str('work_type');
    }
    if (has('slots')) $f['slots'] = int_value($in['slots'], 'slots', 1, 100);
    if (has('duration_weeks')) $f['duration_weeks'] = int_value($in['duration_weeks'], 'duration_weeks', 1, 52);
    if (has('deadline')) {
        $d = valid_date(str('deadline'), 'deadline');
        if ($d < today()) fail(422, 'Deadline cannot be in the past');
        $f['deadline'] = $d;
    }
    if (has('start_date')) {
        $f['start_date'] = str('start_date') === '' ? null : valid_date(str('start_date'), 'start_date');
    }
    $start = array_key_exists('start_date', $f) ? $f['start_date'] : ($current['start_date'] ?? null);
    $deadline = $f['deadline'] ?? ($current['deadline'] ?? null);
    if ($start !== null && $deadline !== null && $start < $deadline) fail(422, 'Start date must be after the deadline');
    return $f;
}

// GET /internships?q=&category_id=&work_type=&location=&featured=1&sort=newest|deadline   (open + not expired)
$router->get('/internships', function () {
    $c = auth();
    $where = ["i.status = 'open'", '(i.deadline IS NULL OR i.deadline >= CURDATE())'];
    $params = [];
    $q = query('q');
    if ($q !== '') {
        $where[] = '(i.title LIKE ? OR i.description LIKE ? OR i.location LIKE ? OR co.company_name LIKE ? OR cat.name LIKE ?)';
        $like = '%' . $q . '%';
        array_push($params, $like, $like, $like, $like, $like);
    }
    if (ctype_digit(query('category_id'))) {
        $where[] = 'i.category_id = ?';
        $params[] = (int) query('category_id');
    }
    if (in_array(query('work_type'), WORK_TYPES, true)) {
        $where[] = 'i.work_type = ?';
        $params[] = query('work_type');
    }
    if (query('location') !== '') {
        $where[] = 'i.location LIKE ?';
        $params[] = '%' . query('location') . '%';
    }
    if (query('featured') === '1') $where[] = 'i.is_featured = 1';
    $order = query('sort') === 'deadline'
        ? 'i.deadline IS NULL, i.deadline ASC, i.id DESC'
        : 'i.created_at DESC, i.id DESC';
    $rows = db_all(
        'SELECT i.* FROM internships i
           LEFT JOIN companies co ON co.id = i.company_id
           LEFT JOIN categories cat ON cat.id = i.category_id
          WHERE ' . implode(' AND ', $where) . " ORDER BY $order",
        $params
    );
    json_response(array_map(fn($i) => internship_json($i, $c), $rows));
});

// GET /internships/{id}   (with nested company)
$router->get('/internships/{id}', function ($p) {
    $c = auth();
    json_response(internship_json(internship_row($p['id']), $c, true));
});

// GET /company/internships   (all own vacancies, newest first)
$router->get('/company/internships', function () {
    $c = auth(['company']);
    $rows = db_all('SELECT * FROM internships WHERE company_id = ? ORDER BY created_at DESC, id DESC', [$c['id']]);
    json_response(array_map(fn($i) => internship_json($i), $rows));
});

// POST /internships   (approved company)
$router->post('/internships', function () {
    $c = auth(['company']);
    require_approved_company($c);
    $f = internship_fields(null);
    $id = db_tx(function () use ($c, $f) {
        $cols = array_keys($f);
        db_query(
            'INSERT INTO internships (company_id, ' . implode(', ', $cols) . ", is_featured, status, created_at, updated_at)
             VALUES (?, " . implode(', ', array_fill(0, count($cols), '?')) . ", 0, 'open', NOW(), NOW())",
            [$c['id'], ...array_values($f)]
        );
        $id = db_insert_id();
        notify_coordinators('New internship', "{$c['row']['company_name']} posted \"{$f['title']}\"", 'application', $id);
        return $id;
    });
    json_created(internship_json(internship_row($id)), 'Internship published');
});

// PUT /internships/{id}   (approved company owner; any subset of the fields)
$router->put('/internships/{id}', function ($p) {
    $c = auth(['company']);
    require_approved_company($c);
    $i = own_internship($c, $p['id']);
    $f = internship_fields($i);
    if ($f) {
        $sets = implode(', ', array_map(fn($k) => "$k = ?", array_keys($f)));   // whitelisted keys
        db_query("UPDATE internships SET $sets, updated_at = NOW() WHERE id = ?", [...array_values($f), (int) $i['id']]);
    }
    json_response(internship_json(internship_row((int) $i['id'])), 'Internship updated');
});

// PUT /internships/{id}/status {status: open|closed}   (company owner)
$router->put('/internships/{id}/status', function ($p) {
    $c = auth(['company']);
    $i = own_internship($c, $p['id']);
    $st = str('status');
    if (!in_array($st, ['open', 'closed'], true)) fail(422, 'status must be open or closed');
    db_query('UPDATE internships SET status = ?, updated_at = NOW() WHERE id = ?', [$st, (int) $i['id']]);
    json_response(internship_json(internship_row((int) $i['id'])), $st === 'open' ? 'Internship opened' : 'Internship closed');
});

// DELETE /internships/{id}   (company owner; 409 when placements are linked)
$router->delete('/internships/{id}', function ($p) {
    $c = auth(['company']);
    $i = own_internship($c, $p['id']);
    if ((int) db_value('SELECT COUNT(*) FROM placements WHERE internship_id = ?', [(int) $i['id']]) > 0) {
        fail(409, 'Cannot delete: placements are linked to it. Close it instead.');
    }
    db_tx(function () use ($i) {
        db_query('DELETE FROM applications WHERE internship_id = ?', [(int) $i['id']]);
        db_query('DELETE FROM saved_internships WHERE internship_id = ?', [(int) $i['id']]);
        db_query('DELETE FROM internships WHERE id = ?', [(int) $i['id']]);
    });
    delete_upload($i['cover_image']);
    json_response(null, 'Internship deleted');
});

// PUT /internships/{id}/feature {is_featured}   (coordinator)
$router->put('/internships/{id}/feature', function ($p) {
    auth(['coordinator']);
    $i = internship_row($p['id']);
    $v = flag_value(input()['is_featured'] ?? 0);
    db_query('UPDATE internships SET is_featured = ?, updated_at = NOW() WHERE id = ?', [$v, (int) $i['id']]);
    if ($v === 1 && (int) $i['is_featured'] === 0) {
        notify('company', (int) $i['company_id'], 'Internship featured', "\"{$i['title']}\" is now featured on the home screen.", 'application', (int) $i['id']);
    }
    json_response(internship_json(internship_row((int) $i['id'])), $v === 1 ? 'Marked as featured' : 'Removed from featured');
});

// GET /coordinator/internships?q=&status=   (coordinator: every internship, incl. closed/expired – for featuring)
$router->get('/coordinator/internships', function () {
    auth(['coordinator']);
    $where = [];
    $params = [];
    if (in_array(query('status'), ['open', 'closed'], true)) {
        $where[] = 'i.status = ?';
        $params[] = query('status');
    }
    if (query('featured') === '1') $where[] = 'i.is_featured = 1';
    if (query('q') !== '') {
        $where[] = '(i.title LIKE ? OR co.company_name LIKE ?)';
        $like = '%' . query('q') . '%';
        array_push($params, $like, $like);
    }
    $rows = db_all(
        'SELECT i.* FROM internships i LEFT JOIN companies co ON co.id = i.company_id'
        . ($where ? ' WHERE ' . implode(' AND ', $where) : '') . ' ORDER BY i.is_featured DESC, i.created_at DESC, i.id DESC',
        $params
    );
    json_response(array_map(fn($i) => internship_json($i), $rows));
});

// GET /student/saved
$router->get('/student/saved', function () {
    $c = auth(['student']);
    $rows = db_all(
        'SELECT i.*, s.created_at AS saved_at FROM saved_internships s JOIN internships i ON i.id = s.internship_id
          WHERE s.student_id = ? ORDER BY s.created_at DESC, s.id DESC',
        [$c['id']]
    );
    json_response(array_map(function ($r) use ($c) {
        $savedAt = $r['saved_at'];
        unset($r['saved_at']);
        $m = internship_json($r, $c);
        $m['saved_at'] = $savedAt;
        return $m;
    }, $rows));
});

// POST /internships/{id}/save
$router->post('/internships/{id}/save', function ($p) {
    $c = auth(['student']);
    $i = internship_row($p['id']);
    if (db_value('SELECT id FROM saved_internships WHERE student_id = ? AND internship_id = ?', [$c['id'], (int) $i['id']]) !== null) {
        json_response(null, 'Already saved');
    }
    db_query('INSERT INTO saved_internships (student_id, internship_id, created_at) VALUES (?,?,NOW())', [$c['id'], (int) $i['id']]);
    json_created(null, 'Saved');
});

// DELETE /internships/{id}/save
$router->delete('/internships/{id}/save', function ($p) {
    $c = auth(['student']);
    db_query('DELETE FROM saved_internships WHERE student_id = ? AND internship_id = ?', [$c['id'], $p['id']]);
    json_response(null, 'Removed from saved');
});
