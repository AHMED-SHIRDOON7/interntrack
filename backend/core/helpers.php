<?php
// =============================================================
//  Helpers (SPEC v2): JSON shape {success, message, data},
//  errors as exceptions, input, Bearer-token auth for the
//  3 roles (student | company | coordinator), notifications.
// =============================================================

/** HTTP error thrown anywhere; index.php turns it into {success:false, message, data:null}. */
class ApiError extends RuntimeException
{
}

function config(): array
{
    static $c = null;
    if ($c === null) $c = require __DIR__ . '/../config/config.php';
    return $c;
}

// ---------------------------------------------------------------
//  JSON responses
// ---------------------------------------------------------------
function json_response($data = null, string $message = 'OK', int $code = 200): void
{
    http_response_code($code);
    echo json_encode(['success' => true, 'message' => $message, 'data' => $data], JSON_UNESCAPED_UNICODE);
    exit;
}

function json_created($data, string $message): void
{
    json_response($data, $message, 201);
}

function json_error(string $message, int $code = 400, $data = null): void
{
    http_response_code($code);
    echo json_encode(['success' => false, 'message' => $message, 'data' => $data], JSON_UNESCAPED_UNICODE);
    exit;
}

/** Stop the request with an HTTP error (401, 403, 404, 409, 422 ...). Rolls back an open transaction. */
function fail(int $code, string $message): void   // always throws (PHP 8.0 has no `never`)
{
    throw new ApiError($message, $code);
}

// ---------------------------------------------------------------
//  Request input (JSON body or form data) and query string
// ---------------------------------------------------------------
function input(): array
{
    static $data = null;
    if ($data === null) {
        $raw = file_get_contents('php://input');
        $json = json_decode($raw ?: '', true);
        $isJson = stripos($_SERVER['CONTENT_TYPE'] ?? '', 'application/json') !== false;
        if ($isJson && trim((string) $raw) !== '' && !is_array($json)) {
            $data = [];
            fail(422, 'Invalid JSON body: ' . json_last_error_msg() . '. Send UTF-8 encoded JSON.');
        }
        $data = is_array($json) ? $json : $_POST;
    }
    return $data;
}

function has(string $key): bool
{
    return array_key_exists($key, input());
}

/** Body value as trimmed string ('' when missing or null). */
function str(string $key): string
{
    $v = input()[$key] ?? null;
    if ($v === null) return '';
    if (is_bool($v)) return $v ? '1' : '0';
    return trim(is_scalar($v) ? (string) $v : '');
}

/** Body value as trimmed string, or null when missing/empty. */
function str_or_null(string $key): ?string
{
    $v = str($key);
    return $v === '' ? null : $v;
}

function query(string $key): string
{
    $v = $_GET[$key] ?? '';
    return is_string($v) ? trim($v) : '';
}

/** 422 when any of the keys is missing or empty. */
function require_fields(array $keys): void
{
    $missing = array_values(array_filter($keys, fn($k) => str($k) === ''));
    if ($missing) fail(422, 'Please fill in the required fields: ' . implode(', ', $missing));
}

/** Integer from the body (int or numeric string) within [min, max], else 422 (same messages as the mock). */
function int_value($v, string $field, ?int $min = null, ?int $max = null): int
{
    if (is_int($v)) $n = $v;
    elseif (is_float($v) && floor($v) == $v) $n = (int) $v;
    elseif (is_string($v) && preg_match('/^-?\d+$/', trim($v))) $n = (int) trim($v);
    else fail(422, "$field must be a number");
    if (($min !== null && $n < $min) || ($max !== null && $n > $max)) {
        fail(422, "$field must be between " . ($min ?? '') . '–' . ($max ?? ''));
    }
    return $n;
}

/** Body flag: true / 1 / "1" / "true" → 1, anything else 0. */
function flag_value($v): int
{
    return ($v === true || $v === 1 || $v === '1' || $v === 'true') ? 1 : 0;
}

function valid_email(string $email): bool
{
    return (bool) preg_match('/^[^@\s]+@[^@\s]+\.[^@\s]+$/', $email);
}

function valid_date(string $value, string $field): string
{
    $d = DateTime::createFromFormat('!Y-m-d', $value);
    if (!$d || $d->format('Y-m-d') !== $value) fail(422, "$field is not a valid date (YYYY-MM-DD)");
    return $value;
}

function now_ts(): string
{
    return date('Y-m-d H:i:s');
}

function today(): string
{
    return date('Y-m-d');
}

// ---------------------------------------------------------------
//  Authentication: api_tokens(user_type, user_id, token, expires_at)
// ---------------------------------------------------------------
function bearer_token(): ?string
{
    $h = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if (!$h && function_exists('apache_request_headers')) {
        $headers = array_change_key_case(apache_request_headers(), CASE_LOWER);
        $h = $headers['authorization'] ?? '';
    }
    if (preg_match('/Bearer\s+(\S+)/i', $h, $m)) return $m[1];
    return null;
}

/** Table that stores each role (whitelist: never build SQL from user input). */
function role_table(string $type): string
{
    return match ($type) {
        'student' => 'students',
        'company' => 'companies',
        'coordinator' => 'coordinators',
        default => fail(500, 'Unknown role'),
    };
}

/**
 * The logged-in caller: ['type' => student|company|coordinator, 'id' => int, 'row' => array].
 * 401 when the token is missing/expired or the account is blocked; 403 when the role is not allowed.
 */
function auth(array $roles = []): array
{
    static $caller = null;
    if ($caller === null) {
        $token = bearer_token();
        $t = $token ? db_one('SELECT user_type, user_id FROM api_tokens WHERE token = ? AND expires_at > NOW()', [$token]) : null;
        $row = $t ? db_one('SELECT * FROM ' . role_table($t['user_type']) . ' WHERE id = ?', [(int) $t['user_id']]) : null;
        if (!$row || $row['status'] === 'blocked') fail(401, 'Please log in (token missing or expired)');
        unset($row['password_hash']);
        $caller = ['type' => $t['user_type'], 'id' => (int) $t['user_id'], 'row' => $row];
    }
    if ($roles && !in_array($caller['type'], $roles, true)) {
        fail(403, 'You are not allowed to perform this action');
    }
    return $caller;
}

// ---------------------------------------------------------------
//  Notifications (SPEC table 11)
// ---------------------------------------------------------------
function notify(string $userType, int $userId, string $title, string $message, string $type, ?int $refId = null): void
{
    db_query(
        'INSERT INTO notifications (user_type, user_id, title, message, type, ref_id, is_read, created_at) VALUES (?,?,?,?,?,?,0,NOW())',
        [$userType, $userId, mb_substr($title, 0, 150), $message, $type, $refId]
    );
}

function notify_coordinators(string $title, string $message, string $type, ?int $refId = null): void
{
    foreach (db_all("SELECT id FROM coordinators WHERE status = 'active'") as $c) {
        notify('coordinator', (int) $c['id'], $title, $message, $type, $refId);
    }
}

/** Logs a user out everywhere (blocked accounts, password change). */
function revoke_tokens(string $type, int $id, ?string $except = null): void
{
    if ($except === null) {
        db_query('DELETE FROM api_tokens WHERE user_type = ? AND user_id = ?', [$type, $id]);
    } else {
        db_query('DELETE FROM api_tokens WHERE user_type = ? AND user_id = ? AND token <> ?', [$type, $id, $except]);
    }
}

function issue_token(string $type, int $id): string
{
    $token = bin2hex(random_bytes(32));
    $days = (int) (config()['token_days'] ?? 30);
    db_query(
        'INSERT INTO api_tokens (user_type, user_id, token, expires_at, created_at) VALUES (?,?,?, DATE_ADD(NOW(), INTERVAL ? DAY), NOW())',
        [$type, $id, $token, $days]
    );
    // housekeeping: drop expired tokens
    db_query('DELETE FROM api_tokens WHERE expires_at < NOW()');
    return $token;
}

// ---------------------------------------------------------------
//  Files: uploads/{avatars|covers|logos|cv|internships|announcements|reports}/
//  The DB keeps the relative path ('uploads/avatars/ab12....jpg');
//  responses add a full URL in "<key>_url" built from the request host,
//  so a phone on Wi-Fi gets http://<laptop-ip>/internship_api/uploads/...
// ---------------------------------------------------------------
const UPLOAD_FOLDERS = ['avatars', 'covers', 'logos', 'cv', 'internships', 'announcements', 'reports'];

/** Keys that hold a file path; every builder adds "<key>_url" for them. */
const FILE_KEYS = ['photo', 'cover_photo', 'logo', 'cv_file', 'cover_image', 'image', 'attachment',
    'company_logo', 'company_cover_photo', 'student_photo', 'student_cover_photo', 'student_cv'];

/** http(s)://host[:port]/internship_api  (no trailing slash) */
function base_url(): string
{
    $https = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
        || (($_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '') === 'https');
    $host = $_SERVER['HTTP_HOST'] ?? 'localhost';
    $dir = rtrim(str_replace('\\', '/', dirname($_SERVER['SCRIPT_NAME'] ?? '/index.php')), '/');
    return ($https ? 'https' : 'http') . '://' . $host . $dir;
}

/** Full URL of a stored relative path (null stays null; full URLs are returned unchanged). */
function media_url(?string $path): ?string
{
    if ($path === null || $path === '') return null;
    if (preg_match('#^https?://#i', $path)) return $path;
    return base_url() . '/' . ltrim($path, '/');
}

/** Adds "<key>_url" for every file key present in $row. */
function add_urls(array $row): array
{
    foreach (FILE_KEYS as $k) {
        if (array_key_exists($k, $row)) $row[$k . '_url'] = media_url($row[$k]);
    }
    return $row;
}

/** Deletes a previously stored upload (only inside uploads/). */
function delete_upload(?string $path): void
{
    if (!$path || !str_starts_with($path, 'uploads/') || str_contains($path, '..')) return;
    $full = __DIR__ . '/../' . $path;
    if (is_file($full)) @unlink($full);
}

/**
 * Validates and stores the multipart field `file`.
 * $kind: image (jpg/png/webp, 5 MB) | pdf (10 MB) | image_or_pdf.
 * Returns the relative path to store in the DB.
 */
function store_upload(string $folder, string $kind): string
{
    if (!in_array($folder, UPLOAD_FOLDERS, true)) fail(500, 'Unknown upload folder');
    $f = $_FILES['file'] ?? null;
    if (!$f || !is_array($f) || is_array($f['error'])) {
        fail(422, 'Please send the file as multipart/form-data in the field "file"');
    }
    switch ($f['error']) {
        case UPLOAD_ERR_OK:
            break;
        case UPLOAD_ERR_INI_SIZE:
        case UPLOAD_ERR_FORM_SIZE:
            fail(422, 'The file is too large');
        case UPLOAD_ERR_NO_FILE:
            fail(422, 'No file was selected');
        default:
            fail(422, 'The upload failed, please try again');
    }
    if (!is_uploaded_file($f['tmp_name'])) fail(422, 'Invalid upload');

    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($f['tmp_name']) ?: '';
    $images = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
    $isImage = isset($images[$mime]);
    $isPdf = $mime === 'application/pdf';

    $allowed = match ($kind) {
        'image' => $isImage,
        'pdf' => $isPdf,
        default => $isImage || $isPdf,
    };
    if (!$allowed) {
        fail(422, match ($kind) {
            'image' => 'Only JPG, PNG or WEBP images are allowed',
            'pdf' => 'Only PDF files are allowed',
            default => 'Only JPG, PNG, WEBP images or PDF files are allowed',
        });
    }
    if ($isImage && $f['size'] > 5 * 1024 * 1024) fail(422, 'Images can be at most 5 MB');
    if ($isPdf && $f['size'] > 10 * 1024 * 1024) fail(422, 'PDF files can be at most 10 MB');
    if ($isImage && @getimagesize($f['tmp_name']) === false) fail(422, 'The image file is damaged');

    $ext = $isPdf ? 'pdf' : $images[$mime];
    $dir = __DIR__ . '/../uploads/' . $folder;
    if (!is_dir($dir) && !mkdir($dir, 0755, true)) fail(500, 'Cannot create the upload folder');
    $name = bin2hex(random_bytes(16)) . '.' . $ext;
    if (!move_uploaded_file($f['tmp_name'], "$dir/$name")) fail(500, 'Could not save the file');
    return "uploads/$folder/$name";
}

// ---------------------------------------------------------------
//  Casting for clean JSON (ints/floats/bools like the mock backend)
// ---------------------------------------------------------------
function cast_row(?array $row, array $ints = [], array $floats = [], array $bools = []): ?array
{
    if ($row === null) return null;
    foreach ($row as $k => $v) {
        if ($v === null) continue;
        if ($k === 'id' || $k === 'ref_id' || str_ends_with($k, '_id') || in_array($k, $ints, true)) $row[$k] = (int) $v;
        elseif (in_array($k, $floats, true)) $row[$k] = (float) $v;
        elseif (in_array($k, $bools, true)) $row[$k] = (bool) $v;
    }
    return $row;
}
