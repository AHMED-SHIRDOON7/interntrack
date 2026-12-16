<?php
// =============================================================
//  Approvals module (SPEC section 5 "Approvals (module)")
//  Coordinator: list / filter / search, detail, approve / reject (note) / reopen, delete resolved rows.
//  Student & company: read-only (GET /my/approvals, GET /approvals/{id} when it concerns them).
// =============================================================

/** @var Router $router */

function approval_row(int $id, bool $lock = false): array
{
    $a = db_one('SELECT * FROM approvals WHERE id = ?' . ($lock ? ' FOR UPDATE' : ''), [$id]);
    if (!$a) fail(404, 'Approval not found');
    return $a;
}

// GET /approvals?entity_type=&status=&q=   (coordinator) — pending first, then most recently changed
$router->get('/approvals', function () {
    auth(['coordinator']);
    $where = [];
    $params = [];
    $type = query('entity_type');
    if ($type !== '') {
        if (!in_array($type, ['student', 'company', 'placement'], true)) fail(422, 'Invalid entity_type');
        $where[] = 'entity_type = ?';
        $params[] = $type;
    }
    $status = query('status');
    if ($status !== '') {
        if (!in_array($status, APPROVAL_DECISIONS, true)) fail(422, 'Invalid status');
        $where[] = 'status = ?';
        $params[] = $status;
    }
    $sql = 'SELECT * FROM approvals' . ($where ? ' WHERE ' . implode(' AND ', $where) : '')
        . " ORDER BY (status = 'pending') DESC, updated_at DESC, id DESC";
    $out = array_map(fn($a) => approval_json($a), db_all($sql, $params));

    // q searches the joined display fields (name, institution/company, email, note)
    $q = mb_strtolower(query('q'));
    if ($q !== '') {
        $out = array_values(array_filter($out, function ($a) use ($q) {
            foreach (['display_name', 'subtitle', 'email', 'note'] as $k) {
                if (str_contains(mb_strtolower((string) ($a[$k] ?? '')), $q)) return true;
            }
            return false;
        }));
    }
    json_response($out);
});

// GET /approvals/{id}   (coordinator, or the student/company it concerns) — includes `entity`
$router->get('/approvals/{id}', function ($p) {
    $c = auth();
    $a = approval_row($p['id']);
    if ($c['type'] !== 'coordinator' && !approval_concerns($a, $c)) fail(403, 'This approval does not concern you');
    json_response(approval_json($a, true));
});

// PUT /approvals/{id} {status: approved|rejected|pending, note}   (coordinator)
// Updates the approval row AND the entity (student/company status or placement) in one transaction.
$router->put('/approvals/{id}', function ($p) {
    $c = auth(['coordinator']);
    require_fields(['status']);
    $status = str('status');
    if (!in_array($status, APPROVAL_DECISIONS, true)) fail(422, 'status must be approved, rejected or pending');
    if ($status === 'rejected' && str('note') === '') fail(422, 'A note is required when rejecting');
    $note = str_or_null('note');

    $id = db_tx(function () use ($p, $c, $status, $note) {
        $a = approval_row($p['id'], true);
        if ($a['status'] === $status) fail(409, "This request is already $status");
        $latest = latest_approval($a['entity_type'], (int) $a['entity_id']);
        if ((int) $latest['id'] !== (int) $a['id']) fail(409, "Only the latest request of this {$a['entity_type']} can be changed");

        $eid = (int) $a['entity_id'];
        switch ($a['entity_type']) {
            case 'student':
                $s = db_one('SELECT * FROM students WHERE id = ? FOR UPDATE', [$eid]);
                if (!$s) fail(404, 'Student not found');
                decide_account('student', $s, $status, $note, $c, $a);
                break;
            case 'company':
                $co = db_one('SELECT * FROM companies WHERE id = ? FOR UPDATE', [$eid]);
                if (!$co) fail(404, 'Company not found');
                decide_account('company', $co, $status, $note, $c, $a);
                break;
            default:
                $pl = db_one('SELECT * FROM placements WHERE id = ? FOR UPDATE', [$eid]);
                if (!$pl) fail(404, 'Placement not found');
                decide_placement($pl, $status, $note, $c, $a);
        }
        return (int) $a['id'];
    });

    $msg = match ($status) {
        'approved' => 'Request approved',
        'rejected' => 'Request rejected',
        default => 'Request reopened (pending)',
    };
    json_response(approval_json(approval_row($id), true), $msg);
});

// DELETE /approvals/{id}   (coordinator; only approved/rejected rows — history clean-up)
$router->delete('/approvals/{id}', function ($p) {
    auth(['coordinator']);
    $a = approval_row($p['id']);
    if ($a['status'] === 'pending') fail(409, 'A pending request cannot be deleted; approve or reject it first');
    db_query('DELETE FROM approvals WHERE id = ?', [(int) $a['id']]);
    json_response(null, 'Approval record deleted');
});

// GET /my/approvals   (student or company: own account + own placements, newest change first)
$router->get('/my/approvals', function () {
    $c = auth(['student', 'company']);
    $placementCol = $c['type'] === 'student' ? 'student_id' : 'company_id';
    $rows = db_all(
        "SELECT * FROM approvals
          WHERE (entity_type = ? AND entity_id = ?)
             OR (entity_type = 'placement' AND entity_id IN (SELECT id FROM placements WHERE $placementCol = ?))
          ORDER BY updated_at DESC, id DESC",
        [$c['type'], $c['id'], $c['id']]
    );
    json_response(array_map(fn($a) => approval_json($a), $rows));
});
