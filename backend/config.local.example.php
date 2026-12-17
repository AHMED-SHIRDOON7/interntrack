<?php
// =============================================================
//  Local secrets - copy this file to backend/config.local.php
//  and put a long random value in jwt_secret (at least 32 characters), e.g.
//      php -r "echo bin2hex(random_bytes(64));"
//  config.local.php is in .gitignore: NEVER commit it (the repo is public).
//  If config.local.php is missing, the API creates it with a random
//  secret on the first request. Changing jwt_secret signs every user out.
// =============================================================
return [
    'jwt_secret' => 'CHANGE_ME_to_a_long_random_secret',

    // Gmail SMTP for "Forgot password" codes (smtp.gmail.com:587, STARTTLS).
    // mail_username = the Gmail address that sends the codes,
    // mail_password = a Google App Password (Google Account -> Security -> 2-Step Verification -> App passwords),
    //                 NOT the normal Gmail password.
    'mail_username'  => 'your.address@gmail.com',
    'mail_password'  => 'xxxx xxxx xxxx xxxx',
    'mail_from_name' => 'InternTrack',
];
