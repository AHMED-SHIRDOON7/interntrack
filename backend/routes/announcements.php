<?php
// =============================================================
//  Announcements module (SPEC section 5)
//  Coordinator: create / read / update (incl. pin) / delete, audience all|students|companies.
//  Student: reads all + students. Company: reads all + companies. Pinned first, then newest.
// =============================================================

/** @var Router $router */

const ANNOUNCEMENT_AUDIENCES = ['all', 'students', 'companies'];

function announcement_row(int $id): array
{
    $a = db_one('SELECT * FROM announcements WHERE id = ?', [$id]);
    if (!$a) fail(404, 'Announcement not found');
    return $a;
}

/** Validates the announcement keys present in the body; returns column => value. */
function announcement_fields(): array
{
    $f = [];
    foreach (['title', 'body'] as $k) {
        if (!has($k)) continue;
        if (str($k) === '') fail(422, "$k is required");
        if ($k === 'title' && mb_strlen(str($k)) > 150) fail(422, 'title must be at most 150 characters');
        $f[$k] = str($k);
    }
    if (has('audience')) {
        if (!in_array(str('audience'), ANNOUNCEMENT_AUDIENCES, true)) fail(422, 'Invalid audience');
        $f['audience'] = str('audience');
    }
    if (has('is_pinned')) {
        $v = input()['is_pinned'];
        $f['is_pinned'] = ($v === true || (string) $v === '1') ? 1 : 0;
    }
    return $f;
}

/** Notification to every non-blocked student and/or company of the audience. */
function notify_audience(array $a, string $title): void
{
    if ($a['audience'] !== 'companies') {
        foreach (db_all("SELECT id FROM students WHERE status <> 'blocked'") as $s) {
            notify('student', (int) $s['id'], $title, $a['body'], 'announcement');
        }
    }
    if ($a['audience'] !== 'students') {
        foreach (db_all("SELECT id FROM companies WHERE status <> 'blocked'") as $co) {
            notify('company', (int) $co['id'], $title, $a['body'], 'announcement');
        }
    }
}

// GET /announcements   (filtered by the caller's audience; pinned first, then newest)
$router->get('/announcements', function () {
    $c = auth();
    $aud = audience_of($c);
    $marks = implode(',', array_fill(0, count($aud), '?'));
    $rows = db_all("SELECT * FROM announcements WHERE audience IN ($marks) ORDER BY is_pinned DESC, created_at DESC, id DESC", $aud);
    json_response(array_map('announcement_json', $rows));
});

// GET /announcements/{id}   (403 when it is not for the caller's audience)
$router->get('/announcements/{id}', function ($p) {
    $c = auth();
    $a = announcement_row($p['id']);
    if (!in_array($a['audience'], audience_of($c), true)) fail(403, 'This announcement is not for you');
    json_response(announcement_json($a));
});

// POST /announcements {title, body, audience?, is_pinned?}   (coordinator)
$router->post('/announcements', function () {
    $c = auth(['coordinator']);
    require_fields(['title', 'body']);
    $f = announcement_fields() + ['audience' => 'all', 'is_pinned' => 0];
    $id = db_tx(function () use ($c, $f) {
        db_query(
            'INSERT INTO announcements (coordinator_id, title, body, audience, is_pinned, created_at, updated_at) VALUES (?,?,?,?,?,NOW(),NOW())',
            [$c['id'], $f['title'], $f['body'], $f['audience'], $f['is_pinned']]
        );
        $id = db_insert_id();
        notify_audience(announcement_row($id), 'New announcement: ' . $f['title']);
        return $id;
    });
    json_created(announcement_json(announcement_row($id)), 'Announcement published');
});

// PUT /announcements/{id} {title?, body?, audience?, is_pinned?}   (coordinator; pin-only changes do not notify)
$router->put('/announcements/{id}', function ($p) {
    auth(['coordinator']);
    $a = announcement_row($p['id']);
    $f = announcement_fields();
    if (!$f) fail(422, 'Nothing to update: send title, body, audience or is_pinned');
    $onlyPin = array_keys($f) === ['is_pinned'];

    db_tx(function () use ($a, $f, $onlyPin) {
        $sets = implode(', ', array_map(fn($k) => "$k = ?", array_keys($f)));   // keys come from the whitelist above
        db_query("UPDATE announcements SET $sets, updated_at = NOW() WHERE id = ?", [...array_values($f), (int) $a['id']]);
        if (!$onlyPin) {
            $fresh = announcement_row((int) $a['id']);
            notify_audience($fresh, 'Announcement updated: ' . $fresh['title']);
        }
    });

    $fresh = announcement_row((int) $a['id']);
    $msg = $onlyPin ? ((int) $fresh['is_pinned'] === 1 ? 'Announcement pinned' : 'Announcement unpinned') : 'Announcement updated';
    json_response(announcement_json($fresh), $msg);
});

// DELETE /announcements/{id}   (coordinator)
$router->delete('/announcements/{id}', function ($p) {
    auth(['coordinator']);
    $a = announcement_row($p['id']);
    db_query('DELETE FROM announcements WHERE id = ?', [(int) $a['id']]);
    json_response(null, 'Announcement deleted');
});
