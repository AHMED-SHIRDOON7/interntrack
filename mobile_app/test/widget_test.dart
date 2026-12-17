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

  // ---------------- Announcements module ----------------
  test('announcements: audience filter, pinned first, CRUD only for coordinator', () {
    final hodan = login('student@internship.so', 'student');
    final list = (call('GET', '/announcements', hodan).body['data'] as List).cast<Map>();
    expect(list.map((a) => a['id']), [2, 1]); // pinned first, no companies-only
    expect(call('GET', '/announcements/3', hodan).statusCode, 403);
    expect(call('PUT', '/announcements/1', hodan, {'is_pinned': 1}).statusCode, 403);

    final coord = login('coordinator@agency.so', 'coordinator', 'admin123');
    expect(call('PUT', '/announcements/1', coord, {}).statusCode, 422);
    expect(call('PUT', '/announcements/1', coord, {'audience': 'nobody'}).statusCode, 422);
    expect(call('PUT', '/announcements/3', coord, {'is_pinned': 1}).body['data']['is_pinned'], 1);
    final created = call('POST', '/announcements', coord, {'title': 'Exam break', 'body': 'Offices closed next week.', 'audience': 'companies', 'is_pinned': true});
    expect(created.statusCode, 201);
    final co = login('company@internship.so', 'company');
    final forCompany = (call('GET', '/announcements', co).body['data'] as List).cast<Map>();
    expect(forCompany.first['is_pinned'], 1);
    expect(forCompany.any((a) => a['audience'] == 'students'), false);
    final id = created.body['data']['id'];
    expect(call('PUT', '/announcements/$id', coord, {'title': 'Exam break (updated)'}).body['data']['title'], 'Exam break (updated)');
    expect(call('DELETE', '/announcements/$id', coord).body['success'], true);
    expect(call('GET', '/announcements/$id', coord).statusCode, 404);
  });
}
