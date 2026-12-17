<?php
// =============================================================
//  Configuration - change these to match your database (XAMPP/WAMP)
// =============================================================
return [
    'db_host'     => getenv('DB_HOST') ?: '127.0.0.1',
    'db_port'     => getenv('DB_PORT') ?: '3306',
    'db_name'     => getenv('DB_NAME') ?: 'internship_db',
    'db_user'     => getenv('DB_USER') ?: 'root',
    'db_pass'     => getenv('DB_PASS') !== false ? getenv('DB_PASS') : '',
    'timezone'    => 'Africa/Mogadishu',    // PHP date() (UTC+3, no DST)
    'db_timezone' => '+03:00',              // MySQL session time_zone → NOW()/CURRENT_TIMESTAMP agree with PHP
    'token_days'  => 7,                     // JWT lifetime in days (secret: backend/config.local.php)
    'agency_name' => 'Placement Agency',    // same as AppConfig.agencyName in the app
];
