<?php
// =============================================================
//  Uploads (SPEC section 5 "Uploads") – multipart/form-data, field `file`.
//  Images: jpg/png/webp up to 5 MB · PDF up to 10 MB.
//  Files go to uploads/<folder>/<random>.<ext>; the DB keeps the relative path;
//  the old file is deleted when it is replaced or removed.
//  Responses return the updated object with "<key>_url" full URLs.
// =============================================================

/** @var Router $router */

/** Column + folder of the caller's profile picture (company photo = logo). */
function photo_target(string $type): array
{
    return $type === 'company' ? ['logo', 'logos'] : ['photo', 'avatars'];
}

/** Replaces a file column of the caller's account row and returns the fresh user JSON. */
function replace_account_file(array $c, string $column, ?string $newPath): array
{
    $table = role_table($c['type']);
    $old = db_value("SELECT $column FROM $table WHERE id = ?", [$c['id']]);   // $column comes from a whitelist
    db_query("UPDATE $table SET $column = ?, updated_at = NOW() WHERE id = ?", [$newPath, $c['id']]);
    if ($old && $old !== $newPath) delete_upload($old);
    return user_json($c['type'], account_row($c['type'], $c['id']));
}

// POST /profile/photo   (any role; company → logo)
$router->post('/profile/photo', function () {
    $c = auth();
    [$col, $folder] = photo_target($c['type']);
    $path = store_upload($folder, 'image');
    json_response(replace_account_file($c, $col, $path), $c['type'] === 'company' ? 'Logo updated' : 'Photo updated');
});

// DELETE /profile/photo
$router->delete('/profile/photo', function () {
    $c = auth();
    [$col] = photo_target($c['type']);
    json_response(replace_account_file($c, $col, null), $c['type'] === 'company' ? 'Logo removed' : 'Photo removed');
});

// POST /profile/cover   (any role; Facebook-style cover photo)
$router->post('/profile/cover', function () {
    $c = auth();
    $path = store_upload('covers', 'image');
    json_response(replace_account_file($c, 'cover_photo', $path), 'Cover photo updated');
});

// DELETE /profile/cover
$router->delete('/profile/cover', function () {
    $c = auth();
    json_response(replace_account_file($c, 'cover_photo', null), 'Cover photo removed');
});

// POST /student/cv   (student; PDF)
$router->post('/student/cv', function () {
    $c = auth(['student']);
    $path = store_upload('cv', 'pdf');
    json_response(replace_account_file($c, 'cv_file', $path), 'CV uploaded');
});

// POST /internships/{id}/cover   (company owner; image)
$router->post('/internships/{id}/cover', function ($p) {
    $c = auth(['company']);
    $i = internship_row($p['id']);
    if ((int) $i['company_id'] !== $c['id']) fail(403, 'This internship does not belong to you');
    $path = store_upload('internships', 'image');
    db_query('UPDATE internships SET cover_image = ?, updated_at = NOW() WHERE id = ?', [$path, (int) $i['id']]);
    delete_upload($i['cover_image']);
    json_response(internship_json(internship_row((int) $i['id'])), 'Cover image updated');
});

// DELETE /internships/{id}/cover   (company owner)
$router->delete('/internships/{id}/cover', function ($p) {
    $c = auth(['company']);
    $i = internship_row($p['id']);
    if ((int) $i['company_id'] !== $c['id']) fail(403, 'This internship does not belong to you');
    db_query('UPDATE internships SET cover_image = NULL, updated_at = NOW() WHERE id = ?', [(int) $i['id']]);
    delete_upload($i['cover_image']);
    json_response(internship_json(internship_row((int) $i['id'])), 'Cover image removed');
});

// POST /announcements/{id}/image   (coordinator; image)
$router->post('/announcements/{id}/image', function ($p) {
    auth(['coordinator']);
    $a = db_one('SELECT * FROM announcements WHERE id = ?', [$p['id']]);
    if (!$a) fail(404, 'Announcement not found');
    $path = store_upload('announcements', 'image');
    db_query('UPDATE announcements SET image = ?, updated_at = NOW() WHERE id = ?', [$path, (int) $a['id']]);
    delete_upload($a['image']);
    json_response(announcement_json(db_one('SELECT * FROM announcements WHERE id = ?', [(int) $a['id']])), 'Image updated');
});

// DELETE /announcements/{id}/image   (coordinator)
$router->delete('/announcements/{id}/image', function ($p) {
    auth(['coordinator']);
    $a = db_one('SELECT * FROM announcements WHERE id = ?', [$p['id']]);
    if (!$a) fail(404, 'Announcement not found');
    db_query('UPDATE announcements SET image = NULL, updated_at = NOW() WHERE id = ?', [(int) $a['id']]);
    delete_upload($a['image']);
    json_response(announcement_json(db_one('SELECT * FROM announcements WHERE id = ?', [(int) $a['id']])), 'Image removed');
});

// POST /progress/{id}/attachment   (student owner; image or PDF; approved reports are locked)
$router->post('/progress/{id}/attachment', function ($p) {
    $c = auth(['student']);
    $r = db_one('SELECT * FROM progress_reports WHERE id = ?', [$p['id']]);
    if (!$r) fail(404, 'Report not found');
    placement_for($c, (int) $r['placement_id']);
    if ($r['status'] === 'approved') fail(409, 'An approved report cannot be edited');
    $path = store_upload('reports', 'image_or_pdf');
    db_query('UPDATE progress_reports SET attachment = ?, updated_at = NOW() WHERE id = ?', [$path, (int) $r['id']]);
    delete_upload($r['attachment']);
    json_response(report_json(db_one('SELECT * FROM progress_reports WHERE id = ?', [(int) $r['id']])), 'Attachment uploaded');
});
