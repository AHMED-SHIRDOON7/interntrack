<?php
// =============================================================
//  Weekly progress reports + evaluation (SPEC section 4 + 5)
//  Student: submit (ongoing placement, one per week), edit (approved = locked; needs_revision → submitted).
//  Company: review (approved | needs_revision + comment), evaluate (5 criteria 1–5, once, editable).
//  Coordinator: comment on any report.
// =============================================================

/** @var Router $router */

function report_row(int $id): array
{
    $r = db_one('SELECT * FROM progress_reports WHERE id = ?', [$id]);
    if (!$r) fail(404, 'Report not found');
    return $r;
}

function validate_report(bool $creating): void
{
    if ($creating) require_fields(['week_no', 'report_date', 'tasks', 'hours']);
    if (has('tasks') && mb_strlen(str('tasks')) < 20) fail(422, 'Tasks must be at least 20 characters');
    if (has('hours')) int_value(input()['hours'], 'hours', 1, 80);
    if (has('report_date')) valid_date(str('report_date'), 'report_date');
}

function placement_weeks(array $pl): int
{
    return (int) (db_value('SELECT duration_weeks FROM internships WHERE id = ?', [(int) $pl['internship_id']]) ?? 52);
}

// GET /placements/{id}/progress
$router->get('/placements/{id}/progress', function ($p) {
    $c = auth();
    $pl = placement_for($c, $p['id']);
    json_response(array_map('report_json', db_all('SELECT * FROM progress_reports WHERE placement_id = ? ORDER BY week_no', [(int) $pl['id']])));
});

// POST /placements/{id}/progress {week_no, report_date, tasks, skills_learned?, challenges?, hours}   (student owner)
$router->post('/placements/{id}/progress', function ($p) {
    $c = auth(['student']);
    $pl = placement_for($c, $p['id']);
    if ($pl['status'] !== 'ongoing') fail(409, 'Reports can only be submitted for an ongoing placement');
    validate_report(true);
    $week = int_value(input()['week_no'], 'week_no', 1, placement_weeks($pl));
    if (db_value('SELECT id FROM progress_reports WHERE placement_id = ? AND week_no = ?', [(int) $pl['id'], $week]) !== null) {
        fail(409, "A report for Week $week has already been submitted");
    }
    $id = db_tx(function () use ($c, $pl, $week) {
        db_query(
            "INSERT INTO progress_reports (placement_id, week_no, report_date, tasks, skills_learned, challenges, hours, status, created_at, updated_at)
             VALUES (?,?,?,?,?,?,?,'submitted',NOW(),NOW())",
            [(int) $pl['id'], $week, str('report_date'), str('tasks'), str_or_null('skills_learned'), str_or_null('challenges'),
             int_value(input()['hours'], 'hours', 1, 80)]
        );
        $id = db_insert_id();
        notify('company', (int) $pl['company_id'], 'New progress report', "{$c['row']['full_name']} submitted Week $week", 'progress', (int) $pl['id']);
        return $id;
    });
    json_created(report_json(report_row($id)), "Week $week report submitted");
});

// PUT /progress/{id}   (student owner; approved = locked; needs_revision → submitted)
$router->put('/progress/{id}', function ($p) {
    $c = auth(['student']);
    $r = report_row($p['id']);
    $pl = placement_for($c, (int) $r['placement_id']);
    if ($r['status'] === 'approved') fail(409, 'An approved report cannot be edited');
    if ($pl['status'] !== 'ongoing') fail(409, 'This placement is not ongoing');
    validate_report(false);
    $f = [];
    if (has('week_no')) {
        $w = int_value(input()['week_no'], 'week_no', 1, placement_weeks($pl));
        if (db_value('SELECT id FROM progress_reports WHERE placement_id = ? AND week_no = ? AND id <> ?', [(int) $pl['id'], $w, (int) $r['id']]) !== null) {
            fail(409, "A report for Week $w has already been submitted");
        }
        $f['week_no'] = $w;
    }
    if (has('report_date')) $f['report_date'] = str('report_date');
    foreach (['tasks', 'skills_learned', 'challenges'] as $k) {
        if (has($k)) $f[$k] = str_or_null($k);
    }
    if (has('hours')) $f['hours'] = int_value(input()['hours'], 'hours', 1, 80);
    $f['status'] = 'submitted';
    db_tx(function () use ($f, $r, $pl, $c) {
        $sets = implode(', ', array_map(fn($k) => "$k = ?", array_keys($f)));
        db_query("UPDATE progress_reports SET $sets, updated_at = NOW() WHERE id = ?", [...array_values($f), (int) $r['id']]);
        if ($r['status'] === 'needs_revision') {
            $week = $f['week_no'] ?? $r['week_no'];
            notify('company', (int) $pl['company_id'], 'Report revised', "{$c['row']['full_name']} resubmitted Week $week", 'progress', (int) $pl['id']);
        }
    });
    json_response(report_json(report_row((int) $r['id'])), 'Report updated');
});

// PUT /progress/{id}/review {status: approved|needs_revision, comment}   (company owner)
$router->put('/progress/{id}/review', function ($p) {
    $c = auth(['company']);
    $r = report_row($p['id']);
    $pl = placement_for($c, (int) $r['placement_id']);
    $st = str('status');
    if (!in_array($st, ['approved', 'needs_revision'], true)) fail(422, 'status must be approved or needs_revision');
    if ($st === 'needs_revision' && str('comment') === '') fail(422, 'Please add a comment: what needs to be revised?');
    $comment = str_or_null('comment') ?? $r['company_comment'];
    db_tx(function () use ($r, $pl, $st, $comment) {
        db_query('UPDATE progress_reports SET status = ?, company_comment = ?, updated_at = NOW() WHERE id = ?', [$st, $comment, (int) $r['id']]);
        notify('student', (int) $pl['student_id'], $st === 'approved' ? 'Report approved' : 'Report needs revision',
            "Week {$r['week_no']}: " . ($st === 'approved' ? 'approved' : $comment), 'progress', (int) $pl['id']);
    });
    json_response(report_json(report_row((int) $r['id'])), $st === 'approved' ? 'Report approved' : 'Report returned for revision');
});

// PUT /progress/{id}/comment {comment}   (coordinator)
$router->put('/progress/{id}/comment', function ($p) {
    auth(['coordinator']);
    $r = report_row($p['id']);
    require_fields(['comment']);
    $pl = placement_row((int) $r['placement_id']);
    db_tx(function () use ($r, $pl) {
        db_query('UPDATE progress_reports SET coordinator_comment = ?, updated_at = NOW() WHERE id = ?', [str('comment'), (int) $r['id']]);
        notify('student', (int) $pl['student_id'], 'Coordinator comment', "Week {$r['week_no']}: " . str('comment'), 'progress', (int) $pl['id']);
        notify('company', (int) $pl['company_id'], 'Coordinator comment', "Week {$r['week_no']}: " . str('comment'), 'progress', (int) $pl['id']);
    });
    json_response(report_json(report_row((int) $r['id'])), 'Comment saved');
});

// POST /placements/{id}/evaluate {punctuality, teamwork, technical_skills, communication, attitude, recommendation, comments?}
$router->post('/placements/{id}/evaluate', function ($p) {
    $c = auth(['company']);
    $pl = placement_for($c, $p['id']);
    if (!in_array($pl['status'], ['ongoing', 'completed'], true)) {
        fail(409, 'Evaluation is only allowed for an ongoing or completed placement');
    }
    $keys = ['punctuality', 'teamwork', 'technical_skills', 'communication', 'attitude'];
    require_fields([...$keys, 'recommendation']);
    $scores = [];
    foreach ($keys as $k) $scores[$k] = int_value(input()[$k], $k, 1, 5);
    $rec = str('recommendation');
    if (!in_array($rec, ['highly_recommended', 'recommended', 'not_recommended'], true)) fail(422, 'Invalid recommendation');
    $overall = round(array_sum($scores) / count($keys) / 5 * 100, 2);
    $existing = db_one('SELECT id FROM evaluations WHERE placement_id = ?', [(int) $pl['id']]);

    db_tx(function () use ($pl, $scores, $rec, $overall, $existing) {
        if ($existing) {
            db_query(
                'UPDATE evaluations SET punctuality = ?, teamwork = ?, technical_skills = ?, communication = ?, attitude = ?,
                        overall_score = ?, recommendation = ?, comments = ?, updated_at = NOW() WHERE id = ?',
                [...array_values($scores), $overall, $rec, str_or_null('comments'), (int) $existing['id']]
            );
        } else {
            db_query(
                'INSERT INTO evaluations (placement_id, punctuality, teamwork, technical_skills, communication, attitude,
                                          overall_score, recommendation, comments, created_at, updated_at)
                 VALUES (?,?,?,?,?,?,?,?,?,NOW(),NOW())',
                [(int) $pl['id'], ...array_values($scores), $overall, $rec, str_or_null('comments')]
            );
        }
        notify('student', (int) $pl['student_id'], 'New evaluation', "The company evaluated you: $overall%", 'evaluation', (int) $pl['id']);
        if ($pl['status'] === 'completed' && $pl['certificate_no'] === null) {
            $sname = (string) db_value('SELECT full_name FROM students WHERE id = ?', [(int) $pl['student_id']]);
            notify_coordinators('Certificate ready to issue', "$sname has been evaluated ($overall%) and the placement is completed.", 'evaluation', (int) $pl['id']);
        }
    });
    json_response(evaluation_json(db_one('SELECT * FROM evaluations WHERE placement_id = ?', [(int) $pl['id']])),
        $existing ? 'Evaluation updated' : 'Evaluation saved');
});
