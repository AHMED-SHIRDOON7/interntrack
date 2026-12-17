import 'package:flutter_test/flutter_test.dart';
import 'package:internship_tracker/services/mock_backend.dart';

/// Checks that the mock backend follows the business rules of docs/SPEC.md section 4.
void main() {
  late MockBackend api;
  setUp(() {
    MockBackend.reset();
    api = MockBackend.instance;
  });

  MockResponse call(String method, String path, String? token, [Map<String, dynamic>? body, Map<String, String>? q]) =>
      api.handle(method, path, q ?? {}, body, token);

  String login(String email, String role, [String pw = 'password123']) {
    final r = call('POST', '/auth/login', null, {'email': email, 'password': pw, 'role': role});
    expect(r.body['success'], true, reason: r.body['message']?.toString());
    return r.body['data']['token'] as String;
  }

  test('login per role, wrong role 401, blocked 403, auth 401/403', () {
    final s = login('student@internship.so', 'student');
    login('company@internship.so', 'company');
    login('coordinator@agency.so', 'coordinator', 'admin123');
    expect(call('POST', '/auth/login', null, {'email': 'student@internship.so', 'password': 'password123', 'role': 'company'}).statusCode, 401);
    expect(call('POST', '/auth/login', null, {'email': 'blocked.student@internship.so', 'password': 'password123', 'role': 'student'}).statusCode, 403);
    expect(call('GET', '/auth/me', null).statusCode, 401);
    expect(call('GET', '/coordinator/students', s).statusCode, 403);
    // pending can log in
    login('pending.student@internship.so', 'student');
  });

  test('401 = session expired: missing / unknown token, blocked user; logout keeps working', () {
    const msg = 'Session expired, please sign in again';
    final bad = call('GET', '/auth/me', 'not-a-real-token');
    expect(bad.statusCode, 401);
    expect(bad.body['message'], msg);
    final s = login('student2@internship.so', 'student');
    expect(call('GET', '/auth/me', s).statusCode, 200);
    final k = login('coordinator@agency.so', 'coordinator', 'admin123');
    final id = call('GET', '/auth/me', s).body['data']['id'];
    expect(call('PUT', '/coordinator/students/$id/status', k, {'status': 'blocked'}).body['success'], true);
    final blocked = call('GET', '/auth/me', s);
    expect(blocked.statusCode, 401);
    expect(blocked.body['message'], msg);
    expect(call('POST', '/auth/logout', null).body['success'], true);
  });

  test('public internship list: open + not expired, joins', () {
    final s = login('student@internship.so', 'student');
    final list = (call('GET', '/internships', s).body['data'] as List).cast<Map>();
    expect(list.length, 13); // 15 - 1 closed - 1 expired
    expect(list.where((i) => i['is_featured'] == 1).length, 3);
    final first = list.firstWhere((i) => i['id'] == 1);
    expect(first['is_saved'], true);
    expect(first['category_color'], '#6366F1');
    final cats = (call('GET', '/categories', s).body['data'] as List).cast<Map>();
    expect(cats.length, 8);
  });

  test('apply rules: pending 403, ongoing placement 409, duplicate 409, re-apply after withdraw', () {
    final pending = login('pending.student@internship.so', 'student');
    final letter = {'cover_letter': 'I am very interested in this opportunity and I have the required skills.'};
    expect(call('POST', '/internships/1/apply', pending, letter).statusCode, 403);
    final hodan = login('student@internship.so', 'student');
    expect(call('POST', '/internships/1/apply', hodan, letter).statusCode, 409);
    final s2 = login('student2@internship.so', 'student');
    expect(call('POST', '/internships/4/apply', s2, letter).statusCode, 409); // already pending
    expect(call('POST', '/internships/14/apply', s2, letter).statusCode, 409); // closed
    expect(call('POST', '/internships/15/apply', s2, letter).statusCode, 409); // expired
    expect(call('PUT', '/applications/8/withdraw', s2).body['success'], true);
    expect(call('PUT', '/applications/7/withdraw', s2).statusCode, 409); // interview cannot be withdrawn
    final re = call('POST', '/internships/2/apply', s2, letter);
    expect(re.body['success'], true, reason: re.body['message']);
    expect(re.body['data']['id'], 8); // same row re-opened
  });

  test('pipeline → selected creates pending placement → approve withdraws other applications', () {
    final co = login('company@internship.so', 'company');
    expect(call('PUT', '/applications/11/status', co, {'status': 'selected'}).statusCode, 409); // no jump
    expect(call('PUT', '/applications/11/status', co, {'status': 'shortlisted'}).body['success'], true);
    expect(call('PUT', '/applications/11/status', co, {'status': 'interview'}).statusCode, 422);
    final when = DateTime.now().add(const Duration(days: 2)).toIso8601String();
    expect(call('PUT', '/applications/11/status', co, {'status': 'interview', 'interview_date': when, 'interview_location': 'HQ'}).body['success'], true);
    final sel = call('PUT', '/applications/11/status', co, {'status': 'selected'});
    expect(sel.body['success'], true, reason: sel.body['message']);
    final pid = sel.body['data']['placement_id'] as int;
    expect(sel.body['data']['placement_status'], 'pending_approval');

    final coord = login('coordinator@agency.so', 'coordinator', 'admin123');
    expect(call('PUT', '/placements/$pid/approve', coord).body['success'], true);
    final s6 = login('student6@internship.so', 'student');
    final apps = (call('GET', '/student/applications', s6).body['data'] as List).cast<Map>();
    expect(apps.firstWhere((a) => a['id'] == 12)['status'], 'withdrawn');

    expect(call('PUT', '/placements/4/approve', coord).body['success'], true);
    final s4 = login('student4@internship.so', 'student');
    final apps4 = (call('GET', '/student/applications', s4).body['data'] as List).cast<Map>();
    expect(apps4.firstWhere((a) => a['id'] == 18)['status'], 'withdrawn');
  });

  test('progress reports: unique week, locked approved, needs_revision → submitted, progress %', () {
    final hodan = login('student@internship.so', 'student');
    final dup = call('POST', '/placements/1/progress', hodan,
        {'week_no': 5, 'report_date': '2026-01-01', 'tasks': 'Many tasks were completed this week', 'hours': 30});
    expect(dup.statusCode, 409);
    expect(call('PUT', '/progress/1', hodan, {'tasks': 'Trying to edit an already approved report'}).statusCode, 409);
    final fix = call('PUT', '/progress/4', hodan, {'tasks': 'A detailed description of the tasks completed in week 4'});
    expect(fix.body['data']['status'], 'submitted');
    final p = call('GET', '/placements/1', hodan).body['data'] as Map;
    expect(p['progress_percent'], 25); // 3 approved / 12 weeks
    expect((p['progress_reports'] as List).length, 5);
    expect(call('GET', '/placements/2', hodan).statusCode, 403);
  });

  test('evaluation % and certificate rules', () {
    final co = login('company@internship.so', 'company');
    final ev = call('POST', '/placements/1/evaluate', co, {
      'punctuality': 4, 'teamwork': 4, 'technical_skills': 4, 'communication': 4, 'attitude': 4, //
      'recommendation': 'recommended',
    });
    expect(ev.body['data']['overall_score'], 80.0);
    final coord = login('coordinator@agency.so', 'coordinator', 'admin123');
    expect(call('POST', '/placements/1/certificate', coord).statusCode, 409); // not completed
    expect(call('POST', '/placements/3/certificate', coord).statusCode, 409); // already issued
    expect(call('PUT', '/placements/1/status', co, {'status': 'completed'}).body['success'], true);
    final cert = call('POST', '/placements/1/certificate', coord);
    expect(cert.body['success'], true, reason: cert.body['message']);
    expect(cert.body['data']['certificate_no'], matches(RegExp(r'^ITP-\d{4}-\d{4}$')));
  });

  test('register student → pending, duplicate email 409, coordinator verifies, reports', () {
    final data = {
      'full_name': 'Test Student', 'email': 'new@internship.so', 'password': 'secret1', 'phone': '615000000', //
      'institution': 'SIMAD University', 'department': 'CS', 'level': 2, 'gpa': '3.1',
    };
    final r = call('POST', '/auth/register/student', null, data);
    expect(r.statusCode, 201);
    expect(r.body['data']['user']['status'], 'pending');
    expect(call('POST', '/auth/register/student', null, data).statusCode, 409);
    final coord = login('coordinator@agency.so', 'coordinator', 'admin123');
    final id = r.body['data']['user']['id'];
    expect(call('PUT', '/coordinator/students/$id/status', coord, {'status': 'verified'}).body['success'], true);
    final sum = call('GET', '/reports/summary', coord).body['data'] as Map;
    expect((sum['by_category'] as List).length, 8);
    expect(call('GET', '/dashboard', coord).body['data']['inactive_placements'], 1);
    // registration opened an approval request that the status endpoint resolved
    final mine = (call('GET', '/approvals', coord, null, {'entity_type': 'student', 'q': 'Test Student'}).body['data'] as List).cast<Map>();
    expect(mine.single['status'], 'approved');
  });

  // ---------------- Approvals module ----------------
  test('approvals: list/filter, roles, reject needs note, approve updates the entity, reopen, delete', () {
    final coord = login('coordinator@agency.so', 'coordinator', 'admin123');
    final pending = (call('GET', '/approvals', coord, null, {'status': 'pending'}).body['data'] as List).cast<Map>();
    expect(pending.map((a) => a['entity_type']).toSet(), {'student', 'company', 'placement'});
    expect(pending.length, 3);
    expect(call('GET', '/approvals', login('student@internship.so', 'student')).statusCode, 403);

    // student: reject needs a note, stays pending and sees the note
    final sApp = pending.firstWhere((a) => a['entity_type'] == 'student');
    expect(sApp['display_name'], 'Najma Hassan Ali');
    expect(call('PUT', '/approvals/${sApp['id']}', coord, {'status': 'rejected'}).statusCode, 422);
    expect(call('PUT', '/approvals/${sApp['id']}', coord, {'status': 'rejected', 'note': 'Upload your student ID'}).body['success'], true);
    final najma = login('pending.student@internship.so', 'student');
    final me = call('GET', '/auth/me', najma).body['data'] as Map;
    expect(me['status'], 'pending');
    expect(me['approval_note'], 'Upload your student ID');
    expect(call('PUT', '/approvals/${sApp['id']}', coord, {'status': 'rejected', 'note': 'x'}).statusCode, 409); // same status
    expect(call('PUT', '/approvals/${sApp['id']}', coord, {'status': 'approved'}).body['success'], true);
    expect((call('GET', '/auth/me', najma).body['data'] as Map)['status'], 'verified');

    // company: approve → approved, pending rows cannot be deleted, resolved ones can
    final cApp = pending.firstWhere((a) => a['entity_type'] == 'company');
    expect(call('DELETE', '/approvals/${cApp['id']}', coord).statusCode, 409);
    expect(call('PUT', '/approvals/${cApp['id']}', coord, {'status': 'approved'}).body['success'], true);
    final co6 = login('pending.company@internship.so', 'company');
    expect((call('GET', '/auth/me', co6).body['data'] as Map)['status'], 'approved');
    expect(call('DELETE', '/approvals/${cApp['id']}', coord).body['success'], true);

    // placement: approve via the approval row → ongoing
    final pApp = pending.firstWhere((a) => a['entity_type'] == 'placement');
    final detail = call('GET', '/approvals/${pApp['id']}', coord).body['data'] as Map;
    expect((detail['entity'] as Map)['status'], 'pending_approval');
    expect(call('PUT', '/approvals/${pApp['id']}', coord, {'status': 'approved'}).body['success'], true);
    expect((call('GET', '/placements/4', coord).body['data'] as Map)['status'], 'ongoing');

    // reopen the rejected placement 5 → pending_approval, application back to selected
    final rej = (call('GET', '/approvals', coord, null, {'entity_type': 'placement', 'status': 'rejected'}).body['data'] as List).cast<Map>();
    expect(call('PUT', '/approvals/${rej.single['id']}', coord, {'status': 'pending'}).body['success'], true);
    expect((call('GET', '/placements/5', coord).body['data'] as Map)['status'], 'pending_approval');
    // an older (not latest) row cannot be changed
    final hist = (call('GET', '/approvals', coord, null, {'entity_type': 'student', 'status': 'rejected'}).body['data'] as List).cast<Map>();
    final old = hist.firstWhere((a) => a['entity_id'] == 9);
    expect(old['is_latest'], false);
    expect(call('PUT', '/approvals/${old['id']}', coord, {'status': 'approved'}).statusCode, 409);
  });

  test('my approvals: own rows only, coordinator 403', () {
    final s9 = login('student9@internship.so', 'student');
    final rows = (call('GET', '/my/approvals', s9).body['data'] as List).cast<Map>();
    expect(rows.length, 2); // rejected → approved history
    expect(rows.every((a) => a['entity_type'] == 'student' && a['entity_id'] == 9), true);
    final hodan = login('student@internship.so', 'student');
    final h = (call('GET', '/my/approvals', hodan).body['data'] as List).cast<Map>();
    expect(h.where((a) => a['entity_type'] == 'placement').length, 2); // placements 1 and 3
    final co = login('company@internship.so', 'company');
    final c = (call('GET', '/my/approvals', co).body['data'] as List).cast<Map>();
    expect(c.any((a) => a['entity_type'] == 'company' && a['entity_id'] == 1), true);
    expect(call('GET', '/my/approvals', login('coordinator@agency.so', 'coordinator', 'admin123')).statusCode, 403);
  });

  // ---------------- Placements module ----------------
  test('placements: filters, edit dates/supervisor rules, delete only rejected', () {
    final coord = login('coordinator@agency.so', 'coordinator', 'admin123');
    final inactive = (call('GET', '/placements', coord, null, {'inactive': '1'}).body['data'] as List).cast<Map>();
    expect(inactive.map((p) => p['id']), [2]);
    final byCompany = (call('GET', '/placements', coord, null, {'company_id': '1'}).body['data'] as List).cast<Map>();
    expect(byCompany.every((p) => p['company_id'] == 1), true);
    expect((call('GET', '/placements', coord, null, {'q': 'ayaan'}).body['data'] as List).length, 1);

    final co = login('company@internship.so', 'company');
    expect(call('PUT', '/placements/1', co, {}).statusCode, 422);
    expect(call('PUT', '/placements/1', co, {'start_date': '2027-01-10', 'end_date': '2027-01-01'}).statusCode, 422);
    final ok = call('PUT', '/placements/1', co, {'workplace_supervisor': 'Eng. Hawa Ali', 'end_date': '2099-01-01'});
    expect(ok.body['data']['workplace_supervisor'], 'Eng. Hawa Ali');
    expect(call('PUT', '/placements/2', co, {'workplace_supervisor': 'X'}).statusCode, 403); // not its intern
    final co3 = login('company3@internship.so', 'company');
    expect(call('PUT', '/placements/3', co3, {'workplace_supervisor': 'X'}).statusCode, 409); // completed
    expect(call('PUT', '/placements/3', coord, {'workplace_supervisor': 'Mahad Ali Omar (HQ)'}).body['success'], true);

    expect(call('DELETE', '/placements/1', coord).statusCode, 409);
    expect(call('DELETE', '/placements/5', co).statusCode, 403);
    expect(call('DELETE', '/placements/5', coord).body['success'], true);
    expect(call('GET', '/placements/5', coord).statusCode, 404);
    expect((call('GET', '/approvals', coord, null, {'entity_type': 'placement'}).body['data'] as List).any((a) => a['entity_id'] == 5), false);
  });

  // ---------------- Posts module (Facebook-style) ----------------
  test('posts: audience filter, pinned first, pagination, coordinator-only + owner-only actions', () {
    final hodan = login('student@internship.so', 'student');
    Map page(String? token, [Map<String, String>? q]) => call('GET', '/posts', token, null, q).body['data'] as Map;
    final feed = page(hodan);
    expect((feed['items'] as List).map((p) => p['id']), [2, 1]); // pinned first, no companies-only post
    expect(feed['total'], 2);
    final first = (feed['items'] as List).first as Map;
    expect(first['coordinator']['verified'], true);
    expect(first.keys, containsAll(['text', 'image_url', 'audience', 'pinned', 'reactions', 'my_reaction', 'comment_count', 'is_following']));
    expect(call('GET', '/posts/3', hodan).statusCode, 403);
    final paged = page(hodan, {'page': '1', 'per_page': '1'});
    expect(paged['has_more'], true);
    expect((page(hodan, {'page': '2', 'per_page': '1'})['items'] as List).single['id'], 1);
    expect(call('GET', '/posts', hodan, null, {'per_page': '99'}).statusCode, 422);

    // only coordinators publish; only the author edits / pins / deletes
    expect(call('POST', '/posts', hodan, {'text': 'Hello'}).statusCode, 403);
    expect(call('PUT', '/posts/1', hodan, {'text': 'x'}).statusCode, 403);
    expect(call('POST', '/posts/1/pin', hodan).statusCode, 403);
    expect(call('DELETE', '/posts/1', hodan).statusCode, 403);
    final co = login('company@internship.so', 'company');
    expect(call('POST', '/posts', co, {'text': 'Hello'}).statusCode, 403);
    final k1 = login('coordinator@agency.so', 'coordinator', 'admin123');
    final k2 = login('coordinator2@agency.so', 'coordinator', 'admin123');
    expect(call('PUT', '/posts/1', k2, {'text': 'Not mine'}).statusCode, 403);
    expect(call('POST', '/posts', k1, {'text': ''}).statusCode, 422);
    expect(call('POST', '/posts', k1, {'text': 'x', 'audience': 'nobody'}).statusCode, 422);
    expect(call('PUT', '/posts/1', k1, {}).statusCode, 422);

    final created = call('POST', '/posts', k1, {'text': 'Offices closed next week.', 'audience': 'companies', 'pinned': true});
    expect(created.statusCode, 201);
    final id = created.body['data']['id'];
    expect(created.body['data']['is_mine'], true);
    expect(((page(co)['items'] as List).first as Map)['id'], id); // pinned + newest
    expect((page(hodan)['items'] as List).any((p) => p['id'] == id), false);
    expect((page(k2)['items'] as List).length, 4); // coordinators see all audiences
    final pin = call('POST', '/posts/$id/pin', k1);
    expect(pin.body['data']['pinned'], false);
    expect(pin.body['data']['edited'], false); // pin is not an edit
    expect(call('PUT', '/posts/$id', k1, {'text': 'Offices closed next week (updated).'}).body['data']['text'], 'Offices closed next week (updated).');
    expect(call('DELETE', '/posts/$id', k1).body['success'], true);
    expect(call('GET', '/posts/$id', k1).statusCode, 404);
  });

  test('reactions: one per user, same type toggles off, other type replaces; grouped notification', () {
    final s2 = login('student2@internship.so', 'student');
    final k1 = login('coordinator@agency.so', 'coordinator', 'admin123');
    Map react(String t) => call('POST', '/posts/1/react', s2, {'type': t}).body;
    expect(call('POST', '/posts/1/react', s2, {'type': 'angry'}).statusCode, 422);
    final before = call('GET', '/posts/1', s2).body['data'] as Map;
    expect(before['my_reaction'], 'love'); // seed
    var r = react('love');
    expect(r['message'], 'Reaction removed');
    expect(r['data']['my_reaction'], null);
    expect(r['data']['reaction_count'], (before['reaction_count'] as int) - 1);
    r = react('like');
    expect(r['message'], 'Reaction added');
    r = react('care');
    expect(r['message'], 'Reaction changed');
    expect(r['data']['my_reaction'], 'care');
    expect(r['data']['reaction_count'], before['reaction_count']); // still ONE reaction from this user
    final list = call('GET', '/posts/1/reactions', s2).body['data'] as Map;
    expect((list['items'] as List).where((i) => i['user']['type'] == 'student' && i['user']['id'] == 2).length, 1);
    expect(call('POST', '/posts/3/react', s2, {'type': 'like'}).statusCode, 403); // companies-only post

    // grouped: several reactions → ONE unread notification for the author
    final co = login('company@internship.so', 'company');
    call('POST', '/posts/1/react', co, {'type': 'like'}); // replaces the seed "care"
    final notes = (call('GET', '/notifications', k1).body['data'] as List)
        .where((n) => n['title'] == 'New reactions on your post' && n['ref_id'] == 1)
        .toList();
    expect(notes.length, 1);
    expect('${notes.single['message']}', contains('others reacted'));
  });

  test('comments: anyone who can see the post; edit own; delete own or post owner', () {
    final hodan = login('student@internship.so', 'student');
    final s2 = login('student2@internship.so', 'student');
    final k1 = login('coordinator@agency.so', 'coordinator', 'admin123');
    final k2 = login('coordinator2@agency.so', 'coordinator', 'admin123');
    expect(call('POST', '/posts/1/comments', hodan, {'text': ''}).statusCode, 422);
    final c = call('POST', '/posts/1/comments', hodan, {'text': 'Great news!'});
    expect(c.statusCode, 201);
    final cid = c.body['data']['id'];
    expect(c.body['data']['can_edit'], true);
    final list = (call('GET', '/posts/1/comments', s2).body['data'] as List).cast<Map>();
    expect(list.last['text'], 'Great news!');
    expect(list.last['can_delete'], false);
    expect(call('GET', '/posts/1', s2).body['data']['comment_count'], list.length);
    expect(call('PUT', '/comments/$cid', s2, {'text': 'hack'}).statusCode, 403);
    expect(call('PUT', '/comments/$cid', k1, {'text': 'hack'}).statusCode, 403); // post owner can delete, not edit
    final edited = call('PUT', '/comments/$cid', hodan, {'text': 'Great news, thanks!'});
    expect(edited.body['data']['text'], 'Great news, thanks!');
    expect(call('DELETE', '/comments/$cid', s2).statusCode, 403);
    expect(call('DELETE', '/comments/$cid', k2).statusCode, 403); // another coordinator
    expect(call('DELETE', '/comments/$cid', k1).body['success'], true); // the post's coordinator
    final mine = call('POST', '/posts/1/comments', s2, {'text': 'Mine'}).body['data']['id'];
    expect(call('DELETE', '/comments/$mine', s2).body['success'], true);
    expect(call('POST', '/posts/3/comments', hodan, {'text': 'x'}).statusCode, 403);
    // the post owner is notified
    expect((call('GET', '/notifications', k1).body['data'] as List).any((n) => n['title'] == 'New comment on your post'), true);
  });

  test('follow: students/companies toggle, coordinators cannot; followers in audience get new posts', () {
    final s2 = login('student2@internship.so', 'student');
    final co = login('company@internship.so', 'company');
    final k1 = login('coordinator@agency.so', 'coordinator', 'admin123');
    final k2 = login('coordinator2@agency.so', 'coordinator', 'admin123');
    expect(call('POST', '/coordinators/1/follow', k2).statusCode, 403);
    final pub = call('GET', '/coordinators/1/public', s2).body['data'] as Map;
    expect(pub['is_following'], true); // seed
    expect(pub['verified'], true);
    expect(pub['post_count'], 2);
    expect((pub['posts'] as List).length, 2);
    var f = call('POST', '/coordinators/1/follow', s2).body;
    expect(f['data']['is_following'], false);
    expect(f['data']['follower_count'], (pub['follower_count'] as int) - 1);
    f = call('POST', '/coordinators/1/follow', s2).body;
    expect(f['data']['is_following'], true);
    expect(call('POST', '/coordinators/99/follow', s2).statusCode, 404);
    expect(call('POST', '/coordinators/1/follow', co).body['data']['is_following'], true);

    // new post for students → only student followers are notified
    int count(String token) => (call('GET', '/notifications', token).body['data'] as List).where((n) => n['type'] == 'post').length;
    final sBefore = count(s2), cBefore = count(co);
    call('POST', '/posts', k1, {'text': 'Workshop on Friday', 'audience': 'students'});
    expect(count(s2), sBefore + 1);
    expect(count(co), cBefore);
    call('POST', '/posts', k1, {'text': 'Hello everyone', 'audience': 'all'});
    expect(count(co), cBefore + 1);
    // the post card shows is_following, the public profile the new counts
    expect(((call('GET', '/posts', co).body['data'] as Map)['items'] as List).first['is_following'], true);
    expect(call('GET', '/coordinators/1/public', k1).body['data']['is_me'], true);
    expect(call('PUT', '/profile', k1, {'bio': 'New bio'}).body['data']['bio'], 'New bio');
  });

  test('forgot password: same answer, 60 s limit, 5 wrong codes cancel, reset token is not a login token', () {
    const answer = 'If this email is registered, a code has been sent';
    MockResponse forgot(String email, String role) => call('POST', '/auth/forgot', null, {'email': email, 'role': role});
    MockResponse verify(String code) =>
        call('POST', '/auth/verify-code', null, {'email': 'company2@internship.so', 'role': 'company', 'code': code});

    // unknown / blocked / wrong role: same answer, no code
    for (final (e, r) in [('nobody@test.so', 'student'), ('blocked.student@internship.so', 'student'), ('student@internship.so', 'company')]) {
      final res = forgot(e, r);
      expect(res.statusCode, 200);
      expect(res.body['message'], answer);
      expect(api.lastResetCode, isNull);
    }
    expect(forgot('company2@internship.so', 'admin').statusCode, 422);
    expect(forgot('company2@internship.so', 'company').body['message'], answer);
    final code1 = api.lastResetCode!;
    expect(RegExp(r'^\d{6}$').hasMatch(code1), true);
    // max 1 code per 60 s
    expect(forgot('company2@internship.so', 'company').body['message'], answer);
    expect(api.lastResetCode, isNull);

    final wrong = ((int.parse(code1) + 1) % 1000000).toString().padLeft(6, '0');
    expect(verify('12ab').statusCode, 422);
    for (var i = 1; i <= 4; i++) {
      expect(verify(wrong).body['message'], 'Wrong code. ${5 - i} ${5 - i == 1 ? 'try' : 'tries'} left.');
    }
    expect(verify(wrong).body['message'], contains('Too many wrong tries'));
    expect(verify(code1).statusCode, 422); // cancelled

    // a new code (the cancelled one no longer blocks), right code → reset token, once
    forgot('company2@internship.so', 'company');
    final code2 = api.lastResetCode!;
    final ok = verify(code2);
    expect(ok.statusCode, 200);
    final rt = ok.body['data']['reset_token'] as String;
    expect(ok.body['data']['expires_in'], 600);
    expect(verify(code2).statusCode, 422);

    // the reset token is not a login token, and a login token cannot reset
    expect(call('GET', '/auth/me', rt).statusCode, 401);
    final login2 = login('company2@internship.so', 'company');
    expect(call('POST', '/auth/reset', null, {'reset_token': login2, 'new_password': 'newpass123'}).statusCode, 422);
    expect(call('POST', '/auth/reset', null, {'reset_token': rt, 'new_password': '12345'}).statusCode, 422);
    final done = call('POST', '/auth/reset', null, {'reset_token': rt, 'new_password': 'newpass123'});
    expect(done.statusCode, 200, reason: done.body['message']?.toString());
    expect(done.body['data']['email'], 'company2@internship.so');
    expect(call('POST', '/auth/reset', null, {'reset_token': rt, 'new_password': 'again123'}).statusCode, 422);

    expect(call('POST', '/auth/login', null, {'email': 'company2@internship.so', 'password': 'password123', 'role': 'company'}).statusCode, 401);
    login('company2@internship.so', 'company', 'newpass123');
  });
}
