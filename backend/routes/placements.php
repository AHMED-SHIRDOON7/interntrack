<?php
// =============================================================
//  Placements module (SPEC section 4 + 5)
//  Coordinator: list all + filters, detail, approve / reject, edit dates & supervisor,
//               complete / terminate, issue certificate, delete rejected placements.
//  Company:     own interns, detail, edit supervisor & dates (pending/ongoing), complete / terminate.
//  Student:     own placements (read-only) + certificate.
//  Placements are created automatically when a company selects an applicant
//  (PUT /applications/{id}/status → status=selected, see routes still to be written).
// =============================================================

/** @var Router $router */

const PLACEMENT_STATUSES = ['pending_approval', 'ongoing', 'completed', 'terminated', 'rejected'];

// GET /placements?status=&company_id=&inactive=1&q=   (filtered by role)
$router->get('/placements', function () {
    $c = auth();
    $where = [];
    $params = [];
    if ($c['type'] === 'student') {
        $where[] = 'p.student_id = ?';
        $params[] = $c['id'];
    } elseif ($c['type'] === 'company') {
        $where[] = 'p.company_id = ?';
        $params[] = $c['id'];
    }
    $status = query('status');
    if ($status !== '') {
        if (!in_array($status, PLACEMENT_STATUSES, true)) fail(422, 'Invalid status');
        $where[] = 'p.status = ?';
        $params[] = $status;
    }
    $companyId = query('company_id');
    if ($companyId !== '' && ctype_digit($companyId)) {
        $where[] = 'p.company_id = ?';
        $params[] = (int) $companyId;
    }
    $q = query('q');
    if ($q !== '') {
        $where[] = '(s.full_name LIKE ? OR i.title LIKE ? OR c.company_name LIKE ? OR s.institution LIKE ?)';
        $like = '%' . $q . '%';
        array_push($params, $like, $like, $like, $like);
    }
    $sql = PLACEMENT_SELECT . ($where ? ' WHERE ' . implode(' AND ', $where) : '') . ' ORDER BY p.created_at DESC, p.id DESC';
    $out = array_map(fn($row) => placement_finish($row), db_all($sql, $params));
    // inactive = ongoing with no report for 7+ days (computed like the mock backend)
    if (query('inactive') === '1') $out = array_values(array_filter($out, fn($p) => $p['inactive'] === true));
    json_response($out);
});

// GET /placements/{id}   (incl. progress_reports, evaluation, student, company, internship)
$router->get('/placements/{id}', function ($p) {
    $c = auth();
    $pl = placement_for($c, $p['id']);
    json_response(placement_json((int) $pl['id'], true));
});

// PUT /placements/{id} {start_date?, end_date?, workplace_supervisor?}
// company owner while pending_approval/ongoing; coordinator any time
$router->put('/placements/{id}', function ($p) {
    $c = auth(['company', 'coordinator']);
    $pl = placement_for($c, $p['id']);
    if ($c['type'] === 'company' && !in_array($pl['status'], ['pending_approval', 'ongoing'], true)) {
        fail(409, 'Only a pending or ongoing placement can be edited');
    }
    if (!has('start_date') && !has('end_date') && !has('workplace_supervisor')) {
        fail(422, 'Nothing to update: send start_date, end_date or workplace_supervisor');
    }
    $start = has('start_date') ? valid_date(str('start_date'), 'start_date') : $pl['start_date'];
    $end = has('end_date') ? valid_date(str('end_date'), 'end_date') : $pl['end_date'];
    if ($start !== null && $end !== null && strtotime($end) <= strtotime($start)) {
        fail(422, 'End date must be after the start date');
    }
    $supervisor = $pl['workplace_supervisor'];
    if (has('workplace_supervisor')) {
        $supervisor = str_or_null('workplace_supervisor');
        if ($supervisor !== null && mb_strlen($supervisor) > 120) fail(422, 'workplace_supervisor must be at most 120 characters');
    }

    db_tx(function () use ($c, $pl, $start, $end, $supervisor) {
        db_query(
            'UPDATE placements SET start_date = ?, end_date = ?, workplace_supervisor = ?, updated_at = NOW() WHERE id = ?',
            [$start, $end, $supervisor, (int) $pl['id']]
        );
        $title = (string) db_value('SELECT title FROM internships WHERE id = ?', [(int) $pl['internship_id']]);
        $what = "Dates: $start – $end · Supervisor: " . ($supervisor ?? '-');
        notify('student', (int) $pl['student_id'], 'Placement details updated', "\"$title\" — $what", 'placement', (int) $pl['id']);
        if ($c['type'] === 'coordinator') {
            notify('company', (int) $pl['company_id'], 'Placement details updated', "The coordinator updated \"$title\" — $what", 'placement', (int) $pl['id']);
        }
    });
    json_response(placement_json((int) $pl['id']), 'Placement updated');
});

// DELETE /placements/{id}   (coordinator; only rejected — also removes its approvals, reports and evaluation)
$router->delete('/placements/{id}', function ($p) {
    auth(['coordinator']);
    $pl = placement_row($p['id']);
    if ($pl['status'] !== 'rejected') fail(409, 'Only rejected placements can be deleted');
    db_tx(function () use ($pl) {
        $id = (int) $pl['id'];
        db_query("DELETE FROM approvals WHERE entity_type = 'placement' AND entity_id = ?", [$id]);
        db_query('DELETE FROM progress_reports WHERE placement_id = ?', [$id]);
        db_query('DELETE FROM evaluations WHERE placement_id = ?', [$id]);
        db_query('DELETE FROM placements WHERE id = ?', [$id]);
    });
    json_response(null, 'Placement deleted');
});

// PUT /placements/{id}/approve {note?}   (coordinator) — same rules as PUT /approvals/{id}
$router->put('/placements/{id}/approve', function ($p) {
    $c = auth(['coordinator']);
    db_tx(function () use ($p, $c) {
        $pl = db_one('SELECT * FROM placements WHERE id = ? FOR UPDATE', [$p['id']]);
        if (!$pl) fail(404, 'Placement not found');
        decide_placement($pl, 'approved', str_or_null('note'), $c);
    });
    json_response(placement_json($p['id']), 'Placement approved');
});

// PUT /placements/{id}/reject {note}   (coordinator)
$router->put('/placements/{id}/reject', function ($p) {
    $c = auth(['coordinator']);
    db_tx(function () use ($p, $c) {
        $pl = db_one('SELECT * FROM placements WHERE id = ? FOR UPDATE', [$p['id']]);
        if (!$pl) fail(404, 'Placement not found');
        if ($pl['status'] !== 'pending_approval') fail(409, 'This placement is not pending approval');
        require_fields(['note']);
        decide_placement($pl, 'rejected', str('note'), $c);
    });
    json_response(placement_json($p['id']), 'Placement rejected');
});

// PUT /placements/{id}/supervisor {workplace_supervisor}   (company)
$router->put('/placements/{id}/supervisor', function ($p) {
    $c = auth(['company']);
    $pl = placement_for($c, $p['id']);
    require_fields(['workplace_supervisor']);
    $sup = str('workplace_supervisor');
    if (mb_strlen($sup) > 120) fail(422, 'workplace_supervisor must be at most 120 characters');
    db_tx(function () use ($pl, $sup) {
        db_query('UPDATE placements SET workplace_supervisor = ?, updated_at = NOW() WHERE id = ?', [$sup, (int) $pl['id']]);
        notify('student', (int) $pl['student_id'], 'New supervisor', "Your workplace supervisor: $sup", 'placement', (int) $pl['id']);
    });
    json_response(placement_json((int) $pl['id']), 'Supervisor saved');
});

// PUT /placements/{id}/status {status: completed|terminated}   (company owner or coordinator; only ongoing)
$router->put('/placements/{id}/status', function ($p) {
    $c = auth(['company', 'coordinator']);
    $pl = placement_for($c, $p['id']);
    $st = str('status');
    if (!in_array($st, ['completed', 'terminated'], true)) fail(422, 'status must be completed or terminated');
    if ($pl['status'] !== 'ongoing') fail(409, 'Only an ongoing placement can be changed');

    db_tx(function () use ($c, $pl, $st) {
        if ($st === 'completed') {
            db_query("UPDATE placements SET status = 'completed', end_date = CURDATE(), updated_at = NOW() WHERE id = ?", [(int) $pl['id']]);
        } else {
            db_query("UPDATE placements SET status = 'terminated', updated_at = NOW() WHERE id = ?", [(int) $pl['id']]);
        }
        $title = (string) db_value('SELECT title FROM internships WHERE id = ?', [(int) $pl['internship_id']]);
        $completed = $st === 'completed';
        notify('student', (int) $pl['student_id'], $completed ? 'Internship completed' : 'Internship terminated',
            $completed ? "Congratulations! Your internship \"$title\" is completed." : "Your internship \"$title\" was terminated.", 'placement', (int) $pl['id']);
        if ($c['type'] === 'company') {
            notify_coordinators("Placement $st", "{$c['row']['company_name']}: \"$title\" — $st", 'placement', (int) $pl['id']);
            if ($completed && db_value('SELECT id FROM evaluations WHERE placement_id = ?', [(int) $pl['id']])) {
                notify_coordinators('Certificate ready to issue', "\"$title\" is completed and evaluated.", 'evaluation', (int) $pl['id']);
            }
        } else {
            notify('company', (int) $pl['company_id'], "Placement $st", "Coordinator: \"$title\" — $st", 'placement', (int) $pl['id']);
        }
    });
    json_response(placement_json((int) $pl['id']), $st === 'completed' ? 'Placement completed' : 'Placement terminated');
});

// POST /placements/{id}/certificate   (coordinator; completed + evaluated + not issued yet)
$router->post('/placements/{id}/certificate', function ($p) {
    auth(['coordinator']);
    $no = db_tx(function () use ($p) {
        $pl = db_one('SELECT * FROM placements WHERE id = ? FOR UPDATE', [$p['id']]);
        if (!$pl) fail(404, 'Placement not found');
        if ($pl['status'] !== 'completed') fail(409, 'A certificate can only be issued for a completed placement');
        if (!db_value('SELECT id FROM evaluations WHERE placement_id = ?', [(int) $pl['id']])) {
            fail(409, 'The company has not evaluated the student yet');
        }
        if ($pl['certificate_no'] !== null) fail(409, 'Certificate already issued');
        $year = date('Y');
        // next number of the year: ITP-YYYY-0001, ITP-YYYY-0002 ...
        $n = (int) db_value('SELECT COALESCE(MAX(CAST(SUBSTRING(certificate_no, 10) AS UNSIGNED)), 0) FROM placements WHERE certificate_no LIKE ?', ["ITP-$year-%"]) + 1;
        $no = sprintf('ITP-%s-%04d', $year, $n);
        db_query('UPDATE placements SET certificate_no = ?, certificate_date = CURDATE(), updated_at = NOW() WHERE id = ?', [$no, (int) $pl['id']]);
        notify('student', (int) $pl['student_id'], 'Your certificate is ready!',
            "Certificate $no has been issued. Download it from \"My Internship\".", 'evaluation', (int) $pl['id']);
        return $no;
    });
    json_response(placement_json($p['id']), "Certificate $no issued");
});
