<?php
// =============================================================
//  InternTrack - REST API entry point (SPEC v2, docs/SPEC.md section 5)
//  Example URL:  http://localhost/internship_api/index.php/posts
// =============================================================
header('Content-Type: application/json; charset=utf-8');
header('Cache-Control: no-store, no-cache, must-revalidate'); // API data is never cached
header('Pragma: no-cache');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

date_default_timezone_set('Africa/Mogadishu');   // same zone as the MySQL session (core/Database.php)

require_once __DIR__ . '/core/helpers.php';
require_once __DIR__ . '/core/jwt.php';         // stateless login tokens (HS256)
require_once __DIR__ . '/core/Database.php';
require_once __DIR__ . '/core/Router.php';
require_once __DIR__ . '/core/builders.php';    // JSON builders (same keys as the mock backend)
require_once __DIR__ . '/core/approvals.php';   // approval decisions shared by several routes
require_once __DIR__ . '/core/mailer.php';      // Gmail SMTP (PHPMailer) for password-reset codes

set_exception_handler(function (Throwable $e) {
    if ($e instanceof ApiError) json_error($e->getMessage(), $e->getCode() ?: 400);
    json_error('Server error: ' . $e->getMessage(), 500);
});

$router = new Router();
foreach (glob(__DIR__ . '/routes/*.php') as $file) {
    require $file;   // each file registers its routes on $router
}

// Work out the path: supports /index.php/xyz and pretty URLs via .htaccess
$path = $_SERVER['PATH_INFO'] ?? '';
if ($path === '') {
    $uri = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
    $base = rtrim(dirname($_SERVER['SCRIPT_NAME']), '/');
    $path = substr($uri, strlen($base));
    $path = preg_replace('#^/index\.php#', '', $path);
}
if (isset($_GET['route'])) $path = $_GET['route'];   // fallback ?route=/posts

$router->dispatch($_SERVER['REQUEST_METHOD'], $path ?: '/');
