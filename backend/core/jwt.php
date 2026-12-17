<?php
// =============================================================
//  JWT (HS256) in plain PHP - no Composer dependency.
//  Login tokens are signed, not stored: the server keeps no token table.
//  Payload: { sub: user id, role: student|company|coordinator, iat, exp }
// =============================================================

function b64url_encode(string $bin): string
{
    return rtrim(strtr(base64_encode($bin), '+/', '-_'), '=');
}

function b64url_decode(string $txt): ?string
{
    if (!preg_match('/^[A-Za-z0-9_-]*$/', $txt)) return null;
    $pad = strlen($txt) % 4;
    if ($pad === 1) return null;
    if ($pad) $txt .= str_repeat('=', 4 - $pad);
    $bin = base64_decode(strtr($txt, '-_', '+/'), true);
    return $bin === false ? null : $bin;
}

/**
 * Secret key from backend/config.local.php ('jwt_secret').
 * That file is git-ignored (public repo). If it is missing, a random 64-byte secret is
 * generated and written on the first request; if it cannot be written the API stops with a clear error.
 */
function jwt_secret(): string
{
    static $secret = null;
    if ($secret !== null) return $secret;

    $file = __DIR__ . '/../config.local.php';
    $local = is_file($file) ? require $file : [];
    $s = is_array($local) ? (string) ($local['jwt_secret'] ?? '') : '';

    if ($s === '' || str_contains($s, 'CHANGE_ME')) {
        if (is_file($file) && $s !== '') {
            fail(500, 'Server setup: set a real jwt_secret in backend/config.local.php (the placeholder is not allowed)');
        }
        $s = bin2hex(random_bytes(64));
        $php = "<?php\n// Local secrets - NEVER commit this file (it is in .gitignore).\n"
             . "// Changing jwt_secret signs every user out.\nreturn [\n    'jwt_secret' => '" . $s . "',\n\n"
             . "    // Gmail SMTP for \"Forgot password\" codes: Gmail address + Google App Password\n"
             . "    'mail_username'  => '',\n    'mail_password'  => '',\n    'mail_from_name' => 'InternTrack',\n];\n";
        if (@file_put_contents($file, $php, LOCK_EX) === false) {
            fail(500, 'Server setup: copy backend/config.local.example.php to backend/config.local.php and set jwt_secret');
        }
    }
    if (strlen($s) < 32) fail(500, 'Server setup: jwt_secret in backend/config.local.php must be at least 32 characters');
    return $secret = $s;
}

function jwt_encode(array $payload): string
{
    $header = b64url_encode(json_encode(['alg' => 'HS256', 'typ' => 'JWT']));
    $body = b64url_encode(json_encode($payload, JSON_UNESCAPED_UNICODE));
    $sig = b64url_encode(hash_hmac('sha256', "$header.$body", jwt_secret(), true));
    return "$header.$body.$sig";
}

/** Verified payload, or null when the token is malformed, tampered with, uses another algorithm or has expired. */
function jwt_decode(string $token): ?array
{
    $parts = explode('.', $token);
    if (count($parts) !== 3) return null;
    [$h, $b, $s] = $parts;

    $header = json_decode((string) b64url_decode($h), true);
    if (!is_array($header) || ($header['alg'] ?? '') !== 'HS256') return null;   // blocks "alg":"none"

    $sig = b64url_decode($s);
    $expected = hash_hmac('sha256', "$h.$b", jwt_secret(), true);
    if ($sig === null || !hash_equals($expected, $sig)) return null;

    $payload = json_decode((string) b64url_decode($b), true);
    if (!is_array($payload)) return null;
    $now = time();
    if (!isset($payload['exp']) || !is_int($payload['exp']) || $payload['exp'] <= $now) return null;
    if (isset($payload['iat']) && is_int($payload['iat']) && $payload['iat'] > $now + 300) return null;   // issued in the future
    return $payload;
}
