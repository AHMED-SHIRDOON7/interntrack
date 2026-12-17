<?php
// =============================================================
//  E-mail via Gmail SMTP (PHPMailer, backend/lib/PHPMailer - LGPL 2.1, see its LICENSE)
//  Settings in backend/config.local.php (git-ignored):
//      mail_username   Gmail address that sends the mail
//      mail_password   Google App Password (not the normal Gmail password)
//      mail_from_name  sender name, "InternTrack"
//
//  TEST MODE: while the file backend/logs/mail_test_mode exists, nothing is sent;
//  every mail is appended as one JSON line to backend/logs/mail_outbox.log
//  (the workflow test reads the code from there). Both files are git-ignored
//  and blocked from HTTP by logs/.htaccess.
// =============================================================

use PHPMailer\PHPMailer\Exception as MailException;
use PHPMailer\PHPMailer\PHPMailer;

require_once __DIR__ . '/../lib/PHPMailer/Exception.php';
require_once __DIR__ . '/../lib/PHPMailer/PHPMailer.php';
require_once __DIR__ . '/../lib/PHPMailer/SMTP.php';

const LOG_DIR = __DIR__ . '/../logs';

function mail_test_mode(): bool
{
    return is_file(LOG_DIR . '/mail_test_mode');
}

/** Server-side log line (never shown to the user): Apache error log + backend/logs/mail_errors.log. */
function mail_log(string $message): void
{
    error_log('[InternTrack mail] ' . $message);
    @file_put_contents(LOG_DIR . '/mail_errors.log', date('Y-m-d H:i:s') . '  ' . $message . PHP_EOL, FILE_APPEND | LOCK_EX);
}

/**
 * Send one e-mail (HTML + plain-text). Returns true when it was sent (or captured in test mode);
 * false on any failure - the reason is written to the server log only.
 * $extra is stored with the captured mail in test mode (e.g. the code).
 */
function send_mail(string $to, string $toName, string $subject, string $html, string $text, array $extra = []): bool
{
    if (mail_test_mode()) {
        $line = json_encode(['at' => date('c'), 'to' => $to, 'subject' => $subject, 'text' => $text] + $extra, JSON_UNESCAPED_UNICODE);
        return @file_put_contents(LOG_DIR . '/mail_outbox.log', $line . PHP_EOL, FILE_APPEND | LOCK_EX) !== false;
    }

    $cfg = local_config();
    $user = trim((string) ($cfg['mail_username'] ?? ''));
    $pass = str_replace(' ', '', (string) ($cfg['mail_password'] ?? ''));   // App Passwords are shown with spaces
    if ($user === '' || $pass === '' || str_contains($user, 'your.address')) {
        mail_log('not configured: set mail_username and mail_password in backend/config.local.php');
        return false;
    }

    $mail = new PHPMailer(true);
    try {
        $mail->isSMTP();
        $mail->Host = 'smtp.gmail.com';
        $mail->Port = 587;
        $mail->SMTPSecure = PHPMailer::ENCRYPTION_STARTTLS;
        $mail->SMTPAuth = true;
        $mail->Username = $user;
        $mail->Password = $pass;
        $mail->Timeout = 15;                         // connect timeout (s)
        $mail->getSMTPInstance()->Timelimit = 15;    // each SMTP reply (PHPMailer default: 300 s)
        $mail->CharSet = PHPMailer::CHARSET_UTF8;

        $mail->setFrom($user, (string) ($cfg['mail_from_name'] ?? 'InternTrack') ?: 'InternTrack');
        $mail->addAddress($to, $toName);
        $mail->Subject = $subject;
        $mail->isHTML(true);
        $mail->Body = $html;
        $mail->AltBody = $text;
        $mail->send();
        return true;
    } catch (MailException $e) {
        mail_log("to $to failed: " . $mail->ErrorInfo);
        return false;
    } catch (Throwable $e) {
        mail_log("to $to failed: " . $e->getMessage());
        return false;
    }
}

/** The password-reset e-mail: [subject, html, text]. */
function reset_code_mail(string $name, string $code, int $minutes): array
{
    $line = "Your InternTrack code is $code. It expires in $minutes minutes. If you didn't ask for this, ignore this email.";
    $text = "Hi $name,\n\n$line\n\n- InternTrack";
    $n = htmlspecialchars($name, ENT_QUOTES, 'UTF-8');
    $html = <<<HTML
<!DOCTYPE html>
<html lang="en"><body style="margin:0;padding:24px;background:#F8FAFC;font-family:Arial,Helvetica,sans-serif;color:#0F172A">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr><td align="center">
    <table role="presentation" width="100%" cellspacing="0" cellpadding="0"
           style="max-width:480px;background:#FFFFFF;border:1px solid #E2E8F0;border-radius:16px">
      <tr><td style="background:#2563EB;border-radius:16px 16px 0 0;padding:16px 24px;color:#FFFFFF;font-size:18px;font-weight:bold">InternTrack</td></tr>
      <tr><td style="padding:24px">
        <p style="margin:0 0 12px;font-size:15px">Hi $n,</p>
        <p style="margin:0 0 16px;font-size:15px">Your InternTrack code is:</p>
        <p style="margin:0 0 16px;font-size:32px;font-weight:bold;letter-spacing:8px;color:#2563EB">$code</p>
        <p style="margin:0 0 8px;font-size:14px">It expires in $minutes minutes.</p>
        <p style="margin:0;font-size:13px;color:#64748B">If you didn't ask for this, ignore this email.</p>
      </td></tr>
    </table>
  </td></tr></table>
</body></html>
HTML;
    return ["Your InternTrack code: $code", $html, $text];
}
