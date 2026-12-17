<?php
// =============================================================
//  Forgot password with a 6-digit e-mail code (SPEC section 4 "Password reset", section 5 "Auth")
//  POST /auth/forgot       {email, role}               -> always the same answer
//  POST /auth/verify-code  {email, role, code}         -> {reset_token, expires_in}
//  POST /auth/reset        {reset_token, new_password} -> password changed
//  Columns (every account table): reset_code_hash, reset_expires (DATETIME, Mogadishu), reset_attempts.
//  No login token is needed (or used) by these three routes.
// =============================================================

/** @var Router $router */

const RESET_CODE_MINUTES = 10;   // code lifetime, and reset-token lifetime
const RESET_RESEND_SECONDS = 60; // max 1 code per minute per account
const RESET_MAX_ATTEMPTS = 5;    // wrong codes before the code is cancelled
const FORGOT_ANSWER = 'If this email is registered, a code has been sent';
const RESET_SESSION_EXPIRED = 'This reset session has expired. Please ask for a new code.';

function reset_role(): string
{
    $role = str('role');
    if (!in_array($role, ROLES, true)) fail(422, 'Invalid role');
    return $role;
}

function reset_email(): string
{
    $email = mb_strtolower(str('email'));
    if (!valid_email($email)) fail(422, 'Please enter a valid email');
    return $email;
}

function account_name(string $role, array $row): string
{
    return (string) ($role === 'company' ? ($row['contact_person'] ?: $row['company_name']) : $row['full_name']);
}

/** Clear the reset columns (updated_at is kept: a reset request is not a profile change). */
function clear_reset(string $role, int $id): void
{
    db_query('UPDATE ' . role_table($role)
        . ' SET reset_code_hash = NULL, reset_expires = NULL, reset_attempts = 0, updated_at = updated_at WHERE id = ?', [$id]);
}

// POST /auth/forgot {email, role}
$router->post('/auth/forgot', function () {
    require_fields(['email', 'role']);
    $role = reset_role();
    $email = reset_email();
    $table = role_table($role);
    $row = db_one("SELECT * FROM $table WHERE LOWER(email) = ?", [$email]);

    // Unknown or blocked account: same answer, nothing sent (nobody can test which emails exist).
    if (!$row || $row['status'] === 'blocked') json_response(null, FORGOT_ANSWER);

    // Max 1 code per 60 s: a code made less than a minute ago still has more than 9 minutes left.
    $recent = db_value("SELECT id FROM $table WHERE id = ? AND reset_expires IS NOT NULL
                          AND reset_expires > NOW() + INTERVAL ? SECOND",
        [(int) $row['id'], RESET_CODE_MINUTES * 60 - RESET_RESEND_SECONDS]);
    if ($recent !== null) json_response(null, FORGOT_ANSWER);

    $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
    db_query("UPDATE $table SET reset_code_hash = ?, reset_expires = NOW() + INTERVAL ? MINUTE, reset_attempts = 0,
                     updated_at = updated_at WHERE id = ?",
        [password_hash($code, PASSWORD_DEFAULT), RESET_CODE_MINUTES, (int) $row['id']]);

    [$subject, $html, $text] = reset_code_mail(account_name($role, $row), $code, RESET_CODE_MINUTES);
    if (!send_mail($row['email'], account_name($role, $row), $subject, $html, $text, ['code' => $code, 'role' => $role])) {
        clear_reset($role, (int) $row['id']);   // the code never arrived: allow a new try at once
        fail(503, "Couldn't send the email, try again later");
    }
    json_response(null, FORGOT_ANSWER);
});

// POST /auth/verify-code {email, role, code}
$router->post('/auth/verify-code', function () {
    require_fields(['email', 'role', 'code']);
    $role = reset_role();
    $email = reset_email();
    $code = preg_replace('/\s+/', '', str('code'));
    if (!preg_match('/^\d{6}$/', $code)) fail(422, 'Enter the 6-digit code');

    $table = role_table($role);
    $row = db_one("SELECT *, (reset_expires IS NOT NULL AND reset_expires > NOW()) AS still_valid FROM $table WHERE LOWER(email) = ?",
        [$email]);
    if (!$row || $row['status'] === 'blocked' || $row['reset_code_hash'] === null) {
        fail(422, 'This code is not valid. Please ask for a new code.');
    }
    $id = (int) $row['id'];
    if (!(int) $row['still_valid']) {
        clear_reset($role, $id);
        fail(422, 'This code has expired. Please ask for a new code.');
    }
    if (!password_verify($code, $row['reset_code_hash'])) {
        $attempts = (int) $row['reset_attempts'] + 1;
        if ($attempts >= RESET_MAX_ATTEMPTS) {
            clear_reset($role, $id);
            fail(422, 'Too many wrong tries. This code was cancelled, please ask for a new code.');
        }
        db_query("UPDATE $table SET reset_attempts = ?, updated_at = updated_at WHERE id = ?", [$attempts, $id]);
        $left = RESET_MAX_ATTEMPTS - $attempts;
        fail(422, "Wrong code. $left " . ($left === 1 ? 'try' : 'tries') . ' left.');
    }

    // Right code: it is used up. A random nonce replaces it; only the reset token carries the nonce,
    // so the token works once (POST /auth/reset clears the columns) and only within 10 minutes.
    $nonce = bin2hex(random_bytes(16));
    db_query("UPDATE $table SET reset_code_hash = ?, reset_expires = NOW() + INTERVAL ? MINUTE, reset_attempts = 0,
                     updated_at = updated_at WHERE id = ?",
        [password_hash($nonce, PASSWORD_DEFAULT), RESET_CODE_MINUTES, $id]);
    $now = time();
    $token = jwt_encode(['sub' => $id, 'role' => $role, 'purpose' => 'reset', 'nonce' => $nonce,
                         'iat' => $now, 'exp' => $now + RESET_CODE_MINUTES * 60]);
    json_response(['reset_token' => $token, 'expires_in' => RESET_CODE_MINUTES * 60], 'Code confirmed. Choose a new password.');
});

// POST /auth/reset {reset_token, new_password}
$router->post('/auth/reset', function () {
    require_fields(['reset_token', 'new_password']);
    // Only a reset token is accepted here - a login token has no purpose "reset".
    $p = jwt_decode(str('reset_token'));
    if (!$p || ($p['purpose'] ?? null) !== 'reset' || !in_array($p['role'] ?? null, ROLES, true)
        || !is_int($p['sub'] ?? null) || !is_string($p['nonce'] ?? null)) {
        fail(422, RESET_SESSION_EXPIRED);
    }
    $role = $p['role'];
    $table = role_table($role);
    $row = db_one("SELECT *, (reset_expires IS NOT NULL AND reset_expires > NOW()) AS still_valid FROM $table WHERE id = ?",
        [$p['sub']]);
    if (!$row || $row['status'] === 'blocked' || $row['reset_code_hash'] === null || !(int) $row['still_valid']
        || !password_verify($p['nonce'], $row['reset_code_hash'])) {
        fail(422, RESET_SESSION_EXPIRED);
    }
    if (mb_strlen(str('new_password')) < 6) fail(422, 'Password must be at least 6 characters');

    db_query("UPDATE $table SET password_hash = ?, reset_code_hash = NULL, reset_expires = NULL, reset_attempts = 0,
                     updated_at = NOW() WHERE id = ?",
        [password_hash(str('new_password'), PASSWORD_DEFAULT), (int) $row['id']]);
    json_response(['email' => $row['email'], 'role' => $role], 'Password changed. You can now sign in.');
});
