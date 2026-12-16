<?php
// =============================================================
//  APPROVALS (SPEC section 3 table 13, section 4, section 5 "Approvals")
//  The approvals table is the audit trail behind students.status,
//  companies.status and placements.status. Every decision goes
//  through decide_account() / decide_placement() so that
//  PUT /approvals/{id}, PUT /placements/{id}/approve|reject and the
//  coordinator management endpoints stay in sync.
//  Callers must wrap these functions in db_tx().
// =============================================================

const APPROVAL_DECISIONS = ['approved', 'rejected', 'pending'];

/**
 * New pending approval request. Call it from:
 *  - POST /auth/register/student   → open_approval('student', $studentId)
 *  - POST /auth/register/company   → open_approval('company', $companyId)
 *  - PUT /applications/{id}/status (selected) → open_approval('placement', $placementId)
 */
function open_approval(string $type, int $entityId): array
{
    db_query(
        "INSERT INTO approvals (entity_type, entity_id, status, created_at, updated_at) VALUES (?, ?, 'pending', NOW(), NOW())",
        [$type, $entityId]
    );
    return db_one('SELECT * FROM approvals WHERE id = ?', [db_insert_id()]);
}

/**
 * Writes a decision on $row, or on the latest pending row of the entity
 * (a new row is created when there is none). pending clears reviewed_by/reviewed_at.
 */
function record_decision(string $type, int $entityId, string $status, ?string $note, ?int $coordinatorId, ?array $row = null): array
{
    $a = $row ?? latest_approval($type, $entityId);
    if ($a === null || ($row === null && $a['status'] !== 'pending')) $a = open_approval($type, $entityId);
    $pending = $status === 'pending';
    db_query(
        'UPDATE approvals SET status = ?, note = ?, reviewed_by = ?, reviewed_at = ?, updated_at = NOW() WHERE id = ?',
        [$status, $note, $pending ? null : $coordinatorId, $pending ? null : now_ts(), (int) $a['id']]
    );
    return db_one('SELECT * FROM approvals WHERE id = ?', [(int) $a['id']]);
}

/**
 * Student verification / company approval.
 * approved: student → verified, company → approved; rejected / pending: account stays (or goes back to) pending.
 */
function decide_account(string $type, array $acc, string $status, ?string $note, array $caller, ?array $row = null): void
{
    $student = $type === 'student';
    if ($acc['status'] === 'blocked') {
        fail(409, 'This account is blocked. Unblock it from the ' . ($student ? 'Students' : 'Companies') . ' list first.');
    }
    if ($status === 'rejected' && ($note === null || $note === '')) fail(422, 'A note is required when rejecting');
    $id = (int) $acc['id'];
    $newStatus = $status === 'approved' ? ($student ? 'verified' : 'approved') : 'pending';
    db_query('UPDATE ' . role_table($type) . ' SET status = ? WHERE id = ?', [$newStatus, $id]);
    record_decision($type, $id, $status, $note, $caller['id'], $row);

    if ($status === 'approved') {
        notify($type, $id, $student ? 'Your account has been verified' : 'Your company has been approved',
            $student ? 'You can now apply for internships.' : 'You can now post internships.', 'account', $id);
    } elseif ($status === 'rejected') {
        notify($type, $id, $student ? 'Verification not approved' : 'Company approval not granted',
            "Reason: $note. Please update your profile; the coordinator will review it again.", 'account', $id);
    } else {
        notify($type, $id, $student ? 'Verification reopened' : 'Approval reopened',
            'Your ' . ($student ? 'account verification' : 'company approval') . ' is being reviewed again.', 'account', $id);
    }
}

/**
 * Placement decision (SPEC section 4):
 *  approved → ongoing; the student's other open applications → withdrawn; internship closed when full.
 *  rejected → placement + application rejected with the note.
 *  pending  → a rejected placement is reopened (application back to selected).
 */
function decide_placement(array $p, string $status, ?string $note, array $caller, ?array $row = null): void
{
    $pid = (int) $p['id'];
    $i = db_one('SELECT * FROM internships WHERE id = ? FOR UPDATE', [(int) $p['internship_id']]);
    if (!$i) fail(404, 'Internship not found');
    $title = $i['title'];
    $sname = (string) db_value('SELECT full_name FROM students WHERE id = ?', [(int) $p['student_id']]);
    $sid = (int) $p['student_id'];
    $cid = (int) $p['company_id'];
    $note = ($note === null || $note === '') ? null : $note;

    switch ($status) {
        case 'approved':
            if ($p['status'] !== 'pending_approval') fail(409, 'This placement is not pending approval');
            if (taken_slots((int) $i['id']) >= (int) $i['slots']) fail(409, 'All slots for this internship are filled');
            db_query(
                "UPDATE placements SET status = 'ongoing', coordinator_id = ?, coordinator_note = COALESCE(?, coordinator_note), updated_at = NOW() WHERE id = ?",
                [$caller['id'], $note, $pid]
            );
            db_query(
                "UPDATE applications SET status = 'withdrawn', updated_at = NOW()
                  WHERE student_id = ? AND id <> ? AND status IN ('pending','shortlisted','interview')",
                [$sid, (int) $p['application_id']]
            );
            if (taken_slots((int) $i['id']) >= (int) $i['slots']) {
                db_query("UPDATE internships SET status = 'closed' WHERE id = ?", [(int) $i['id']]);
            }
            notify('student', $sid, 'Placement approved!',
                "Congratulations! Your internship \"$title\" has started. Submit a progress report every week.", 'placement', $pid);
            notify('company', $cid, 'Placement approved', "$sname — \"$title\" has been approved", 'placement', $pid);
            break;

        case 'rejected':
            if ($p['status'] !== 'pending_approval') fail(409, 'This placement is not pending approval');
            if ($note === null) fail(422, 'A note is required when rejecting');
            db_query(
                "UPDATE placements SET status = 'rejected', coordinator_id = ?, coordinator_note = ?, updated_at = NOW() WHERE id = ?",
                [$caller['id'], $note, $pid]
            );
            db_query("UPDATE applications SET status = 'rejected', updated_at = NOW() WHERE id = ?", [(int) $p['application_id']]);
            notify('student', $sid, 'Placement not approved', "The placement for \"$title\" was rejected: $note", 'placement', $pid);
            notify('company', $cid, 'Placement not approved',
                "The coordinator rejected the placement of $sname for \"$title\": $note", 'placement', $pid);
            break;

        default: // pending = reopen
            if ($p['status'] !== 'rejected') fail(409, 'Only a rejected placement can be reopened');
            $busy = (int) db_value(
                "SELECT COUNT(*) FROM placements WHERE id <> ? AND student_id = ? AND status IN ('pending_approval','ongoing')",
                [$pid, $sid]
            );
            if ($busy > 0) fail(409, 'This student already has an ongoing or pending placement');
            if (taken_slots((int) $i['id'], true) >= (int) $i['slots']) fail(409, 'All slots for this internship are filled');
            db_query(
                "UPDATE placements SET status = 'pending_approval', coordinator_id = NULL, coordinator_note = NULL, updated_at = NOW() WHERE id = ?",
                [$pid]
            );
            db_query("UPDATE applications SET status = 'selected', updated_at = NOW() WHERE id = ?", [(int) $p['application_id']]);
            notify('student', $sid, 'Placement under review again', "The coordinator reopened your placement for \"$title\".", 'placement', $pid);
            notify('company', $cid, 'Placement under review again', "The placement of $sname for \"$title\" was reopened.", 'placement', $pid);
    }
    record_decision('placement', $pid, $status, $note, $caller['id'], $row);
}
