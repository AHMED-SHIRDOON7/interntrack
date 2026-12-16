<?php
// =============================================================
//  Authentication & profile (SPEC section 5 "Auth & profile")
//  POST /auth/login {email, password, role}  ·  POST /auth/register/student|company
//  POST /auth/logout  ·  GET /auth/me  ·  PUT /profile  ·  PUT /profile/password
// =============================================================

/** @var Router $router */

const ROLES = ['student', 'company', 'coordinator'];

/** Account row of a role by id (password hash removed by user_json later). */
function account_row(string $type, int $id): array
{
    $row = db_one('SELECT * FROM ' . role_table($type) . ' WHERE id = ?', [$id]);
    if (!$row) fail(404, 'Account not found');
    return $row;
}

/** Common checks for a new account: email format, password length, unique email inside the role's table. */
function check_new_account(string $type): void
{
    $email = mb_strtolower(str('email'));
    if (!valid_email($email)) fail(422, 'Please enter a valid email');
    if (mb_strlen(str('password')) < 6) fail(422, 'Password must be at least 6 characters');
    if (db_value('SELECT id FROM ' . role_table($type) . ' WHERE LOWER(email) = ?', [$email]) !== null) {
        fail(409, 'This email is already registered');
    }
}

function gpa_or_null(string $key = 'gpa'): ?float
{
    $v = str($key);
    if ($v === '') return null;
    if (!is_numeric($v) || (float) $v < 0 || (float) $v > 4) fail(422, 'GPA must be between 0 and 4');
    return round((float) $v, 2);
}

function gender_or_null(): ?string
{
    $g = str_or_null('gender');
    if ($g !== null) {
        $g = mb_strtolower($g);
        if (!in_array($g, ['male', 'female'], true)) fail(422, 'gender must be male or female');
    }
    return $g;
}

function max_len(string $key, int $max, string $label): void
{
    if (mb_strlen(str($key)) > $max) fail(422, "$label must be at most $max characters");
}

// POST /auth/login {email, password, role}
$router->post('/auth/login', function () {
    require_fields(['email', 'password', 'role']);
    $role = str('role');
    if (!in_array($role, ROLES, true)) fail(422, 'Invalid role');
    $row = db_one('SELECT * FROM ' . role_table($role) . ' WHERE LOWER(email) = ?', [mb_strtolower(str('email'))]);
    if (!$row || !password_verify(str('password'), $row['password_hash'])) {
        fail(401, 'Incorrect email or password (check the selected role)');
    }
    if ($row['status'] === 'blocked') {
        fail(403, 'This account has been blocked. Please contact ' . config()['agency_name'] . '.');
    }
    $token = issue_token($role, (int) $row['id']);
    json_response(['token' => $token, 'user' => user_json($role, $row)], 'Logged in successfully');
});

// POST /auth/register/student   (starts pending; approval row + coordinators notified)
$router->post('/auth/register/student', function () {
    require_fields(['full_name', 'email', 'password', 'phone', 'institution', 'department', 'level']);
    check_new_account('student');
    max_len('full_name', 120, 'Name');
    $level = int_value(input()['level'] ?? null, 'level', 1, 6);
    $gpa = gpa_or_null();
    $gender = gender_or_null();
    $dob = str('date_of_birth') === '' ? null : valid_date(str('date_of_birth'), 'date_of_birth');

    $id = db_tx(function () use ($level, $gpa, $gender, $dob) {
        db_query(
            "INSERT INTO students (full_name, email, phone, password_hash, gender, date_of_birth, institution, faculty, department,
                                   level, gpa, skills, bio, address, status, created_at, updated_at)
             VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,'pending',NOW(),NOW())",
            [str('full_name'), mb_strtolower(str('email')), str('phone'), password_hash(str('password'), PASSWORD_DEFAULT),
             $gender, $dob, str('institution'), str_or_null('faculty'), str('department'), $level, $gpa,
             str_or_null('skills'), str_or_null('bio'), str_or_null('address')]
        );
        $id = db_insert_id();
        open_approval('student', $id);
        $agency = config()['agency_name'];
        notify('student', $id, 'Welcome, ' . str('full_name') . '!',
            "Your account will be verified by $agency. In the meantime, complete your profile.", 'account', $id);
        notify_coordinators('New student',
            str('full_name') . ' (' . str('institution') . ') registered and is awaiting verification', 'account', $id);
        return $id;
    });
    $token = issue_token('student', $id);
    json_created(['token' => $token, 'user' => user_json('student', account_row('student', $id))],
        'Registration successful. Your account is awaiting verification.');
});

// POST /auth/register/company   (starts pending)
$router->post('/auth/register/company', function () {
    require_fields(['company_name', 'contact_person', 'email', 'password', 'phone', 'industry', 'address']);
    check_new_account('company');
    max_len('company_name', 150, 'Company name');
    max_len('website', 150, 'Website');

    $id = db_tx(function () {
        db_query(
            "INSERT INTO companies (company_name, contact_person, email, phone, password_hash, industry, address, website, description,
                                    status, created_at, updated_at)
             VALUES (?,?,?,?,?,?,?,?,?,'pending',NOW(),NOW())",
            [str('company_name'), str('contact_person'), mb_strtolower(str('email')), str('phone'),
             password_hash(str('password'), PASSWORD_DEFAULT), str('industry'), str('address'),
             str_or_null('website'), str_or_null('description')]
        );
        $id = db_insert_id();
        open_approval('company', $id);
        $agency = config()['agency_name'];
        notify('company', $id, 'Welcome, ' . str('company_name') . '!',
            "Your company will be approved by $agency. After that you can post internships.", 'account', $id);
        notify_coordinators('New company', str('company_name') . ' registered and is awaiting approval', 'account', $id);
        return $id;
    });
    $token = issue_token('company', $id);
    json_created(['token' => $token, 'user' => user_json('company', account_row('company', $id))],
        'Registration successful. Your company is awaiting approval.');
});

// POST /auth/logout
$router->post('/auth/logout', function () {
    $token = bearer_token();
    if ($token) db_query('DELETE FROM api_tokens WHERE token = ?', [$token]);
    json_response(null, 'Logged out successfully');
});

// GET /auth/me
$router->get('/auth/me', function () {
    $c = auth();
    json_response(user_json($c['type'], account_row($c['type'], $c['id'])));
});

// PUT /profile   (role-specific fields; only the keys sent are changed)
$router->put('/profile', function () {
    $c = auth();
    $f = [];
    $text = function (array $keys) use (&$f) {
        foreach ($keys as $k) {
            if (has($k)) $f[$k] = str_or_null($k);
        }
    };
    switch ($c['type']) {
        case 'student':
            if (has('full_name') && str('full_name') === '') fail(422, 'Name is required');
            max_len('full_name', 120, 'Name');
            $text(['full_name', 'phone', 'institution', 'faculty', 'department', 'skills', 'bio', 'address']);
            if (has('gender')) $f['gender'] = gender_or_null();
            if (has('level') && str('level') !== '') $f['level'] = int_value(input()['level'], 'level', 1, 6);
            if (has('gpa')) $f['gpa'] = gpa_or_null();
            if (has('date_of_birth')) {
                $f['date_of_birth'] = str('date_of_birth') === '' ? null : valid_date(str('date_of_birth'), 'date_of_birth');
            }
            break;
        case 'company':
            if (has('company_name') && str('company_name') === '') fail(422, 'Company name is required');
            max_len('company_name', 150, 'Company name');
            max_len('website', 150, 'Website');
            $text(['company_name', 'contact_person', 'phone', 'industry', 'address', 'website', 'description']);
            break;
        default:
            if (has('full_name') && str('full_name') === '') fail(422, 'Name is required');
            max_len('full_name', 120, 'Name');
            $text(['full_name', 'phone', 'position']);
    }
    if ($f) {
        $sets = implode(', ', array_map(fn($k) => "$k = ?", array_keys($f)));   // keys come from the whitelists above
        db_query('UPDATE ' . role_table($c['type']) . " SET $sets, updated_at = NOW() WHERE id = ?", [...array_values($f), $c['id']]);
    }
    json_response(user_json($c['type'], account_row($c['type'], $c['id'])), 'Profile updated');
});

// PUT /profile/password {current_password, new_password}
$router->put('/profile/password', function () {
    $c = auth();
    require_fields(['current_password', 'new_password']);
    $hash = (string) db_value('SELECT password_hash FROM ' . role_table($c['type']) . ' WHERE id = ?', [$c['id']]);
    if (!password_verify(str('current_password'), $hash)) fail(422, 'Current password is incorrect');
    if (mb_strlen(str('new_password')) < 6) fail(422, 'New password must be at least 6 characters');
    if (str('new_password') === str('current_password')) fail(422, 'New password must be different from the current one');
    db_query('UPDATE ' . role_table($c['type']) . ' SET password_hash = ?, updated_at = NOW() WHERE id = ?',
        [password_hash(str('new_password'), PASSWORD_DEFAULT), $c['id']]);
    revoke_tokens($c['type'], $c['id'], bearer_token());   // other devices are logged out
    json_response(null, 'Password changed');
});
