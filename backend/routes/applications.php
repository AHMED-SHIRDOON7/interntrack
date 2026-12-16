<?php
// =============================================================
//  Applications & interviews (SPEC section 4 + 5)
//  Student: apply (cover letter + CV), own list, withdraw (pending/shortlisted only).
//  Company: list for own vacancies, detail, status pipeline
//     pending → shortlisted → interview (date + location) → selected; or rejected at any open step.
//     selected ⇒ placement pending_approval + approval row + coordinators notified.
// =============================================================

/** @var Router $router */

function application_row(int $id, bool $lock = false): array
{
    $a = db_one('SELECT * FROM applications WHERE id = ?' . ($lock ? ' FOR UPDATE' : ''), [$id]);
    if (!$a) fail(404, 'Application not found');
    return $a;
}

// POST /internships/{id}/apply {cover_letter, attach_cv}
$router->post('/internships/{id}/apply', function ($p) {
    $c = auth(['student']);
    $agency = config()['agency_name'];
    $id = db_tx(function () use ($c, $p, $agency) {
        $i = internship_row($p['id'], true);
        $me = db_one('SELECT * FROM students WHERE id = ? FOR UPDATE', [$c['id']]);
        if ($me['status'] !== 'verified') {
            fail(403, "Your account is not verified yet. Please wait for verification by $agency.");
        }
        if ($i['status'] !== 'open') fail(409, 'This internship is closed');
        if ($i['deadline'] !== null && $i['deadline'] < today()) fail(409, 'The application deadline has passed');
        $busy = (int) db_value(
            "SELECT COUNT(*) FROM placements WHERE student_id = ? AND status IN ('pending_approval','ongoing')",
            [$c['id']]
        );
        if ($busy > 0) fail(409, 'You already have an ongoing placement or one pending approval');
        $existing = db_one('SELECT * FROM applications WHERE student_id = ? AND internship_id = ? FOR UPDATE', [$c['id'], (int) $i['id']]);
        if ($existing && $existing['status'] !== 'withdrawn') fail(409, 'You have already applied for this internship');
        $letter = str('cover_letter');
        if (mb_strlen($letter) < 30) fail(422, 'Cover letter must be at least 30 characters');
        $attach = flag_value(input()['attach_cv'] ?? 0);
        if ($attach && empty($me['cv_file'])) fail(422, 'You have no CV. Please upload your CV first.');

        if ($existing) {
            // UNIQUE(student_id, internship_id): re-applying re-opens the withdrawn row
            db_query(
                "UPDATE applications SET cover_letter = ?, attach_cv = ?, status = 'pending', interview_date = NULL,
                        interview_location = NULL, interview_note = NULL, company_note = NULL, applied_at = NOW(), updated_at = NOW()
                  WHERE id = ?",
                [$letter, $attach, (int) $existing['id']]
            );
            $aid = (int) $existing['id'];
        } else {
            db_query(
                "INSERT INTO applications (student_id, internship_id, cover_letter, attach_cv, status, applied_at, updated_at)
                 VALUES (?,?,?,?,'pending',NOW(),NOW())",
                [$c['id'], (int) $i['id'], $letter, $attach]
            );
            $aid = db_insert_id();
        }
        notify('company', (int) $i['company_id'], 'New application', "{$me['full_name']} applied for \"{$i['title']}\"", 'application', $aid);
        notify('student', $c['id'], 'Application submitted', "You applied for \"{$i['title']}\". The company will review it.", 'application', $aid);
        return $aid;
    });
    json_created(application_json(application_row($id)), 'Your application was submitted successfully');
});

// GET /student/applications   (newest first)
$router->get('/student/applications', function () {
    $c = auth(['student']);
    $rows = db_all('SELECT * FROM applications WHERE student_id = ? ORDER BY applied_at DESC, id DESC', [$c['id']]);
    json_response(array_map(fn($a) => application_json($a), $rows));
});

// PUT /applications/{id}/withdraw   (student owner; pending / shortlisted only)
$router->put('/applications/{id}/withdraw', function ($p) {
    $c = auth(['student']);
    $a = application_row($p['id']);
    if ((int) $a['student_id'] !== $c['id']) fail(403, 'This application does not belong to you');
    if (!in_array($a['status'], ['pending', 'shortlisted'], true)) {
        fail(409, "The application cannot be withdrawn at this stage ({$a['status']})");
    }
    db_tx(function () use ($a, $c) {
        db_query("UPDATE applications SET status = 'withdrawn', updated_at = NOW() WHERE id = ?", [(int) $a['id']]);
        $i = db_one('SELECT company_id, title FROM internships WHERE id = ?', [(int) $a['internship_id']]);
        if ($i) {
            notify('company', (int) $i['company_id'], 'Application withdrawn',
                "{$c['row']['full_name']} withdrew the application for \"{$i['title']}\"", 'application', (int) $a['id']);
        }
    });
    json_response(application_json(application_row((int) $a['id'])), 'Application withdrawn');
});

// GET /company/applications?internship_id=&status=
$router->get('/company/applications', function () {
    $c = auth(['company']);
    $where = ['i.company_id = ?'];
    $params = [$c['id']];
    if (ctype_digit(query('internship_id'))) {
        $where[] = 'a.internship_id = ?';
        $params[] = (int) query('internship_id');
    }
    if (query('status') !== '') {
        $where[] = 'a.status = ?';
        $params[] = query('status');
    }
    $rows = db_all(
        'SELECT a.* FROM applications a JOIN internships i ON i.id = a.internship_id WHERE ' . implode(' AND ', $where)
        . ' ORDER BY a.applied_at DESC, a.id DESC',
        $params
    );
    json_response(array_map(fn($a) => application_json($a), $rows));
});

// GET /applications/{id}   (student owner, company owner, coordinator) — nested student + internship
$router->get('/applications/{id}', function ($p) {
    $c = auth();
    $a = application_row($p['id']);
    $companyId = (int) db_value('SELECT company_id FROM internships WHERE id = ?', [(int) $a['internship_id']]);
    $allowed = match ($c['type']) {
        'student' => (int) $a['student_id'] === $c['id'],
        'company' => $companyId === $c['id'],
        default => true,
    };
    if (!$allowed) fail(403, 'This application does not concern you');
    json_response(application_json($a, true));
});

// PUT /applications/{id}/status {status, interview_date?, interview_location?, interview_note?, company_note?}
$router->put('/applications/{id}/status', function ($p) {
    $c = auth(['company']);
    require_approved_company($c);
    $to = str('status');
    $agency = config()['agency_name'];

    $id = db_tx(function () use ($c, $p, $to, $agency) {
        $a = application_row($p['id'], true);
        $i = own_internship($c, (int) $a['internship_id'], true);
        $from = $a['status'];
        $allowed = [
            'pending' => ['shortlisted', 'rejected'],
            'shortlisted' => ['interview', 'selected', 'rejected'],
            'interview' => ['interview', 'selected', 'rejected'],
        ];
        if (!in_array($to, $allowed[$from] ?? [], true)) {
            fail(409, "Application status cannot change from \"$from\" to \"$to\"");
        }
        $f = ['status' => $to];
        if ($to === 'interview') {
            require_fields(['interview_date', 'interview_location']);
            $ts = strtotime(str('interview_date'));
            if ($ts === false) fail(422, 'Invalid interview_date (YYYY-MM-DD HH:MM:SS)');
            if ($ts < time()) fail(422, 'Interview date must be in the future');
            if (mb_strlen(str('interview_location')) > 200) fail(422, 'interview_location must be at most 200 characters');
            $f['interview_date'] = date('Y-m-d H:i:s', $ts);
            $f['interview_location'] = str('interview_location');
            $f['interview_note'] = str_or_null('interview_note');
        }
        if ($to === 'selected') {
            if (taken_slots((int) $i['id'], true) >= (int) $i['slots']) fail(409, 'All slots for this internship are filled');
            $busy = (int) db_value(
                "SELECT COUNT(*) FROM placements WHERE student_id = ? AND status IN ('pending_approval','ongoing')",
                [(int) $a['student_id']]
            );
            if ($busy > 0) fail(409, 'This student already has an ongoing or pending placement');
        }
        if (has('company_note')) $f['company_note'] = str_or_null('company_note');

        $sets = implode(', ', array_map(fn($k) => "$k = ?", array_keys($f)));
        db_query("UPDATE applications SET $sets, updated_at = NOW() WHERE id = ?", [...array_values($f), (int) $a['id']]);

        $sid = (int) $a['student_id'];
        $aid = (int) $a['id'];
        $title = $i['title'];
        switch ($to) {
            case 'shortlisted':
                notify('student', $sid, 'You have been shortlisted', "Your application for \"$title\" has been shortlisted.", 'application', $aid);
                break;
            case 'interview':
                notify('student', $sid, 'Interview scheduled', "\"$title\": {$f['interview_date']} — {$f['interview_location']}", 'application', $aid);
                break;
            case 'rejected':
                notify('student', $sid, 'Application not accepted', "Unfortunately, your application for \"$title\" was not accepted.", 'application', $aid);
                break;
            case 'selected':
                $start = ($i['start_date'] === null || $i['start_date'] < today()) ? today() : $i['start_date'];
                $end = date('Y-m-d', strtotime($start . ' +' . (7 * (int) $i['duration_weeks']) . ' days'));
                db_query(
                    "INSERT INTO placements (application_id, student_id, internship_id, company_id, start_date, end_date, status, created_at, updated_at)
                     VALUES (?,?,?,?,?,?,'pending_approval',NOW(),NOW())",
                    [$aid, $sid, (int) $i['id'], $c['id'], $start, $end]
                );
                $pid = db_insert_id();
                open_approval('placement', $pid);
                notify('student', $sid, 'You have been selected!',
                    "The company selected you for \"$title\". $agency will now review the placement.", 'placement', $pid);
                $sname = (string) db_value('SELECT full_name FROM students WHERE id = ?', [$sid]);
                notify_coordinators('Placement pending approval', "{$c['row']['company_name']} selected $sname — \"$title\"", 'placement', $pid);
                break;
        }
        return (int) $a['id'];
    });

    $msg = match ($to) {
        'shortlisted' => 'Applicant shortlisted',
        'interview' => 'Interview scheduled',
        'selected' => 'Applicant selected — placement is awaiting coordinator approval',
        default => 'Application rejected',
    };
    json_response(application_json(application_row($id)), $msg);
});
