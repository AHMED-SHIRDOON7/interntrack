#!/usr/bin/env bash
# InternTrack – end-to-end workflow test against the REAL PHP + MySQL API (XAMPP).
# Run from Git Bash:   bash mobile_app/tools/api_workflow_test.sh
# Needs: Apache + MySQL running, seeded accounts alta@gmail.com / 123 (all 3 roles).
# Every row and file the test creates is removed at the end; seed rows are kept.
set -u
B=${API:-http://localhost/internship_api/index.php}
PHP=/c/xampp/php/php.exe
MYSQL="/c/xampp/mysql/bin/mysql.exe -uroot internship_db -N -B --init-command=SET@@session.time_zone='+03:00'"
UPLOADS=/c/xampp/htdocs/internship_api/uploads
SECRET_FILE=$(cygpath -w /c/xampp/htdocs/internship_api/config.local.php)
WORK=$(mktemp -d); WIN=$(cygpath -w "$WORK")
PASS=0; FAIL=0

# ---------- fixtures ----------
$PHP -r 'file_put_contents($argv[1], base64_decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="));' "$WIN\\img.png"
printf '%%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%%%EOF\n' > "$WORK/cv.pdf"

# ---------- helpers ----------
call() { # method path token [json]
  local args=(-s -X "$1" "$B$2" -H "Content-Type: application/json" -w $'\n%{http_code}')
  [ -n "$3" ] && args+=(-H "Authorization: Bearer $3")
  [ -n "${4:-}" ] && args+=(-d "$4")
  local out; out=$(curl.exe "${args[@]}"); CODE=${out##*$'\n'}; BODY=${out%$'\n'*}
}
up() { # path token file
  local out; out=$(curl.exe -s -X POST "$B$1" -H "Authorization: Bearer $2" -F "file=@$WIN\\$3" -w $'\n%{http_code}')
  CODE=${out##*$'\n'}; BODY=${out%$'\n'*}
}
j() { printf '%s' "$BODY" | $PHP -r '$d=json_decode(stream_get_contents(STDIN),true); $v=$d; foreach(explode(".",$argv[1]) as $k){ $v=(is_array($v)&&array_key_exists($k,$v))?$v[$k]:null;} echo is_bool($v)?($v?"true":"false"):(is_array($v)?json_encode($v):$v);' "$1"; }
expect() { if [ "$CODE" = "$1" ]; then PASS=$((PASS+1)); echo "PASS [$CODE] $2 — $(j message)"; else FAIL=$((FAIL+1)); echo "FAIL [$CODE != $1] $2 :: $(printf '%s' "$BODY" | head -c 300)"; fi; }
check() { if [ "$2" = "$3" ]; then PASS=$((PASS+1)); echo "PASS   $1 = $2"; else FAIL=$((FAIL+1)); echo "FAIL   $1: got '$2' expected '$3'"; fi; }
reach() { local c; c=$(curl.exe -s -o /dev/null -w '%{http_code}' "$1"); check "$2 reachable" "$c" 200; }
login() { call POST /auth/login "" "{\"email\":\"$1\",\"password\":\"$2\",\"role\":\"$3\"}"; expect 200 "login $3 $1"; TOKEN=$(j data.token); }

# ---------- snapshot (for cleanup) ----------
TABLES="interactions notifications approvals progress_reports evaluations placements saved_internships applications internships posts categories students companies"
declare -A START
for t in $TABLES; do START[$t]=$($MYSQL -e "SELECT COALESCE(MAX(id),0)+1 FROM $t"); done
SEED_STU=$($MYSQL -e "SELECT CONCAT_WS('|',IFNULL(photo,''),IFNULL(cover_photo,''),IFNULL(cv_file,'')) FROM students WHERE id=1")
SEED_CO=$($MYSQL -e "SELECT CONCAT_WS('|',IFNULL(logo,''),IFNULL(cover_photo,'')) FROM companies WHERE id=1")
SEED_K=$($MYSQL -e "SELECT CONCAT_WS('|',IFNULL(photo,''),IFNULL(cover_photo,'')) FROM coordinators WHERE id=1")
SEED_BIO=$($MYSQL -e "SELECT IFNULL(HEX(bio),'') FROM coordinators WHERE id=1")
CERTS_BEFORE=$($MYSQL -e "SELECT COUNT(*) FROM placements WHERE certificate_no IS NOT NULL")
find "$UPLOADS" -type f ! -name .htaccess | sort > "$WORK/files_before.txt"

echo "== 0. Server";            call GET /health ""; expect 200 "health"; check "database" "$(j data.database)" OK
echo "== 1. Login (alta in all 3 roles)"
login alta@gmail.com 123 student;     S=$TOKEN
login alta@gmail.com 123 company;     C=$TOKEN
login alta@gmail.com 123 coordinator; K=$TOKEN

echo "== 2. Profile photo + cover for each role"
for who in S C K; do
  tok=${!who}
  up /profile/photo "$tok" img.png; expect 200 "$who upload photo"; reach "$(j data.photo_url)" "$who photo_url"
  up /profile/cover "$tok" img.png; expect 200 "$who upload cover"; reach "$(j data.cover_photo_url)" "$who cover_photo_url"
done
up /student/cv "$S" cv.pdf; expect 200 "student upload CV"; reach "$(j data.cv_file_url)" "cv_file_url"

echo "== 3. Company posts a vacancy (+ cover image)"
DL=$(date -d "+14 days" +%F)
call GET /categories "$C"; CAT=$(j data.0.id)
call POST /internships "$C" "{\"title\":\"Workflow Test Flutter Intern\",\"category_id\":$CAT,\"description\":\"Build mobile screens with Flutter and REST APIs for our clients.\",\"location\":\"Mogadishu\",\"work_type\":\"hybrid\",\"slots\":1,\"duration_weeks\":4,\"deadline\":\"$DL\"}"
expect 201 "create vacancy"; I=$(j data.id)
up /internships/$I/cover "$C" img.png; expect 200 "vacancy cover"; reach "$(j data.cover_image_url)" "cover_image_url"

echo "== 4. Student applies"
call POST /internships/$I/apply "$S" '{"cover_letter":"I am very interested in this internship and I have Flutter experience.","attach_cv":true}'
expect 201 "apply"; A=$(j data.id)

echo "== 5. Company: shortlist → interview → select"
FUT=$(date -d "+2 days" +"%F 10:00:00")
call PUT /applications/$A/status "$C" '{"status":"shortlisted"}'; expect 200 "shortlist"
call PUT /applications/$A/status "$C" "{\"status\":\"interview\",\"interview_date\":\"$FUT\",\"interview_location\":\"Head office, KM4\",\"interview_note\":\"Bring your laptop\"}"; expect 200 "schedule interview"
call PUT /applications/$A/status "$C" '{"status":"selected"}'; expect 200 "select"; P=$(j data.placement_id)
check "placement_status" "$(j data.placement_status)" pending_approval

echo "== 6. Coordinator approves the placement"
call GET "/approvals?entity_type=placement&status=pending" "$K"; expect 200 "pending placement approvals"; AP=$(j data.0.id)
call PUT /approvals/$AP "$K" '{"status":"approved","note":"Approved - good match"}'; expect 200 "approve placement"
call GET /placements/$P "$S"; check "placement status" "$(j data.status)" ongoing

echo "== 7. Student weekly report (+ attachment)"
call POST /placements/$P/progress "$S" "{\"week_no\":1,\"report_date\":\"$(date +%F)\",\"tasks\":\"Set up the Flutter project and built the login screen.\",\"skills_learned\":\"Provider, REST\",\"hours\":30}"
expect 201 "submit report"; R=$(j data.id)
up /progress/$R/attachment "$S" img.png; expect 200 "report attachment"

echo "== 8. Company reviews the report"
call PUT /progress/$R/review "$C" '{"status":"approved","comment":"Good work"}'; expect 200 "approve report"

echo "== 9. Company evaluates + completes"
call POST /placements/$P/evaluate "$C" '{"punctuality":5,"teamwork":4,"technical_skills":5,"communication":4,"attitude":5,"recommendation":"highly_recommended","comments":"Excellent intern"}'
expect 200 "evaluate"; check "overall_score" "$(j data.overall_score)" 92
call PUT /placements/$P/status "$C" '{"status":"completed"}'; expect 200 "complete placement"

echo "== 10. Coordinator issues the certificate; student sees it"
call POST /placements/$P/certificate "$K"; expect 200 "issue certificate"; CERT=$(j data.certificate_no)
call GET /placements/$P "$S"; check "student sees certificate" "$(j data.certificate_no)" "$CERT"
call GET /notifications "$S"; expect 200 "student notifications"

echo "== 11. Register new student + company → coordinator verifies / approves"
call POST /auth/register/student "" '{"full_name":"Workflow Student","email":"wf.student@test.so","password":"secret123","phone":"615000001","institution":"SIMAD University","department":"Computer Science","level":3}'
expect 201 "register student"; NS=$(j data.token); NSID=$(j data.user.id); check "new student status" "$(j data.user.status)" pending
call POST /internships/$I/apply "$NS" '{"cover_letter":"I am very interested in this internship and I have Flutter experience."}'; expect 403 "pending student cannot apply"
call POST /auth/register/company "" '{"company_name":"Workflow Co","email":"wf.company@test.so","password":"secret123","phone":"615000002","contact_person":"Ayaan","industry":"Technology","address":"Hodan, Mogadishu"}'
expect 201 "register company"; NC=$(j data.token); NCID=$(j data.user.id)
call POST /internships "$NC" "{\"title\":\"Should fail\",\"category_id\":$CAT,\"description\":\"Pending companies cannot post vacancies yet.\",\"location\":\"Mogadishu\",\"work_type\":\"onsite\",\"slots\":1,\"duration_weeks\":4,\"deadline\":\"$DL\"}"; expect 403 "pending company cannot post"
call PUT /coordinator/students/$NSID/status "$K" '{"status":"verified"}'; expect 200 "verify student"
call PUT /coordinator/companies/$NCID/status "$K" '{"status":"approved"}'; expect 200 "approve company"
call GET /auth/me "$NS"; check "student now" "$(j data.status)" verified
call GET /auth/me "$NC"; check "company now" "$(j data.status)" approved
up /profile/photo "$NS" img.png; expect 200 "new student photo"
up /profile/cover "$NC" img.png; expect 200 "new company cover"

echo "== 12. JWT security (stateless: no token table, every bad token → 401)"
SE="Session expired, please sign in again"
check "api_tokens table gone" "$($MYSQL -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='internship_db' AND table_name='api_tokens'")" 0
check "JWT has 3 parts" "$(printf '%s' "$S" | awk -F. '{print NF}')" 3
check "JWT payload sub/role" "$($PHP -r '$p=json_decode(base64_decode(strtr(explode(".",$argv[1])[1],"-_","+/")),true); echo $p["role"].":".$p["sub"].":".(($p["exp"]-$p["iat"])/86400);' "$S")" "student:1:7"
call GET /auth/me ""; expect 401 "no token"
call GET /auth/me "garbage.token.value"; expect 401 "garbage token"; check "401 message" "$(j message)" "$SE"
# tampered: change the role in the payload, keep the old signature (role escalation attempt)
TAMP=$($PHP -r '[$h,$b,$s]=explode(".",$argv[1]); $p=json_decode(base64_decode(strtr($b,"-_","+/")),true); $p["role"]="coordinator"; echo $h.".".rtrim(strtr(base64_encode(json_encode($p)),"+/","-_"),"=").".".$s;' "$S")
call GET /dashboard "$TAMP"; expect 401 "tampered payload (role → coordinator)"; check "401 message" "$(j message)" "$SE"
BADSIG=$($PHP -r '$t=$argv[1]; $c=$t[strlen($t)-2]; $t[strlen($t)-2]=$c==="A"?"B":"A"; echo $t;' "$S")   # one character of the signature changed
call GET /auth/me "$BADSIG"; expect 401 "tampered signature"
NONE=$($PHP -r '[$h,$b]=explode(".",$argv[1]); echo rtrim(strtr(base64_encode("{\"alg\":\"none\",\"typ\":\"JWT\"}"),"+/","-_"),"=").".".$b.".";' "$S")
call GET /auth/me "$NONE"; expect 401 "alg none"
# expired: correctly signed with the real secret, exp 1 hour ago
EXP=$($PHP -r '$k=(require $argv[1])["jwt_secret"]; $e=fn($x)=>rtrim(strtr(base64_encode($x),"+/","-_"),"="); $h=$e(json_encode(["alg"=>"HS256","typ"=>"JWT"])); $b=$e(json_encode(["sub"=>1,"role"=>"student","iat"=>time()-90000,"exp"=>time()-3600])); echo "$h.$b.".$e(hash_hmac("sha256","$h.$b",$k,true));' "$SECRET_FILE")
call GET /auth/me "$EXP"; expect 401 "expired token (valid signature)"; check "401 message" "$(j message)" "$SE"
VALID=$($PHP -r '$k=(require $argv[1])["jwt_secret"]; $e=fn($x)=>rtrim(strtr(base64_encode($x),"+/","-_"),"="); $h=$e(json_encode(["alg"=>"HS256","typ"=>"JWT"])); $b=$e(json_encode(["sub"=>1,"role"=>"student","iat"=>time(),"exp"=>time()+600])); echo "$h.$b.".$e(hash_hmac("sha256","$h.$b",$k,true));' "$SECRET_FILE")
call GET /auth/me "$VALID"; expect 200 "same token shape signed with the secret is accepted"
# blocked user: token stays valid on paper, but the account check rejects it
call GET /auth/me "$NS"; expect 200 "new student token works"
call PUT /coordinator/students/$NSID/status "$K" '{"status":"blocked"}'; expect 200 "block new student"
call GET /auth/me "$NS"; expect 401 "blocked user token"; check "401 message" "$(j message)" "$SE"
call POST /auth/login "" '{"email":"wf.student@test.so","password":"secret123","role":"student"}'; expect 403 "blocked user cannot log in"
call POST /auth/logout "$C"; expect 200 "logout (nothing stored server-side)"

echo "== 13. Posts: coordinator-only, audience, reactions, comments, follow, notifications"
login coordinator@agency.so admin123 coordinator; K2=$TOKEN          # coordinator 2 (owns seed post 1)
nposts() { $MYSQL -e "SELECT COUNT(*) FROM notifications WHERE user_type='$1' AND user_id=$2 AND type='post' AND ref_id=$3 AND title LIKE '$4%'"; }
# follow toggle (students / companies only)
call POST /coordinators/1/follow "$K2"; expect 403 "coordinator cannot follow"
call POST /coordinators/1/follow "$S"; expect 200 "student follows coordinator 1"; check "is_following" "$(j data.is_following)" true
FC=$(j data.follower_count)
call POST /coordinators/1/follow "$S"; expect 200 "student unfollows (toggle)"; check "is_following" "$(j data.is_following)" false
check "follower_count -1" "$(j data.follower_count)" $((FC-1))
call POST /coordinators/1/follow "$S"; expect 200 "student follows again"
call POST /coordinators/999/follow "$S"; expect 404 "follow unknown coordinator"
# coordinator-only actions
call POST /posts "$S" '{"text":"Students cannot post"}'; expect 403 "student cannot post"
call POST /posts "$C" '{"text":"Companies cannot post"}'; expect 403 "company cannot post"
call POST /posts "$K" '{"text":""}'; expect 422 "empty post"
call POST /posts "$K" '{"text":"x","audience":"nobody"}'; expect 422 "invalid audience"
# create (students only) → follower notified, company not
call POST /posts "$K" '{"text":"CV workshop on Thursday at 10:00 in the agency hall. All students are welcome.","title":"CV workshop","audience":"students"}'
expect 201 "create students post"; PID=$(j data.id)
check "author verified" "$(j data.coordinator.verified)" true; check "is_mine" "$(j data.is_mine)" true
check "follower (student) notified" "$(nposts student 1 $PID 'New post from')" 1
check "non-follower company not notified" "$(nposts company 1 $PID 'New post from')" 0
# audience filtering
call GET "/posts?per_page=50" "$S"; expect 200 "student feed"
check "student sees it" "$(printf '%s' "$BODY" | $PHP -r '$d=json_decode(stream_get_contents(STDIN),true); echo in_array((int)$argv[1], array_column($d["data"]["items"],"id"))?"yes":"no";' $PID)" yes
call GET "/posts?per_page=50" "$C"; expect 200 "company feed"
check "company does not see it" "$(printf '%s' "$BODY" | $PHP -r '$d=json_decode(stream_get_contents(STDIN),true); echo in_array((int)$argv[1], array_column($d["data"]["items"],"id"))?"yes":"no";' $PID)" no
call GET /posts/$PID "$C"; expect 403 "company opens students-only post"
call GET "/posts?per_page=1&page=1" "$K2"; expect 200 "pagination"; check "per_page" "$(j data.per_page)" 1
call GET "/posts?per_page=99" "$S"; expect 422 "per_page too large"
# owner-only edit / pin / delete
call PUT /posts/$PID "$K2" '{"text":"not mine"}'; expect 403 "other coordinator cannot edit"
call POST /posts/$PID/pin "$K2"; expect 403 "other coordinator cannot pin"
call DELETE /posts/$PID "$K2"; expect 403 "other coordinator cannot delete"
call POST /posts/$PID/pin "$S"; expect 403 "student cannot pin"
call POST /posts/$PID/pin "$K"; expect 200 "pin"; check "pinned" "$(j data.pinned)" true; check "pin is not an edit" "$(j data.edited)" false
call GET "/posts?per_page=1" "$S"; check "pinned post first" "$(j data.items.0.id)" "$PID"
call PUT /posts/$PID "$K" '{"text":"CV workshop moved to Friday at 10:00."}'; expect 200 "edit post"; check "edited" "$(j data.edited)" true
up /posts/$PID/image "$K" img.png; expect 200 "post image"; reach "$(j data.image_url)" "post image_url"
up /posts/$PID/image "$K2" img.png; expect 403 "other coordinator cannot change image"
# reactions: toggle / replace / one per user
call POST /posts/$PID/react "$S" '{"type":"angry"}'; expect 422 "invalid reaction"
call POST /posts/$PID/react "$S" '{"type":"like"}'; expect 200 "like"; check "my_reaction" "$(j data.my_reaction)" like
call POST /posts/$PID/react "$S" '{"type":"like"}'; expect 200 "same type again"; check "removed" "$(j message)" "Reaction removed"
check "my_reaction null" "$(j data.my_reaction)" ""; check "count 0" "$(j data.reaction_count)" 0
call POST /posts/$PID/react "$S" '{"type":"like"}'; expect 200 "like again"
call POST /posts/$PID/react "$S" '{"type":"love"}'; expect 200 "replace like → love"; check "message" "$(j message)" "Reaction changed"
check "my_reaction love" "$(j data.my_reaction)" love; check "still one reaction" "$(j data.reaction_count)" 1; check "love count" "$(j data.reactions.love)" 1
check "one reaction row per user" "$($MYSQL -e "SELECT COUNT(*) FROM interactions WHERE post_id=$PID AND user_type='student' AND user_id=1 AND type IN ('like','love','care')")" 1
call POST /posts/$PID/react "$C" '{"type":"like"}'; expect 403 "company cannot react to students post"
call POST /posts/$PID/react "$K2" '{"type":"care"}'; expect 200 "another coordinator reacts"
call GET /posts/$PID/reactions "$S"; expect 200 "reactions list"; check "reactions total" "$(j data.total)" 2
check "reactions grouped in ONE notification" "$(nposts coordinator 1 $PID 'New reactions')" 1
# comments
call POST /posts/$PID/comments "$S" '{"text":"I will be there, thank you!"}'; expect 201 "student comments"; CM=$(j data.id)
check "can_edit own" "$(j data.can_edit)" true
check "post owner notified of comment" "$(nposts coordinator 1 $PID 'New comment')" 1
call POST /posts/$PID/comments "$C" '{"text":"hi"}'; expect 403 "company cannot comment on students post"
call POST /posts/$PID/comments "$S" '{"text":""}'; expect 422 "empty comment"
call PUT /comments/$CM "$S" '{"text":"I will be there on Friday, thank you!"}'; expect 200 "edit own comment"
call PUT /comments/$CM "$K" '{"text":"hack"}'; expect 403 "post owner cannot edit someone else's comment"
call DELETE /comments/$CM "$K2" ; expect 403 "other coordinator cannot delete"
call GET /posts/$PID/comments "$K"; expect 200 "comments list"; check "owner can delete" "$(j data.0.can_delete)" true
call DELETE /comments/$CM "$K"; expect 200 "post owner deletes comment"
call POST /posts/$PID/comments "$S" '{"text":"Second comment"}'; CM2=$(j data.id)
call DELETE /comments/$CM2 "$S"; expect 200 "author deletes own comment"
call GET /posts/$PID "$S"; check "comment_count" "$(j data.comment_count)" 0
# public profile + bio
call PUT /profile "$K" '{"bio":"Workflow test bio"}'; expect 200 "coordinator bio"; check "bio" "$(j data.bio)" "Workflow test bio"
call GET /coordinators/1/public "$S"; expect 200 "public profile"
check "verified" "$(j data.verified)" true; check "is_following" "$(j data.is_following)" true
check "bio shown" "$(j data.bio)" "Workflow test bio"; check "has posts" "$( [ "$(j data.post_count)" -ge 1 ] && echo yes)" yes
call GET /coordinators/1/public "$C"; check "company does not see the students post" "$(printf '%s' "$BODY" | $PHP -r '$d=json_decode(stream_get_contents(STDIN),true); echo in_array((int)$argv[1], array_column($d["data"]["posts"],"id"))?"yes":"no";' $PID)" no
# delete → reactions + comments cascade
call DELETE /posts/$PID "$K"; expect 200 "delete post"
call GET /posts/$PID "$K"; expect 404 "deleted post"
check "interactions cascaded" "$($MYSQL -e "SELECT COUNT(*) FROM interactions WHERE post_id=$PID")" 0

echo "== 14. Dashboards + reports"
call GET /dashboard "$C"; expect 200 "company dashboard"
call GET /dashboard "$K"; expect 200 "coordinator dashboard"
call GET /reports/summary "$K"; expect 200 "reports summary"; check "certificates" "$(j data.totals.certificates)" $((CERTS_BEFORE+1))
call GET /dashboard "$K"; check "coordinator dashboard has posts" "$( [ -n "$(j data.posts)" ] && echo yes)" yes
check "coordinator dashboard has pending_reports" "$( [ -n "$(j data.pending_reports)" ] && echo yes)" yes

echo "== 15. Time zone: every timestamp is Mogadishu time (UTC+3)"
# MySQL server default (my.ini default-time-zone) → phpMyAdmin / CLI show the same time as the API
check "MySQL global time_zone" "$(/c/xampp/mysql/bin/mysql.exe -uroot -N -B -e 'SELECT @@global.time_zone')" "+03:00"
call POST /internships/$I/save "$S"; expect 201 "save internship (DEFAULT CURRENT_TIMESTAMP)"
# |stored time - Mogadishu now| < 2 min, read as a plain string the way phpMyAdmin shows it
near() { $PHP -r 'date_default_timezone_set("Africa/Mogadishu"); $t=strtotime($argv[1]); echo ($t!==false && abs($t-time())<120)?"yes":"no ($argv[1] vs ".date("Y-m-d H:i:s").")";' "$1"; }
check "saved_internships.created_at" "$(near "$(/c/xampp/mysql/bin/mysql.exe -uroot internship_db -N -B -e "SELECT created_at FROM saved_internships WHERE student_id=1 AND internship_id=$I")")" yes
check "applications.updated_at (PHP NOW())" "$(near "$($MYSQL -e "SELECT updated_at FROM applications WHERE id=$A")")" yes
check "notifications.created_at" "$(near "$($MYSQL -e "SELECT MAX(created_at) FROM notifications WHERE user_type='student' AND user_id=1")")" yes
check "placements.updated_at" "$(near "$($MYSQL -e "SELECT updated_at FROM placements WHERE id=$P")")" yes
call GET /student/saved "$S"; check "API saved time = DB time" "$(near "$(printf '%s' "$BODY" | $PHP -r '$d=json_decode(stream_get_contents(STDIN),true); foreach($d["data"] as $x){ if((int)$x["id"]===(int)$argv[1]){ echo $x["saved_at"] ?? $x["created_at"] ?? ""; } }' $I)")" yes

echo "== 16. Notifications point at what they are about (type + ref_id)"
nref() { $MYSQL -e "SELECT COALESCE(GROUP_CONCAT(DISTINCT ref_id),'') FROM notifications WHERE user_type='$1' AND user_id=$2 AND type='$3' AND id >= ${START[notifications]}"; }
check "student application → application id" "$(nref student 1 application)" "$A"
check "company application → application id" "$(nref company 1 application)" "$A"
check "student placement/evaluation → placement id" "$(nref student 1 placement),$(nref student 1 evaluation)" "$P,$P"
check "student progress → placement id" "$(nref student 1 progress)" "$P"
check "company progress → placement id" "$(nref company 1 progress)" "$P"
check "no notification without ref_id" "$($MYSQL -e "SELECT COUNT(*) FROM notifications WHERE ref_id IS NULL AND id >= ${START[notifications]}")" 0

echo "== 17. Forgot password: 6-digit email code (TEST MODE: mails captured, none sent)"
LOGS=/c/xampp/htdocs/internship_api/logs; FLAG=$LOGS/mail_test_mode; OUTBOX=$LOGS/mail_outbox.log
touch "$FLAG"; trap 'rm -f "$FLAG"' EXIT   # test mode off again even if the script stops
touch "$OUTBOX"; mails() { wc -l < "$OUTBOX" | tr -d ' '; }
lastcode() { tail -1 "$OUTBOX" | $PHP -r '$m=json_decode(stream_get_contents(STDIN),true); echo $m["to"]===$argv[1]?$m["code"]:"";' "$1"; }
FA="If this email is registered, a code has been sent"
forgot() { call POST /auth/forgot "" "{\"email\":\"$1\",\"role\":\"$2\"}"; }
verify() { call POST /auth/verify-code "" "{\"email\":\"wf.company@test.so\",\"role\":\"company\",\"code\":\"$1\"}"; }
N0=$(mails)
forgot nobody.unknown@test.so company; expect 200 "unknown email"; check "unknown email: same answer" "$(j message)" "$FA"
forgot wf.student@test.so student;     expect 200 "blocked account"; check "blocked account: same answer" "$(j message)" "$FA"
check "no mail for unknown / blocked" "$(mails)" "$N0"
forgot wf.company@test.so company;     expect 200 "registered email"; check "registered email: same answer" "$(j message)" "$FA"
check "one mail captured" "$(mails)" "$((N0+1))"; CODE1=$(lastcode wf.company@test.so)
check "code is 6 digits" "$(printf '%s' "$CODE1" | grep -cE '^[0-9]{6}$')" 1
check "mail text" "$(tail -1 "$OUTBOX" | grep -c "Your InternTrack code is $CODE1. It expires in 10 minutes. If you didn't ask for this, ignore this email.")" 1
check "only the hash is stored" "$($MYSQL -e "SELECT reset_code_hash LIKE '\$2y\$%' AND reset_code_hash <> '$CODE1' AND reset_attempts = 0 AND reset_expires > NOW() + INTERVAL 9 MINUTE FROM companies WHERE id=$NCID")" 1
forgot wf.company@test.so company; expect 200 "second request within 60 s"; check "max 1 code per 60 s (no new mail)" "$(mails)" "$((N0+1))"
forgot wf.company@test.so admin; expect 422 "invalid role"
WRONG=$(printf '%06d' $(( (10#$CODE1 + 1) % 1000000 )))
for n in 1 2 3 4; do verify "$WRONG"; expect 422 "wrong code #$n"; done
check "message after 4 wrong" "$(j message)" "Wrong code. 1 try left."
check "attempts counted" "$($MYSQL -e "SELECT reset_attempts FROM companies WHERE id=$NCID")" 4
verify "$WRONG"; expect 422 "wrong code #5 cancels the code"
verify "$CODE1"; expect 422 "right code after cancel is refused"
check "code cancelled in DB" "$($MYSQL -e "SELECT reset_code_hash IS NULL AND reset_expires IS NULL AND reset_attempts = 0 FROM companies WHERE id=$NCID")" 1
forgot wf.company@test.so company; expect 200 "new code after cancel"; CODE2=$(lastcode wf.company@test.so)
$MYSQL -e "UPDATE companies SET reset_expires = NOW() - INTERVAL 1 MINUTE WHERE id=$NCID"
verify "$CODE2"; expect 422 "expired code fails"; check "expired message" "$(j message)" "This code has expired. Please ask for a new code."
forgot wf.company@test.so company; expect 200 "new code after expiry"; CODE3=$(lastcode wf.company@test.so)
verify "$CODE3"; expect 200 "right code → reset token"; RT=$(j data.reset_token)
check "reset token: purpose reset, 10 min" "$($PHP -r '$p=json_decode(base64_decode(strtr(explode(".",$argv[1])[1],"-_","+/")),true); echo $p["purpose"].":".$p["role"].":".($p["exp"]-$p["iat"]);' "$RT")" "reset:company:600"
verify "$CODE3"; expect 422 "a code works only once"
call GET /auth/me "$RT"; expect 401 "reset token cannot call /auth/me"
call GET /dashboard "$RT"; expect 401 "reset token cannot call /dashboard"
call POST /auth/reset "" "{\"reset_token\":\"$NC\",\"new_password\":\"newpass123\"}"; expect 422 "login token cannot reset a password"
call POST /auth/reset "" "{\"reset_token\":\"$RT\",\"new_password\":\"12345\"}"; expect 422 "new password min 6 characters"
call POST /auth/reset "" "{\"reset_token\":\"$RT\",\"new_password\":\"newpass123\"}"; expect 200 "reset password"
check "reset answer email" "$(j data.email)" wf.company@test.so
call POST /auth/reset "" "{\"reset_token\":\"$RT\",\"new_password\":\"another123\"}"; expect 422 "reset token works only once"
check "reset columns cleared" "$($MYSQL -e "SELECT reset_code_hash IS NULL AND reset_expires IS NULL AND reset_attempts = 0 FROM companies WHERE id=$NCID")" 1
call POST /auth/login "" '{"email":"wf.company@test.so","password":"secret123","role":"company"}'; expect 401 "old password refused"
login wf.company@test.so newpass123 company
check "reset columns never in API answers" "$(j data.user.reset_code_hash)$(j data.user.reset_attempts)$(j data.user.password_hash)" ""
rm -f "$FLAG" "$OUTBOX"

# ---------- cleanup ----------
echo "== Cleanup"
for t in $TABLES; do $MYSQL -e "DELETE FROM $t WHERE id >= ${START[$t]}; ALTER TABLE $t AUTO_INCREMENT = ${START[$t]};"; done
IFS='|' read -r a b c <<< "$SEED_STU"; $MYSQL -e "UPDATE students SET photo=NULLIF('$a',''), cover_photo=NULLIF('$b',''), cv_file=NULLIF('$c','') WHERE id=1"
IFS='|' read -r a b <<< "$SEED_CO";  $MYSQL -e "UPDATE companies SET logo=NULLIF('$a',''), cover_photo=NULLIF('$b','') WHERE id=1"
IFS='|' read -r a b <<< "$SEED_K";   $MYSQL -e "UPDATE coordinators SET photo=NULLIF('$a',''), cover_photo=NULLIF('$b',''), bio=IF('$SEED_BIO'='', NULL, CONVERT(UNHEX('$SEED_BIO') USING utf8mb4)) WHERE id=1"
find "$UPLOADS" -type f ! -name .htaccess | sort > "$WORK/files_after.txt"
comm -13 "$WORK/files_before.txt" "$WORK/files_after.txt" | while read -r f; do rm -f "$f"; done
rm -rf "$WORK"
echo "Rows left: $($MYSQL -e "SELECT CONCAT('students=',(SELECT COUNT(*) FROM students),' companies=',(SELECT COUNT(*) FROM companies),' internships=',(SELECT COUNT(*) FROM internships),' placements=',(SELECT COUNT(*) FROM placements))")"
echo; echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
