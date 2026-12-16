<?php
// =============================================================
//  GET /health  (no login) – used by the app's "Test connection" button.
// =============================================================

/** @var Router $router */

$router->get('/health', function () {
    $db = 'OK';
    try {
        db_value('SELECT 1');
    } catch (Throwable $e) {
        json_error('The API is reachable but the database is not: ' . $e->getMessage(), 500);
    }
    json_response([
        'app' => 'InternTrack API',
        'version' => '2.1',
        'database' => $db,
        'server_time' => now_ts(),
        'base_url' => base_url(),
    ], 'Server is running');
});
