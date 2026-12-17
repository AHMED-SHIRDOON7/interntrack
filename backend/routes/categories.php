<?php
// =============================================================
//  Categories (SPEC section 5) – everybody reads (coordinator also sees inactive),
//  coordinator creates / updates / deletes. Each has a Material icon key + hex colour.
// =============================================================

/** @var Router $router */

function category_row(int $id): array
{
    $c = db_one('SELECT * FROM categories WHERE id = ?', [$id]);
    if (!$c) fail(404, 'Category not found');
    return $c;
}

function check_category_values(): void
{
    if (has('name')) max_len('name', 80, 'Name');
    if (has('icon') && !preg_match('/^[a-z0-9_]{2,50}$/', str('icon'))) fail(422, 'Invalid icon key');
    if (has('color') && !preg_match('/^#[0-9A-Fa-f]{6}$/', str('color'))) fail(422, 'color must be a hex value like #2563EB');
}

// GET /categories   (with open_internships count)
$router->get('/categories', function () {
    $c = auth();
    $sql = 'SELECT * FROM categories' . ($c['type'] === 'coordinator' ? '' : ' WHERE is_active = 1') . ' ORDER BY id';
    json_response(array_map('category_json', db_all($sql)));
});

// POST /categories {name, icon, color, is_active?}   (coordinator)
$router->post('/categories', function () {
    auth(['coordinator']);
    require_fields(['name', 'icon', 'color']);
    check_category_values();
    if (db_value('SELECT id FROM categories WHERE LOWER(name) = ?', [mb_strtolower(str('name'))]) !== null) {
        fail(409, 'This category already exists');
    }
    $active = has('is_active') ? flag_value(input()['is_active']) : 1;
    db_query('INSERT INTO categories (name, icon, color, is_active, created_at, updated_at) VALUES (?,?,?,?,NOW(),NOW())',
        [str('name'), str('icon'), strtoupper(str('color')), $active]);
    json_created(category_json(category_row(db_insert_id())), 'Category created');
});

// PUT /categories/{id} {name?, icon?, color?, is_active?}   (coordinator)
$router->put('/categories/{id}', function ($p) {
    auth(['coordinator']);
    $row = category_row($p['id']);
    check_category_values();
    $f = [];
    if (str('name') !== '') {
        if (db_value('SELECT id FROM categories WHERE LOWER(name) = ? AND id <> ?', [mb_strtolower(str('name')), (int) $row['id']]) !== null) {
            fail(409, 'Another category already uses this name');
        }
        $f['name'] = str('name');
    }
    if (str('icon') !== '') $f['icon'] = str('icon');
    if (str('color') !== '') $f['color'] = strtoupper(str('color'));
    if (has('is_active')) $f['is_active'] = flag_value(input()['is_active']);
    if ($f) {
        $sets = implode(', ', array_map(fn($k) => "$k = ?", array_keys($f)));
        db_query("UPDATE categories SET $sets, updated_at = NOW() WHERE id = ?", [...array_values($f), (int) $row['id']]);
    }
    json_response(category_json(category_row((int) $row['id'])), 'Category updated');
});

// DELETE /categories/{id}   (coordinator; 409 when internships use it)
$router->delete('/categories/{id}', function ($p) {
    auth(['coordinator']);
    $row = category_row($p['id']);
    $used = (int) db_value('SELECT COUNT(*) FROM internships WHERE category_id = ?', [(int) $row['id']]);
    if ($used > 0) {
        fail(409, "This category is used by $used internship(s). Deactivate it instead, or move those internships to another category.");
    }
    db_query('DELETE FROM categories WHERE id = ?', [(int) $row['id']]);
    json_response(null, 'Category deleted');
});
