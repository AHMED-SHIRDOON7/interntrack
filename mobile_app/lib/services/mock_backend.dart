import 'dart:math';
// =============================================================
//  MOCK BACKEND  —  in-memory fake of the PHP REST API.
//  Implements EVERY endpoint of docs/SPEC.md section 5 with the
//  business rules of section 4, so the app can be built and tested
//  without XAMPP. The real PHP API must return the same JSON.
//
//  Response shape: { "success": bool, "message": string, "data": any }
//  Seed data lives in mock_seed.dart (SPEC section 8).
//  State is kept in memory only: it resets when the app restarts.
// =============================================================
import 'package:intl/intl.dart';

import '../config.dart';

part 'mock_seed.dart';

class MockResponse {
  final int statusCode;
  final Map<String, dynamic> body;
  MockResponse(this.statusCode, this.body);
}

class _HttpError implements Exception {
  final int code;
  final String message;
  _HttpError(this.code, this.message);
}

typedef Row = Map<String, dynamic>;

/// Logged-in caller.
class _Caller {
  final String type; // student | company | coordinator
  final int id;
  final Row row;
  _Caller(this.type, this.id, this.row);
}

class _Req {
  final MockBackend db;
  final List<int> params;
  final Map<String, String> query;
  final Row body;
  final String? token;
  _Req(this.db, this.params, this.query, this.body, this.token);

  int get id => params.first;

  _Caller auth([List<String>? roles]) {
    final c = db._caller(token);
    if (c == null) throw _HttpError(401, 'Session expired, please sign in again');
    if (roles != null && !roles.contains(c.type)) {
      throw _HttpError(403, 'You are not allowed to perform this action');
    }
    return c;
  }

  String str(String k) => (body[k] ?? '').toString().trim();
  String? strOrNull(String k) {
    final s = str(k);
    return s.isEmpty ? null : s;
  }

  /// 422 if any of [keys] is empty.
  void require(List<String> keys) {
    final missing = keys.where((k) => str(k).isEmpty).toList();
    if (missing.isNotEmpty) throw _HttpError(422, 'Please fill in the required fields: ${missing.join(', ')}');
  }
}

class _Route {
  final String method;
  final RegExp re;
  final MockResponse Function(_Req r) handler;
  _Route(this.method, String pattern, this.handler)
      : re = RegExp('^${pattern.replaceAll('{id}', r'(\d+)')}\$');
}

class MockBackend {
  MockBackend._() {
    _seed();
    _buildRoutes();
  }

  static MockBackend instance = MockBackend._();

  /// Fresh state (used by tests).
  static void reset() => instance = MockBackend._();

  // ---------------- tables ----------------
  final List<Row> coordinators = [];
  final List<Row> students = [];
  final List<Row> companies = [];
  final List<Row> categories = [];
  final List<Row> internships = [];
  final List<Row> applications = [];
  final List<Row> placements = [];
  final List<Row> reports = [];
  final List<Row> evaluations = [];
  final List<Row> saved = [];
  final List<Row> notifications = [];
  /// posts (the former announcements): title?, body (= "text"), image, audience, is_pinned.
  final List<Row> posts = [];

  /// interactions: like | love | care | comment (post_id) and follow (coordinator_id).
  final List<Row> interactions = [];

  /// approvals: one row per approval request (student | company | placement).
  final List<Row> approvals = [];

  /// Issued login tokens: token → (user_type, user_id). In-memory stand-in for the
  /// real API's stateless JWT (the server stores nothing).
  final Map<String, (String, int)> _tokens = {};
  int _tokenSeq = 0;

  /// Password reset (SPEC §4 "Password reset"): 'role:id' → state. The real API keeps this in the
  /// reset_code_hash / reset_expires / reset_attempts columns; here it never touches the user rows.
  final Map<String, _ResetState> _resets = {};

  /// Reset tokens (purpose "reset"): token → 'role:id'. Separate from [_tokens], so a reset token is
  /// never a login token and a login token never resets a password.
  final Map<String, String> _resetTokens = {};

  /// Demo mode has no e-mail: the last code "sent" (shown on the code screen in Demo mode, used by tests).
  String? lastResetCode;
  final _rnd = Random.secure();

  final List<_Route> _routes = [];

  // =============================================================
  //  ENTRY POINT
  // =============================================================
  MockResponse handle(String method, String path, Map<String, String> query, Map<String, dynamic>? body, String? token) {
    final clean = path.split('?').first;
    try {
      var pathMatched = false;
      for (final r in _routes) {
        final m = r.re.firstMatch(clean);
        if (m == null) continue;
        pathMatched = true;
        if (r.method != method) continue;
        final params = [for (var g = 1; g <= m.groupCount; g++) int.parse(m.group(g)!)];
        return r.handler(_Req(this, params, query, body ?? {}, token));
      }
      if (pathMatched) throw _HttpError(405, 'Method not allowed');
      throw _HttpError(404, 'Endpoint not found: $method $clean');
    } on _HttpError catch (e) {
      return MockResponse(e.code, {'success': false, 'message': e.message, 'data': null});
    }
  }

  // ---------------- helpers ----------------
  static final _tsFmt = DateFormat('yyyy-MM-dd HH:mm:ss');
  static final _dFmt = DateFormat('yyyy-MM-dd');
  static String ts(DateTime d) => _tsFmt.format(d);
  static String date(DateTime d) => _dFmt.format(d);
  static DateTime get _now => DateTime.now();
  static DateTime get _today => DateTime(_now.year, _now.month, _now.day);
  static DateTime? _parse(dynamic s) => s == null ? null : DateTime.tryParse('$s');

  MockResponse _ok(dynamic data, [String message = 'OK']) =>
      MockResponse(200, {'success': true, 'message': message, 'data': data});
  MockResponse _created(dynamic data, String message) =>
      MockResponse(201, {'success': true, 'message': message, 'data': data});

  int _nextId(List<Row> t) => t.isEmpty ? 1 : t.map((r) => r['id'] as int).reduce((a, b) => a > b ? a : b) + 1;

  Row? _find(List<Row> t, int id) {
    for (final r in t) {
      if (r['id'] == id) return r;
    }
    return null;
  }

  Row _get(List<Row> t, int id, String what) => _find(t, id) ?? (throw _HttpError(404, '$what not found'));

  List<Row> _table(String type) => switch (type) {
        'student' => students,
        'company' => companies,
        _ => coordinators,
      };

  _Caller? _caller(String? token) {
    if (token == null) return null;
    final t = _tokens[token];
    if (t == null) return null;
    final row = _find(_table(t.$1), t.$2);
    if (row == null || row['status'] == 'blocked') return null;
    return _Caller(t.$1, t.$2, row);
  }

  String _issueToken(String type, int id) {
    final token = 'mock.$type.$id.${_now.millisecondsSinceEpoch}.${++_tokenSeq}';
    _tokens[token] = (type, id);
    return token;
  }

  void _revokeAll(String type, int id) => _tokens.removeWhere((_, v) => v.$1 == type && v.$2 == id);

  void _notify(String userType, int userId, String title, String message, String type, [int? refId]) {
    notifications.add({
      'id': _nextId(notifications),
      'user_type': userType,
      'user_id': userId,
      'title': title,
      'message': message,
      'type': type,
      'ref_id': refId,
      'is_read': 0,
      'created_at': ts(_now),
    });
  }

  void _notifyCoordinators(String title, String message, String type, [int? refId]) {
    for (final c in coordinators.where((c) => c['status'] == 'active')) {
      _notify('coordinator', c['id'] as int, title, message, type, refId);
    }
  }

  bool _expired(Row internship) {
    final d = _parse(internship['deadline']);
    return d != null && d.isBefore(_today);
  }

  int _int(dynamic v, String field, {int? min, int? max}) {
    final n = v is int ? v : int.tryParse('${v ?? ''}'.trim());
    if (n == null) throw _HttpError(422, '$field must be a number');
    if (min != null && n < min || max != null && n > max) {
      throw _HttpError(422, '$field must be between ${min ?? ''}–${max ?? ''}');
    }
    return n;
  }

  String _validDate(String s, String field) {
    final d = DateTime.tryParse(s);
    if (d == null) throw _HttpError(422, '$field is not a valid date (YYYY-MM-DD)');
    return date(d);
  }

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _emailTaken(List<Row> table, String email, {int? exceptId}) =>
      table.any((r) => (r['email'] as String).toLowerCase() == email.toLowerCase() && r['id'] != exceptId);

  // =============================================================
  //  JSON BUILDERS (joins)
  // =============================================================
  static const _studentProfileFields = [
    'phone', 'gender', 'institution', 'faculty', 'department', 'level', 'gpa', 'skills', 'bio', 'cv_file', 'photo', //
  ];

  int _completion(Row s) {
    final filled = _studentProfileFields.where((k) => s[k] != null && '${s[k]}'.trim().isNotEmpty).length;
    return ((filled + 2) / (_studentProfileFields.length + 2) * 100).round(); // +2: full_name & email
  }

  Row _public(Row r) => Map<String, dynamic>.from(r)..remove('password');

  /// File keys → "<key>_url" (same keys as the PHP API; demo mode keeps the local path as the "URL").
  static const _fileKeys = [
    'photo', 'cover_photo', 'logo', 'cv_file', 'cover_image', 'image', 'attachment', //
    'company_logo', 'student_photo', 'student_cv',
  ];

  Row _withUrls(Row m) {
    for (final k in _fileKeys) {
      if (m.containsKey(k)) m['${k}_url'] = m[k];
    }
    return m;
  }

  Row _reportJson(Row r) => _withUrls(Map<String, dynamic>.from(r)..putIfAbsent('attachment', () => null));

  Row _userJson(String type, Row r) {
    final m = _public(r)
      ..['role'] = type
      ..putIfAbsent('cover_photo', () => null);
    if (type == 'student') {
      m
        ..putIfAbsent('date_of_birth', () => null)
        ..putIfAbsent('address', () => null);
    }
    if (type == 'student') m['profile_completion'] = _completion(r);
    if (type != 'coordinator') {
      // latest verification/approval request of this account (null for seeded accounts without one)
      final a = _latestApproval(type, r['id'] as int);
      m['approval_status'] = a?['status'];
      m['approval_note'] = a?['note'];
    }
    if (type == 'company') m['photo_url'] = m['logo'];
    if (type == 'coordinator') {
      m
        ..putIfAbsent('bio', () => null)
        ..['verified'] = true; // blue badge
    }
    return _withUrls(m);
  }

  Row _studentJson(Row s) => _userJson('student', s);

  Row _companyJson(Row c) => _withUrls(_public(c)
    ..putIfAbsent('cover_photo', () => null)
    ..['photo_url'] = c['logo']
    ..['open_internships'] = internships.where((i) => i['company_id'] == c['id'] && i['status'] == 'open' && !_expired(i)).length);

  Row _categoryJson(Row c) => Map<String, dynamic>.from(c)
    ..['open_internships'] =
        internships.where((i) => i['category_id'] == c['id'] && i['status'] == 'open' && !_expired(i)).length;

  /// placements that take a slot (selected and not rejected/terminated-before-approval)
  int _takenSlots(int internshipId, {bool includePending = false}) => placements
      .where((p) =>
          p['internship_id'] == internshipId &&
          (p['status'] == 'ongoing' || p['status'] == 'completed' || (includePending && p['status'] == 'pending_approval')))
      .length;

  Row _internshipJson(Row i, {_Caller? caller, bool withCompany = false}) {
    final company = _find(companies, i['company_id'] as int) ?? {};
    final cat = _find(categories, i['category_id'] as int) ?? {};
    final m = Map<String, dynamic>.from(i)
      ..['company_name'] = company['company_name'] ?? ''
      ..['company_logo'] = company['logo']
      ..['company_industry'] = company['industry']
      ..['category_name'] = cat['name'] ?? ''
      ..['category_icon'] = cat['icon'] ?? 'work'
      ..['category_color'] = cat['color'] ?? '#2563EB'
      ..['applicants'] = applications.where((a) => a['internship_id'] == i['id'] && a['status'] != 'withdrawn').length
      ..['remaining_slots'] = ((i['slots'] as int) - _takenSlots(i['id'] as int)).clamp(0, 9999);
    if (caller != null && caller.type == 'student') {
      m['is_saved'] = saved.any((s) => s['student_id'] == caller.id && s['internship_id'] == i['id']);
      final app = applications.where((a) => a['student_id'] == caller.id && a['internship_id'] == i['id']).firstOrNull;
      m['my_application_status'] = app?['status'];
      m['my_application_id'] = app?['id'];
    } else {
      m['is_saved'] = false;
      m['my_application_status'] = null;
      m['my_application_id'] = null;
    }
    if (withCompany) m['company'] = _companyJson(company);
    m.putIfAbsent('cover_image', () => null);
    return _withUrls(m);
  }

  Row _applicationJson(Row a, {bool nested = false}) {
    final i = _find(internships, a['internship_id'] as int) ?? {};
    final company = _find(companies, (i['company_id'] ?? 0) as int) ?? {};
    final cat = _find(categories, (i['category_id'] ?? 0) as int) ?? {};
    final s = _find(students, a['student_id'] as int) ?? {};
    final p = placements.where((p) => p['application_id'] == a['id']).firstOrNull;
    final m = Map<String, dynamic>.from(a)
      ..['internship_title'] = i['title'] ?? ''
      ..['company_name'] = company['company_name'] ?? ''
      ..['company_logo'] = company['logo']
      ..['location'] = i['location']
      ..['work_type'] = i['work_type']
      ..['category_name'] = cat['name'] ?? ''
      ..['category_icon'] = cat['icon'] ?? 'work'
      ..['category_color'] = cat['color'] ?? '#2563EB'
      ..['student_name'] = s['full_name']
      ..['student_photo'] = s['photo']
      ..['student_institution'] = s['institution']
      ..['student_department'] = s['department']
      ..['student_gpa'] = s['gpa']
      ..['student_skills'] = s['skills']
      ..['student_cv'] = s['cv_file']
      ..['placement_id'] = p?['id']
      ..['placement_status'] = p?['status'];
    m.putIfAbsent('attach_cv', () => 0);
    if (nested) {
      m['student'] = s.isEmpty ? null : _studentJson(s);
      m['internship'] = i.isEmpty ? null : _internshipJson(i);
    }
    return _withUrls(m);
  }

  List<Row> _reportsOf(int placementId) =>
      reports.where((r) => r['placement_id'] == placementId).toList()..sort((a, b) => (a['week_no'] as int).compareTo(b['week_no'] as int));

  Row _placementJson(Row p, {bool detail = false}) {
    final s = _find(students, p['student_id'] as int) ?? {};
    final i = _find(internships, p['internship_id'] as int) ?? {};
    final c = _find(companies, p['company_id'] as int) ?? {};
    final cat = _find(categories, (i['category_id'] ?? 0) as int) ?? {};
    final reps = _reportsOf(p['id'] as int);
    final weeks = (i['duration_weeks'] ?? 1) as int;
    final approved = reps.where((r) => r['status'] == 'approved').length;
    final ev = evaluations.where((e) => e['placement_id'] == p['id']).firstOrNull;

    // last activity = latest report date, or the start date when no report yet
    DateTime? last;
    for (final r in reps) {
      final d = _parse(r['report_date']);
      if (d != null && (last == null || d.isAfter(last))) last = d;
    }
    final since = last ?? _parse(p['start_date']);
    final days = since == null ? null : _today.difference(DateTime(since.year, since.month, since.day)).inDays;

    final m = Map<String, dynamic>.from(p)
      ..['student_name'] = s['full_name'] ?? ''
      ..['student_photo'] = s['photo']
      ..['institution'] = s['institution']
      ..['internship_title'] = i['title'] ?? ''
      ..['company_name'] = c['company_name'] ?? ''
      ..['company_logo'] = c['logo']
      ..['category_name'] = cat['name'] ?? ''
      ..['category_icon'] = cat['icon'] ?? 'work'
      ..['category_color'] = cat['color'] ?? '#2563EB'
      ..['duration_weeks'] = weeks
      ..['approved_reports'] = approved
      ..['total_reports'] = reps.length
      ..['progress_percent'] = (approved / weeks * 100).round().clamp(0, 100)
      ..['last_report_date'] = last == null ? null : date(last)
      ..['days_since_last_report'] = days
      ..['inactive'] = p['status'] == 'ongoing' && days != null && days >= 7
      ..['has_evaluation'] = ev != null
      ..['overall_score'] = ev?['overall_score']
      ..['updated_at'] = p['updated_at'] ?? p['created_at'];
    final appr = _latestApproval('placement', p['id'] as int);
    m['approval_id'] = appr?['id'];
    m['approval_status'] = appr?['status'];
    m['approval_note'] = appr?['note'];
    if (detail) {
      m['progress_reports'] = reps.map(_reportJson).toList();
      m['evaluation'] = ev == null ? null : Map<String, dynamic>.from(ev);
      m['student'] = s.isEmpty ? null : _studentJson(s);
      m['company'] = c.isEmpty ? null : _companyJson(c);
      m['internship'] = i.isEmpty ? null : _internshipJson(i);
    }
    return _withUrls(m);
  }

  /// Placement visible to the caller (student owner, company owner, any coordinator).
  Row _placementFor(_Caller c, int id) {
    final p = _get(placements, id, 'Placement');
    final allowed = switch (c.type) {
      'student' => p['student_id'] == c.id,
      'company' => p['company_id'] == c.id,
      _ => true,
    };
    if (!allowed) throw _HttpError(403, 'This placement does not belong to you');
    return p;
  }

  Row _ownInternship(_Caller c, int id) {
    final i = _get(internships, id, 'Internship');
    if (i['company_id'] != c.id) throw _HttpError(403, 'This internship does not belong to you');
    return i;
  }

  void _requireApprovedCompany(_Caller c) {
    if (c.row['status'] != 'approved') {
      throw _HttpError(403, 'Your company has not been approved yet. Please wait for coordinator approval.');
    }
  }

  // =============================================================
  //  APPROVALS  (SPEC section 3 table 13 + section 5 "Approvals")
  //  The approvals table is the audit trail behind students.status,
  //  companies.status and placements.status. Every decision goes
  //  through _decideAccount / _decidePlacement so that the old
  //  endpoints (/placements/{id}/approve, /coordinator/students/...)
  //  and PUT /approvals/{id} stay in sync.
  // =============================================================
  Row? _latestApproval(String type, int entityId) {
    Row? best;
    for (final a in approvals) {
      if (a['entity_type'] == type && a['entity_id'] == entityId && (best == null || (a['id'] as int) > (best['id'] as int))) {
        best = a;
      }
    }
    return best;
  }

  /// New pending approval request (student registers, company registers, company selects an applicant).
  Row _openApproval(String type, int entityId) {
    final a = {
      'id': _nextId(approvals),
      'entity_type': type,
      'entity_id': entityId,
      'status': 'pending',
      'note': null,
      'reviewed_by': null,
      'reviewed_at': null,
      'created_at': ts(_now),
      'updated_at': ts(_now),
    };
    approvals.add(a);
    return a;
  }

  /// Writes a decision on [row], or on the latest pending row of the entity
  /// (a new resolved row is created when there is none).
  Row _recordDecision(String type, int entityId, String status, String? note, int? coordinatorId, {Row? row}) {
    var a = row ?? _latestApproval(type, entityId);
    if (a == null || (row == null && a['status'] != 'pending')) a = _openApproval(type, entityId);
    a
      ..['status'] = status
      ..['note'] = note
      ..['reviewed_by'] = status == 'pending' ? null : coordinatorId
      ..['reviewed_at'] = status == 'pending' ? null : ts(_now)
      ..['updated_at'] = ts(_now);
    return a;
  }

  static const _decisions = ['approved', 'rejected', 'pending'];

  /// Student verification / company approval decision.
  /// approved: student → verified, company → approved; rejected / pending: the account stays (or goes back to) pending.
  void _decideAccount(String type, Row acc, String status, String? note, _Caller c, {Row? row}) {
    if (acc['status'] == 'blocked') {
      throw _HttpError(409, 'This account is blocked. Unblock it from the ${type == 'student' ? 'Students' : 'Companies'} list first.');
    }
    if (status == 'rejected' && (note == null || note.isEmpty)) throw _HttpError(422, 'A note is required when rejecting');
    final id = acc['id'] as int;
    final student = type == 'student';
    acc['status'] = status == 'approved' ? (student ? 'verified' : 'approved') : 'pending';
    _recordDecision(type, id, status, note, c.id, row: row);
    switch (status) {
      case 'approved':
        _notify(type, id, student ? 'Your account has been verified' : 'Your company has been approved',
            student ? 'You can now apply for internships.' : 'You can now post internships.', 'account', id);
      case 'rejected':
        _notify(type, id, student ? 'Verification not approved' : 'Company approval not granted',
            'Reason: $note. Please update your profile; the coordinator will review it again.', 'account');
      default:
        _notify(type, id, student ? 'Verification reopened' : 'Approval reopened',
            'Your ${student ? 'account verification' : 'company approval'} is being reviewed again.', 'account');
    }
  }

  /// Placement decision (SPEC section 4):
  /// approved → ongoing (other open applications withdrawn, internship closed when full);
  /// rejected → placement + application rejected with the note; pending → a rejected placement is reopened.
  void _decidePlacement(Row p, String status, String? note, _Caller c, {Row? row}) {
    final i = _get(internships, p['internship_id'] as int, 'Internship');
    final title = i['title'];
    final sname = _find(students, p['student_id'] as int)?['full_name'] ?? '';
    final app = _find(applications, p['application_id'] as int);
    switch (status) {
      case 'approved':
        if (p['status'] != 'pending_approval') throw _HttpError(409, 'This placement is not pending approval');
        if (_takenSlots(i['id'] as int) >= (i['slots'] as int)) throw _HttpError(409, 'All slots for this internship are filled');
        p['status'] = 'ongoing';
        p['coordinator_id'] = c.id;
        if (note != null && note.isNotEmpty) p['coordinator_note'] = note;
        // the student's other open applications become withdrawn
        for (final a in applications.where((a) =>
            a['student_id'] == p['student_id'] && a['id'] != p['application_id'] && ['pending', 'shortlisted', 'interview'].contains(a['status']))) {
          a['status'] = 'withdrawn';
          a['updated_at'] = ts(_now);
        }
        // close the internship when the accepted placements reach the slots
        if (_takenSlots(i['id'] as int) >= (i['slots'] as int)) i['status'] = 'closed';
        _notify('student', p['student_id'] as int, 'Placement approved!',
            'Congratulations! Your internship "$title" has started. Submit a progress report every week.', 'placement', p['id'] as int);
        _notify('company', p['company_id'] as int, 'Placement approved', '$sname — "$title" has been approved', 'placement', p['id'] as int);
      case 'rejected':
        if (p['status'] != 'pending_approval') throw _HttpError(409, 'This placement is not pending approval');
        if (note == null || note.isEmpty) throw _HttpError(422, 'A note is required when rejecting');
        p['status'] = 'rejected';
        p['coordinator_id'] = c.id;
        p['coordinator_note'] = note;
        if (app != null) {
          app['status'] = 'rejected';
          app['updated_at'] = ts(_now);
        }
        _notify('student', p['student_id'] as int, 'Placement not approved', 'The placement for "$title" was rejected: $note', 'placement', p['id'] as int);
        _notify('company', p['company_id'] as int, 'Placement not approved', 'The coordinator rejected the placement of $sname for "$title": $note', 'placement', p['id'] as int);
      default: // pending = reopen
        if (p['status'] != 'rejected') throw _HttpError(409, 'Only a rejected placement can be reopened');
        final busy = placements.any((x) =>
            x['id'] != p['id'] && x['student_id'] == p['student_id'] && (x['status'] == 'pending_approval' || x['status'] == 'ongoing'));
        if (busy) throw _HttpError(409, 'This student already has an ongoing or pending placement');
        if (_takenSlots(i['id'] as int, includePending: true) >= (i['slots'] as int)) {
          throw _HttpError(409, 'All slots for this internship are filled');
        }
        p['status'] = 'pending_approval';
        p['coordinator_id'] = null;
        p['coordinator_note'] = null;
        if (app != null) {
          app['status'] = 'selected';
          app['updated_at'] = ts(_now);
        }
        _notify('student', p['student_id'] as int, 'Placement under review again', 'The coordinator reopened your placement for "$title".', 'placement', p['id'] as int);
        _notify('company', p['company_id'] as int, 'Placement under review again', 'The placement of $sname for "$title" was reopened.', 'placement', p['id'] as int);
    }
    p['updated_at'] = ts(_now);
    _recordDecision('placement', p['id'] as int, status, (note == null || note.isEmpty) ? null : note, c.id, row: row);
  }

  Row _approvalJson(Row a, {bool detail = false}) {
    final m = Map<String, dynamic>.from(a)
      ..['reviewer_name'] = a['reviewed_by'] == null ? null : _find(coordinators, a['reviewed_by'] as int)?['full_name']
      ..['is_latest'] = _latestApproval(a['entity_type'] as String, a['entity_id'] as int)?['id'] == a['id'];
    final id = a['entity_id'] as int;
    switch (a['entity_type']) {
      case 'student':
        final s = _find(students, id) ?? {};
        m
          ..['display_name'] = s['full_name'] ?? 'Deleted student'
          ..['subtitle'] = [s['institution'], s['department']].where((x) => x != null).join(' · ')
          ..['email'] = s['email']
          ..['photo'] = s['photo']
          ..['entity_status'] = s['status'];
        if (detail) m['entity'] = s.isEmpty ? null : _studentJson(s);
      case 'company':
        final co = _find(companies, id) ?? {};
        m
          ..['display_name'] = co['company_name'] ?? 'Deleted company'
          ..['subtitle'] = [co['industry'], co['address']].where((x) => x != null).join(' · ')
          ..['email'] = co['email']
          ..['photo'] = co['logo']
          ..['entity_status'] = co['status'];
        if (detail) m['entity'] = co.isEmpty ? null : _companyJson(co);
      default:
        final p = _find(placements, id);
        final pj = p == null ? <String, dynamic>{} : _placementJson(p, detail: detail);
        m
          ..['display_name'] = pj['student_name'] ?? 'Deleted placement'
          ..['subtitle'] = p == null ? '' : '${pj['internship_title']} · ${pj['company_name']}'
          ..['email'] = null
          ..['photo'] = pj['student_photo']
          ..['entity_status'] = pj['status']
          ..['student_id'] = pj['student_id']
          ..['company_id'] = pj['company_id']
          ..['internship_title'] = pj['internship_title']
          ..['company_name'] = pj['company_name']
          ..['category_icon'] = pj['category_icon']
          ..['category_color'] = pj['category_color'];
        if (detail) m['entity'] = p == null ? null : pj;
    }
    m['photo_url'] = m['photo'];
    return m;
  }

  /// Approval rows that concern a student or a company (their account + their placements).
  bool _approvalConcerns(Row a, _Caller c) {
    if (a['entity_type'] == c.type) return a['entity_id'] == c.id;
    if (a['entity_type'] != 'placement') return false;
    final p = _find(placements, a['entity_id'] as int);
    if (p == null) return false;
    return c.type == 'student' ? p['student_id'] == c.id : p['company_id'] == c.id;
  }

  /// pending first, then the most recently changed.
  int _approvalOrder(Row a, Row b) {
    final pa = a['status'] == 'pending' ? 0 : 1;
    final pb = b['status'] == 'pending' ? 0 : 1;
    if (pa != pb) return pa.compareTo(pb);
    return '${b['updated_at']}'.compareTo('${a['updated_at']}');
  }

  // =============================================================
  //  ROUTES  (SPEC section 5)
  // =============================================================
  void _route(String method, String pattern, MockResponse Function(_Req r) h) => _routes.add(_Route(method, pattern, h));

  void _buildRoutes() {
    // ---------------- Auth & profile ----------------
    _route('POST', '/auth/login', _login);
    _route('POST', '/auth/register/student', _registerStudent);
    _route('POST', '/auth/register/company', _registerCompany);
    _route('POST', '/auth/logout', (r) {
      if (r.token != null) _tokens.remove(r.token);
      return _ok(null, 'Logged out successfully');
    });
    _route('GET', '/auth/me', (r) {
      final c = r.auth();
      return _ok(_userJson(c.type, c.row));
    });
    _route('POST', '/auth/forgot', _forgotPassword);
    _route('POST', '/auth/verify-code', _verifyResetCode);
    _route('POST', '/auth/reset', _resetPassword);
    _route('PUT', '/profile', _updateProfile);
    _route('PUT', '/profile/password', _changePassword);
    // ---------------- Uploads (PHP: multipart field `file`; mock: {"file": <local path>}) ----------------
    _route('POST', '/profile/photo', (r) {
      final c = r.auth();
      final file = _uploadedImage(r);
      c.row[c.type == 'company' ? 'logo' : 'photo'] = file;
      return _ok(_userJson(c.type, c.row), c.type == 'company' ? 'Logo updated' : 'Photo updated');
    });
    _route('DELETE', '/profile/photo', (r) {
      final c = r.auth();
      c.row[c.type == 'company' ? 'logo' : 'photo'] = null;
      return _ok(_userJson(c.type, c.row), c.type == 'company' ? 'Logo removed' : 'Photo removed');
    });
    _route('POST', '/profile/cover', (r) {
      final c = r.auth();
      c.row['cover_photo'] = _uploadedImage(r);
      return _ok(_userJson(c.type, c.row), 'Cover photo updated');
    });
    _route('DELETE', '/profile/cover', (r) {
      final c = r.auth();
      c.row['cover_photo'] = null;
      return _ok(_userJson(c.type, c.row), 'Cover photo removed');
    });
    _route('POST', '/student/cv', (r) {
      final c = r.auth(['student']);
      final name = r.str('file').isNotEmpty ? r.str('file') : r.str('cv_file');
      if (name.isEmpty) throw _HttpError(422, 'Please send the file as multipart/form-data in the field "file"');
      if (!name.toLowerCase().endsWith('.pdf')) throw _HttpError(422, 'Only PDF files are allowed');
      c.row['cv_file'] = name;
      return _ok(_userJson(c.type, c.row), 'CV uploaded');
    });
    _route('POST', '/internships/{id}/cover', (r) {
      final c = r.auth(['company']);
      final row = _ownInternship(c, r.id);
      row['cover_image'] = _uploadedImage(r);
      return _ok(_internshipJson(row), 'Cover image updated');
    });
    _route('DELETE', '/internships/{id}/cover', (r) {
      final c = r.auth(['company']);
      final row = _ownInternship(c, r.id);
      row['cover_image'] = null;
      return _ok(_internshipJson(row), 'Cover image removed');
    });
    _route('POST', '/posts/{id}/image', (r) {
      final c = r.auth(['coordinator']);
      final p = _ownPost(c, r.id);
      p['image'] = _uploadedImage(r);
      return _ok(_postJson(p, c), 'Image updated');
    });
    _route('DELETE', '/posts/{id}/image', (r) {
      final c = r.auth(['coordinator']);
      final p = _ownPost(c, r.id);
      p['image'] = null;
      return _ok(_postJson(p, c), 'Image removed');
    });
    _route('POST', '/progress/{id}/attachment', (r) {
      final c = r.auth(['student']);
      final rep = _get(reports, r.id, 'Report');
      _placementFor(c, rep['placement_id'] as int);
      if (rep['status'] == 'approved') throw _HttpError(409, 'An approved report cannot be edited');
      final f = r.str('file');
      if (f.isEmpty) throw _HttpError(422, 'Please send the file as multipart/form-data in the field "file"');
      if (!RegExp(r'\.(pdf|jpe?g|png|webp)$', caseSensitive: false).hasMatch(f)) {
        throw _HttpError(422, 'Only JPG, PNG, WEBP images or PDF files are allowed');
      }
      rep['attachment'] = f;
      return _ok(_reportJson(rep), 'Attachment uploaded');
    });

    // ---------------- Public profiles / health ----------------
    _route('GET', '/health', (r) => _ok({'app': 'InternTrack API (demo data)', 'version': '2.1', 'database': 'in-memory'}, 'Server is running'));
    _route('GET', '/companies/{id}', (r) {
      final c = r.auth();
      final co = _find(companies, r.id);
      if (co == null || (co['status'] == 'blocked' && c.type != 'coordinator')) throw _HttpError(404, 'Company not found');
      final m = _companyJson(co);
      if (c.type != 'coordinator') {
        m
          ..remove('email')
          ..remove('phone');
      }
      final open = internships.where((i) => i['company_id'] == co['id'] && i['status'] == 'open' && !_expired(i)).toList()
        ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
      m['internships'] = open.map((i) => _internshipJson(i, caller: c)).toList();
      return _ok(m);
    });
    _route('GET', '/coordinator/students/{id}', (r) {
      final c = r.auth(['coordinator', 'company']);
      final s = _get(students, r.id, 'Student');
      if (c.type == 'company') {
        final mine = internships.where((i) => i['company_id'] == c.id).map((i) => i['id']).toSet();
        if (!applications.any((a) => a['student_id'] == s['id'] && mine.contains(a['internship_id']))) {
          throw _HttpError(403, 'This student has not applied to your company');
        }
      }
      return _ok(_studentJson(s));
    });
    _route('GET', '/coordinator/internships', (r) {
      r.auth(['coordinator']);
      var list = internships.toList();
      final st = r.query['status'] ?? '';
      if (st == 'open' || st == 'closed') list = list.where((i) => i['status'] == st).toList();
      if (r.query['featured'] == '1') list = list.where((i) => i['is_featured'] == 1).toList();
      final q = (r.query['q'] ?? '').toLowerCase().trim();
      if (q.isNotEmpty) {
        list = list
            .where((i) => '${i['title']} ${_find(companies, i['company_id'] as int)?['company_name'] ?? ''}'.toLowerCase().contains(q))
            .toList();
      }
      list.sort((a, b) {
        final f = (b['is_featured'] as int).compareTo(a['is_featured'] as int);
        return f != 0 ? f : (b['created_at'] as String).compareTo(a['created_at'] as String);
      });
      return _ok(list.map((i) => _internshipJson(i)).toList());
    });

    // ---------------- Dashboard / notifications ----------------
    _route('GET', '/dashboard', _dashboard);
    _route('GET', '/notifications', (r) {
      final c = r.auth();
      final list = notifications.where((n) => n['user_type'] == c.type && n['user_id'] == c.id).toList()
        ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
      return _ok(list.map((n) => Map<String, dynamic>.from(n)).toList());
    });
    _route('PUT', '/notifications/read-all', (r) {
      final c = r.auth();
      for (final n in notifications.where((n) => n['user_type'] == c.type && n['user_id'] == c.id)) {
        n['is_read'] = 1;
      }
      return _ok(null, 'All notifications marked as read');
    });
    _route('PUT', '/notifications/{id}/read', (r) {
      final c = r.auth();
      final n = _get(notifications, r.id, 'Notification');
      if (n['user_type'] != c.type || n['user_id'] != c.id) throw _HttpError(403, 'This notification does not belong to you');
      n['is_read'] = 1;
      return _ok(null, 'Marked as read');
    });
    // ---------------- Posts · reactions · comments · follow ----------------
    _route('GET', '/posts', (r) {
      final c = r.auth();
      final page = r.query['page'] == null || r.query['page']!.isEmpty ? 1 : _qInt(r.query['page']!, 'page', 1);
      final per = r.query['per_page'] == null || r.query['per_page']!.isEmpty ? 10 : _qInt(r.query['per_page']!, 'per_page', 1, 50);
      final cid = r.query['coordinator_id'] == null || r.query['coordinator_id']!.isEmpty
          ? null
          : _qInt(r.query['coordinator_id']!, 'coordinator_id', 1);
      return _ok(_postsPage(c, page, per, cid));
    });
    _route('GET', '/posts/{id}', (r) {
      final c = r.auth();
      return _ok(_postJson(_visiblePost(c, r.id), c));
    });
    _route('POST', '/posts', (r) {
      final c = r.auth(['coordinator']);
      if (r.str('text').isEmpty) throw _HttpError(422, 'Please write something');
      final p = <String, dynamic>{
        'id': _nextId(posts),
        'coordinator_id': c.id,
        'title': null,
        'image': null,
        'audience': 'all',
        'is_pinned': 0,
        'created_at': ts(_now),
      };
      _fillPost(r, p);
      p['updated_at'] = p['created_at'];
      posts.add(p);
      final name = '${c.row['full_name']}';
      for (final (type, uid) in _followersIn(c.id, p['audience'] as String)) {
        final t = p['title'] == null ? '${p['body']}' : '${p['title']} – ${p['body']}';
        _notify(type, uid, 'New post from $name', _excerpt(t), 'post', p['id'] as int);
      }
      return _created(_postJson(p, c), 'Post published');
    });
    _route('PUT', '/posts/{id}', (r) {
      final c = r.auth(['coordinator']);
      final p = _ownPost(c, r.id);
      if (!['text', 'title', 'audience', 'pinned'].any(r.body.containsKey)) {
        throw _HttpError(422, 'Nothing to update: send text, title, audience or pinned');
      }
      final onlyPin = r.body.keys.every((k) => k == 'pinned');
      _fillPost(r, p);
      if (!onlyPin) p['updated_at'] = ts(_now);
      return _ok(_postJson(p, c), 'Post updated');
    });
    _route('POST', '/posts/{id}/pin', (r) {
      final c = r.auth(['coordinator']);
      final p = _ownPost(c, r.id);
      p['is_pinned'] = p['is_pinned'] == 1 ? 0 : 1;
      return _ok(_postJson(p, c), p['is_pinned'] == 1 ? 'Post pinned to the top' : 'Post unpinned');
    });
    _route('DELETE', '/posts/{id}', (r) {
      final c = r.auth(['coordinator']);
      final p = _ownPost(c, r.id);
      posts.remove(p);
      interactions.removeWhere((i) => i['post_id'] == p['id']); // ON DELETE CASCADE
      return _ok(null, 'Post deleted');
    });
    _route('POST', '/posts/{id}/react', (r) {
      final c = r.auth();
      final type = r.str('type');
      if (!_reactionTypes.contains(type)) throw _HttpError(422, 'type must be like, love or care');
      final p = _visiblePost(c, r.id);
      final mine = _myReactions(c, p['id'] as int);
      final same = mine.length == 1 && mine.first['type'] == type;
      interactions.removeWhere(mine.contains);
      String msg;
      if (same) {
        msg = 'Reaction removed';
      } else {
        interactions.add({
          'id': _nextId(interactions),
          'type': type,
          'user_type': c.type,
          'user_id': c.id,
          'post_id': p['id'],
          'coordinator_id': null,
          'comment_text': null,
          'created_at': ts(_now),
          'updated_at': ts(_now),
        });
        _notifyReaction(p, c);
        msg = mine.isEmpty ? 'Reaction added' : 'Reaction changed';
      }
      return _ok(_postJson(p, c), msg);
    });
    _route('GET', '/posts/{id}/reactions', (r) {
      final c = r.auth();
      final p = _visiblePost(c, r.id);
      final rows = interactions.where((i) => i['post_id'] == p['id'] && _reactionTypes.contains(i['type'])).toList()
        ..sort(_newestFirst);
      final counts = {for (final t in _reactionTypes) t: rows.where((i) => i['type'] == t).length};
      return _ok({
        'reactions': counts,
        'total': rows.length,
        'items': [
          for (final i in rows)
            {'id': i['id'], 'type': i['type'], 'user': _person(i['user_type'] as String, i['user_id'] as int), 'created_at': i['created_at']}
        ],
      });
    });
    _route('GET', '/posts/{id}/comments', (r) {
      final c = r.auth();
      final p = _visiblePost(c, r.id);
      final rows = interactions.where((i) => i['post_id'] == p['id'] && i['type'] == 'comment').toList()
        ..sort((a, b) {
          final x = (a['created_at'] as String).compareTo(b['created_at'] as String);
          return x != 0 ? x : (a['id'] as int).compareTo(b['id'] as int);
        });
      return _ok(rows.map((i) => _commentJson(i, c, p['coordinator_id'] as int)).toList());
    });
    _route('POST', '/posts/{id}/comments', (r) {
      final c = r.auth();
      final p = _visiblePost(c, r.id);
      r.require(['text']);
      if (r.str('text').length > 1000) throw _HttpError(422, 'A comment can be at most 1000 characters');
      final i = <String, dynamic>{
        'id': _nextId(interactions),
        'type': 'comment',
        'user_type': c.type,
        'user_id': c.id,
        'post_id': p['id'],
        'coordinator_id': null,
        'comment_text': r.str('text'),
        'created_at': ts(_now),
        'updated_at': ts(_now),
      };
      interactions.add(i);
      final owner = p['coordinator_id'] as int;
      if (!(c.type == 'coordinator' && c.id == owner)) {
        final name = _person(c.type, c.id)['name'];
        _notify('coordinator', owner, 'New comment on your post', '$name: ${_excerpt(r.str('text'), 100)}', 'post', p['id'] as int);
      }
      return _created(_commentJson(i, c, owner), 'Comment added');
    });
    _route('PUT', '/comments/{id}', (r) {
      final c = r.auth();
      final i = _comment(r.id);
      if (i['user_type'] != c.type || i['user_id'] != c.id) throw _HttpError(403, 'You can only edit your own comments');
      r.require(['text']);
      if (r.str('text').length > 1000) throw _HttpError(422, 'A comment can be at most 1000 characters');
      i['comment_text'] = r.str('text');
      i['updated_at'] = ts(_now);
      final p = _get(posts, i['post_id'] as int, 'Post');
      return _ok(_commentJson(i, c, p['coordinator_id'] as int), 'Comment updated');
    });
    _route('DELETE', '/comments/{id}', (r) {
      final c = r.auth();
      final i = _comment(r.id);
      final p = _get(posts, i['post_id'] as int, 'Post');
      final mine = i['user_type'] == c.type && i['user_id'] == c.id;
      final postOwner = c.type == 'coordinator' && p['coordinator_id'] == c.id;
      if (!mine && !postOwner) throw _HttpError(403, 'You can only delete your own comments');
      interactions.remove(i);
      return _ok(null, 'Comment deleted');
    });
    _route('GET', '/coordinators/{id}/public', (r) {
      final c = r.auth();
      final k = _activeCoordinator(r.id);
      final per = r.query['per_page'] == null || r.query['per_page']!.isEmpty ? 10 : _qInt(r.query['per_page']!, 'per_page', 1, 50);
      final page = _postsPage(c, 1, per, k['id'] as int);
      return _ok(_withUrls({
        'id': k['id'],
        'full_name': k['full_name'],
        'position': k['position'],
        'bio': k['bio'],
        'photo': k['photo'],
        'cover_photo': k['cover_photo'],
        'cover_url': k['cover_photo'],
        'verified': true,
        'follower_count': _followerCount(k['id'] as int),
        'post_count': page['total'],
        'is_following': _isFollowing(c, k['id'] as int),
        'is_me': c.type == 'coordinator' && c.id == k['id'],
        'can_follow': c.type != 'coordinator',
        'posts': page['items'],
        'has_more_posts': page['has_more'],
        'created_at': k['created_at'],
      }));
    });
    _route('POST', '/coordinators/{id}/follow', (r) {
      final c = r.auth(['student', 'company']);
      final k = _activeCoordinator(r.id);
      final kid = k['id'] as int;
      final mine = interactions
          .where((i) => i['type'] == 'follow' && i['coordinator_id'] == kid && i['user_type'] == c.type && i['user_id'] == c.id)
          .toList();
      final now = mine.isEmpty;
      if (now) {
        interactions.add({
          'id': _nextId(interactions),
          'type': 'follow',
          'user_type': c.type,
          'user_id': c.id,
          'post_id': null,
          'coordinator_id': kid,
          'comment_text': null,
          'created_at': ts(_now),
          'updated_at': ts(_now),
        });
      } else {
        interactions.removeWhere(mine.contains);
      }
      return _ok({'coordinator_id': kid, 'is_following': now, 'follower_count': _followerCount(kid)},
          now ? 'You are now following ${k['full_name']}' : 'You unfollowed ${k['full_name']}');
    });

    // ---------------- Categories ----------------
    _route('GET', '/categories', (r) {
      final c = r.auth();
      final list = categories.where((x) => c.type == 'coordinator' || x['is_active'] == 1).map(_categoryJson).toList();
      return _ok(list);
    });
    _route('POST', '/categories', (r) {
      r.auth(['coordinator']);
      r.require(['name', 'icon', 'color']);
      if (categories.any((x) => (x['name'] as String).toLowerCase() == r.str('name').toLowerCase())) {
        throw _HttpError(409, 'This category already exists');
      }
      final row = {
        'id': _nextId(categories),
        'name': r.str('name'),
        'icon': r.str('icon'),
        'color': r.str('color'),
        'is_active': (r.body['is_active'] ?? 1) == 0 || r.body['is_active'] == false ? 0 : 1,
        'created_at': ts(_now),
      };
      categories.add(row);
      return _created(_categoryJson(row), 'Category created');
    });
    _route('PUT', '/categories/{id}', (r) {
      r.auth(['coordinator']);
      final row = _get(categories, r.id, 'Category');
      if (r.str('name').isNotEmpty) {
        if (categories.any((x) => x['id'] != row['id'] && (x['name'] as String).toLowerCase() == r.str('name').toLowerCase())) {
          throw _HttpError(409, 'Another category already uses this name');
        }
        row['name'] = r.str('name');
      }
      if (r.str('icon').isNotEmpty) row['icon'] = r.str('icon');
      if (r.str('color').isNotEmpty) row['color'] = r.str('color');
      if (r.body.containsKey('is_active')) row['is_active'] = (r.body['is_active'] == true || '${r.body['is_active']}' == '1') ? 1 : 0;
      return _ok(_categoryJson(row), 'Category updated');
    });
    _route('DELETE', '/categories/{id}', (r) {
      r.auth(['coordinator']);
      final row = _get(categories, r.id, 'Category');
      if (internships.any((i) => i['category_id'] == row['id'])) {
        final used = internships.where((i) => i['category_id'] == row['id']).length;
        throw _HttpError(409, 'This category is used by $used internship(s). Deactivate it instead, or move those internships to another category.');
      }
      categories.remove(row);
      return _ok(null, 'Category deleted');
    });

    // ---------------- Internships ----------------
    _route('GET', '/internships', _listInternships);
    _route('GET', '/internships/{id}', (r) {
      final c = r.auth();
      final i = _get(internships, r.id, 'Internship');
      return _ok(_internshipJson(i, caller: c, withCompany: true));
    });
    _route('GET', '/company/internships', (r) {
      final c = r.auth(['company']);
      final list = internships.where((i) => i['company_id'] == c.id).toList()
        ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
      return _ok(list.map((i) => _internshipJson(i)).toList());
    });
    _route('POST', '/internships', (r) {
      final c = r.auth(['company']);
      _requireApprovedCompany(c);
      final row = <String, dynamic>{
        'id': _nextId(internships),
        'company_id': c.id,
        'is_featured': 0,
        'status': 'open',
        'created_at': ts(_now),
      };
      _fillInternship(r, row, creating: true);
      internships.add(row);
      _notifyCoordinators('New internship', '${c.row['company_name']} posted "${row['title']}"', 'application', row['id'] as int);
      return _created(_internshipJson(row), 'Internship published');
    });
    _route('PUT', '/internships/{id}', (r) {
      final c = r.auth(['company']);
      _requireApprovedCompany(c);
      final row = _ownInternship(c, r.id);
      _fillInternship(r, row, creating: false);
      return _ok(_internshipJson(row), 'Internship updated');
    });
    _route('PUT', '/internships/{id}/status', (r) {
      final c = r.auth(['company']);
      final row = _ownInternship(c, r.id);
      final st = r.str('status');
      if (!['open', 'closed'].contains(st)) throw _HttpError(422, 'status must be open or closed');
      row['status'] = st;
      return _ok(_internshipJson(row), st == 'open' ? 'Internship opened' : 'Internship closed');
    });
    _route('DELETE', '/internships/{id}', (r) {
      final c = r.auth(['company']);
      final row = _ownInternship(c, r.id);
      if (placements.any((p) => p['internship_id'] == row['id'])) {
        throw _HttpError(409, 'Cannot delete: placements are linked to it. Close it instead.');
      }
      applications.removeWhere((a) => a['internship_id'] == row['id']);
      saved.removeWhere((s) => s['internship_id'] == row['id']);
      internships.remove(row);
      return _ok(null, 'Internship deleted');
    });
    _route('PUT', '/internships/{id}/feature', (r) {
      r.auth(['coordinator']);
      final row = _get(internships, r.id, 'Internship');
      final v = r.body['is_featured'];
      final was = row['is_featured'];
      row['is_featured'] = (v == true || '$v' == '1') ? 1 : 0;
      if (row['is_featured'] == 1 && was == 0) {
        _notify('company', row['company_id'] as int, 'Internship featured', '"${row['title']}" is now featured on the home screen.',
            'application', row['id'] as int);
      }
      return _ok(_internshipJson(row), row['is_featured'] == 1 ? 'Marked as featured' : 'Removed from featured');
    });
    _route('GET', '/student/saved', (r) {
      final c = r.auth(['student']);
      final mine = saved.where((s) => s['student_id'] == c.id).toList()
        ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
      final list = <Row>[];
      for (final s in mine) {
        final i = _find(internships, s['internship_id'] as int);
        if (i != null) list.add(_internshipJson(i, caller: c)..['saved_at'] = s['created_at']);
      }
      return _ok(list);
    });
    _route('POST', '/internships/{id}/save', (r) {
      final c = r.auth(['student']);
      _get(internships, r.id, 'Internship');
      if (saved.any((s) => s['student_id'] == c.id && s['internship_id'] == r.id)) {
        return _ok(null, 'Already saved');
      }
      saved.add({'id': _nextId(saved), 'student_id': c.id, 'internship_id': r.id, 'created_at': ts(_now)});
      return _created(null, 'Saved');
    });
    _route('DELETE', '/internships/{id}/save', (r) {
      final c = r.auth(['student']);
      saved.removeWhere((s) => s['student_id'] == c.id && s['internship_id'] == r.id);
      return _ok(null, 'Removed from saved');
    });

    // ---------------- Applications ----------------
    _route('POST', '/internships/{id}/apply', _apply);
    _route('GET', '/student/applications', (r) {
      final c = r.auth(['student']);
      final list = applications.where((a) => a['student_id'] == c.id).toList()
        ..sort((a, b) => (b['applied_at'] as String).compareTo(a['applied_at'] as String));
      return _ok(list.map((a) => _applicationJson(a)).toList());
    });
    _route('PUT', '/applications/{id}/withdraw', (r) {
      final c = r.auth(['student']);
      final a = _get(applications, r.id, 'Application');
      if (a['student_id'] != c.id) throw _HttpError(403, 'This application does not belong to you');
      if (!['pending', 'shortlisted'].contains(a['status'])) {
        throw _HttpError(409, 'The application cannot be withdrawn at this stage (${a['status']})');
      }
      a['status'] = 'withdrawn';
      a['updated_at'] = ts(_now);
      final i = _find(internships, a['internship_id'] as int);
      if (i != null) {
        _notify('company', i['company_id'] as int, 'Application withdrawn',
            '${c.row['full_name']} withdrew the application for "${i['title']}"', 'application', a['id'] as int);
      }
      return _ok(_applicationJson(a), 'Application withdrawn');
    });
    _route('GET', '/company/applications', (r) {
      final c = r.auth(['company']);
      final myIds = internships.where((i) => i['company_id'] == c.id).map((i) => i['id']).toSet();
      var list = applications.where((a) => myIds.contains(a['internship_id']));
      final iid = int.tryParse(r.query['internship_id'] ?? '');
      if (iid != null) list = list.where((a) => a['internship_id'] == iid);
      final st = r.query['status'];
      if (st != null && st.isNotEmpty) list = list.where((a) => a['status'] == st);
      final out = list.toList()..sort((a, b) => (b['applied_at'] as String).compareTo(a['applied_at'] as String));
      return _ok(out.map((a) => _applicationJson(a)).toList());
    });
    _route('GET', '/applications/{id}', (r) {
      final c = r.auth();
      final a = _get(applications, r.id, 'Application');
      final i = _find(internships, a['internship_id'] as int) ?? {};
      final allowed = switch (c.type) {
        'student' => a['student_id'] == c.id,
        'company' => i['company_id'] == c.id,
        _ => true,
      };
      if (!allowed) throw _HttpError(403, 'This application does not concern you');
      return _ok(_applicationJson(a, nested: true));
    });
    _route('PUT', '/applications/{id}/status', _applicationStatus);

    // ---------------- Placements & progress ----------------
    _route('GET', '/placements', (r) {
      final c = r.auth();
      var list = placements.where((p) => switch (c.type) {
            'student' => p['student_id'] == c.id,
            'company' => p['company_id'] == c.id,
            _ => true,
          });
      final st = r.query['status'];
      if (st != null && st.isNotEmpty) list = list.where((p) => p['status'] == st);
      final cid = int.tryParse(r.query['company_id'] ?? '');
      if (cid != null) list = list.where((p) => p['company_id'] == cid);
      var out = list.map((p) => _placementJson(p)).toList();
      if (r.query['inactive'] == '1') out = out.where((p) => p['inactive'] == true).toList();
      final q = (r.query['q'] ?? '').toLowerCase().trim();
      if (q.isNotEmpty) {
        out = out
            .where((p) => [p['student_name'], p['internship_title'], p['company_name'], p['institution']]
                .any((v) => '${v ?? ''}'.toLowerCase().contains(q)))
            .toList();
      }
      out.sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
      return _ok(out);
    });
    _route('GET', '/placements/{id}', (r) {
      final c = r.auth();
      return _ok(_placementJson(_placementFor(c, r.id), detail: true));
    });
    _route('PUT', '/placements/{id}', (r) {
      final c = r.auth(['company', 'coordinator']);
      final p = _placementFor(c, r.id);
      if (c.type == 'company' && !['pending_approval', 'ongoing'].contains(p['status'])) {
        throw _HttpError(409, 'Only a pending or ongoing placement can be edited');
      }
      if (!['start_date', 'end_date', 'workplace_supervisor'].any(r.body.containsKey)) {
        throw _HttpError(422, 'Nothing to update: send start_date, end_date or workplace_supervisor');
      }
      final start = r.body.containsKey('start_date') ? _validDate(r.str('start_date'), 'start_date') : p['start_date'] as String?;
      final end = r.body.containsKey('end_date') ? _validDate(r.str('end_date'), 'end_date') : p['end_date'] as String?;
      if (start != null && end != null && !DateTime.parse(end).isAfter(DateTime.parse(start))) {
        throw _HttpError(422, 'End date must be after the start date');
      }
      p['start_date'] = start;
      p['end_date'] = end;
      if (r.body.containsKey('workplace_supervisor')) {
        final sup = r.strOrNull('workplace_supervisor');
        if (sup != null && sup.length > 120) throw _HttpError(422, 'workplace_supervisor must be at most 120 characters');
        p['workplace_supervisor'] = sup;
      }
      p['updated_at'] = ts(_now);
      final title = _find(internships, p['internship_id'] as int)?['title'] ?? '';
      final what = 'Dates: ${p['start_date']} – ${p['end_date']} · Supervisor: ${p['workplace_supervisor'] ?? '-'}';
      _notify('student', p['student_id'] as int, 'Placement details updated', '"$title" — $what', 'placement', p['id'] as int);
      if (c.type == 'coordinator') {
        _notify('company', p['company_id'] as int, 'Placement details updated', 'The coordinator updated "$title" — $what', 'placement', p['id'] as int);
      }
      return _ok(_placementJson(p), 'Placement updated');
    });
    _route('DELETE', '/placements/{id}', (r) {
      r.auth(['coordinator']);
      final p = _get(placements, r.id, 'Placement');
      if (p['status'] != 'rejected') throw _HttpError(409, 'Only rejected placements can be deleted');
      approvals.removeWhere((a) => a['entity_type'] == 'placement' && a['entity_id'] == p['id']);
      reports.removeWhere((x) => x['placement_id'] == p['id']);
      evaluations.removeWhere((x) => x['placement_id'] == p['id']);
      placements.remove(p);
      return _ok(null, 'Placement deleted');
    });
    _route('PUT', '/placements/{id}/approve', (r) {
      final c = r.auth(['coordinator']);
      final p = _get(placements, r.id, 'Placement');
      _decidePlacement(p, 'approved', r.strOrNull('note'), c);
      return _ok(_placementJson(p), 'Placement approved');
    });
    _route('PUT', '/placements/{id}/reject', (r) {
      final c = r.auth(['coordinator']);
      final p = _get(placements, r.id, 'Placement');
      if (p['status'] != 'pending_approval') throw _HttpError(409, 'This placement is not pending approval');
      r.require(['note']);
      _decidePlacement(p, 'rejected', r.str('note'), c);
      return _ok(_placementJson(p), 'Placement rejected');
    });
    _route('PUT', '/placements/{id}/supervisor', (r) {
      final c = r.auth(['company']);
      final p = _placementFor(c, r.id);
      r.require(['workplace_supervisor']);
      p['workplace_supervisor'] = r.str('workplace_supervisor');
      p['updated_at'] = ts(_now);
      _notify('student', p['student_id'] as int, 'New supervisor', 'Your workplace supervisor: ${p['workplace_supervisor']}', 'placement', p['id'] as int);
      return _ok(_placementJson(p), 'Supervisor saved');
    });
    _route('PUT', '/placements/{id}/status', (r) {
      final c = r.auth(['company', 'coordinator']);
      final p = _placementFor(c, r.id);
      final st = r.str('status');
      if (!['completed', 'terminated'].contains(st)) throw _HttpError(422, 'status must be completed or terminated');
      if (p['status'] != 'ongoing') throw _HttpError(409, 'Only an ongoing placement can be changed');
      p['status'] = st;
      p['updated_at'] = ts(_now);
      if (st == 'completed') p['end_date'] = date(_today);
      final title = _find(internships, p['internship_id'] as int)?['title'] ?? '';
      final msg = st == 'completed' ? 'Congratulations! Your internship "$title" is completed.' : 'Your internship "$title" was terminated.';
      _notify('student', p['student_id'] as int, st == 'completed' ? 'Internship completed' : 'Internship terminated', msg, 'placement', p['id'] as int);
      if (c.type == 'company') {
        _notifyCoordinators('Placement $st', '${c.row['company_name']}: "$title" — $st', 'placement', p['id'] as int);
        if (st == 'completed' && evaluations.any((e) => e['placement_id'] == p['id'])) {
          _notifyCoordinators('Certificate ready to issue', '"$title" is completed and evaluated.', 'evaluation', p['id'] as int);
        }
      } else {
        _notify('company', p['company_id'] as int, 'Placement $st', 'Coordinator: "$title" — $st', 'placement', p['id'] as int);
      }
      return _ok(_placementJson(p), st == 'completed' ? 'Placement completed' : 'Placement terminated');
    });
    _route('GET', '/placements/{id}/progress', (r) {
      final c = r.auth();
      final p = _placementFor(c, r.id);
      return _ok(_reportsOf(p['id'] as int).map(_reportJson).toList());
    });
    _route('POST', '/placements/{id}/progress', _addReport);
    _route('PUT', '/progress/{id}', _editReport);
    _route('PUT', '/progress/{id}/review', (r) {
      final c = r.auth(['company']);
      final rep = _get(reports, r.id, 'Report');
      final p = _placementFor(c, rep['placement_id'] as int);
      final st = r.str('status');
      if (!['approved', 'needs_revision'].contains(st)) throw _HttpError(422, 'status must be approved or needs_revision');
      if (st == 'needs_revision' && r.str('comment').isEmpty) {
        throw _HttpError(422, 'Please add a comment: what needs to be revised?');
      }
      rep['status'] = st;
      rep['company_comment'] = r.strOrNull('comment') ?? rep['company_comment'];
      _notify('student', p['student_id'] as int,
          st == 'approved' ? 'Report approved' : 'Report needs revision',
          'Week ${rep['week_no']}: ${st == 'approved' ? 'approved' : rep['company_comment']}', 'progress', p['id'] as int);
      return _ok(_reportJson(rep), st == 'approved' ? 'Report approved' : 'Report returned for revision');
    });
    _route('PUT', '/progress/{id}/comment', (r) {
      r.auth(['coordinator']);
      final rep = _get(reports, r.id, 'Report');
      r.require(['comment']);
      rep['coordinator_comment'] = r.str('comment');
      final p = _find(placements, rep['placement_id'] as int)!;
      _notify('student', p['student_id'] as int, 'Coordinator comment', 'Week ${rep['week_no']}: ${r.str('comment')}', 'progress', p['id'] as int);
      _notify('company', p['company_id'] as int, 'Coordinator comment', 'Week ${rep['week_no']}: ${r.str('comment')}', 'progress', p['id'] as int);
      return _ok(_reportJson(rep), 'Comment saved');
    });
    _route('POST', '/placements/{id}/evaluate', _evaluate);
    _route('POST', '/placements/{id}/certificate', _certificate);

    // ---------------- Approvals (module) ----------------
    _route('GET', '/approvals', (r) {
      r.auth(['coordinator']);
      var list = approvals.toList();
      final type = r.query['entity_type'] ?? '';
      if (type.isNotEmpty) {
        if (!['student', 'company', 'placement'].contains(type)) throw _HttpError(422, 'Invalid entity_type');
        list = list.where((a) => a['entity_type'] == type).toList();
      }
      final st = r.query['status'] ?? '';
      if (st.isNotEmpty) {
        if (!_decisions.contains(st)) throw _HttpError(422, 'Invalid status');
        list = list.where((a) => a['status'] == st).toList();
      }
      var out = list.map((a) => _approvalJson(a)).toList();
      final q = (r.query['q'] ?? '').toLowerCase().trim();
      if (q.isNotEmpty) {
        out = out
            .where((a) => [a['display_name'], a['subtitle'], a['email'], a['note']].any((v) => '${v ?? ''}'.toLowerCase().contains(q)))
            .toList();
      }
      out.sort(_approvalOrder);
      return _ok(out);
    });
    _route('GET', '/approvals/{id}', (r) {
      final c = r.auth();
      final a = _get(approvals, r.id, 'Approval');
      if (c.type != 'coordinator' && !_approvalConcerns(a, c)) throw _HttpError(403, 'This approval does not concern you');
      return _ok(_approvalJson(a, detail: true));
    });
    _route('PUT', '/approvals/{id}', (r) {
      final c = r.auth(['coordinator']);
      final a = _get(approvals, r.id, 'Approval');
      r.require(['status']);
      final st = r.str('status');
      if (!_decisions.contains(st)) throw _HttpError(422, 'status must be approved, rejected or pending');
      if (st == 'rejected' && r.str('note').isEmpty) throw _HttpError(422, 'A note is required when rejecting');
      if (a['status'] == st) throw _HttpError(409, 'This request is already ${st == 'pending' ? 'pending' : st}');
      if (_latestApproval(a['entity_type'] as String, a['entity_id'] as int)?['id'] != a['id']) {
        throw _HttpError(409, 'Only the latest request of this ${a['entity_type']} can be changed');
      }
      final note = r.strOrNull('note');
      final id = a['entity_id'] as int;
      switch (a['entity_type']) {
        case 'student':
          _decideAccount('student', _get(students, id, 'Student'), st, note, c, row: a);
        case 'company':
          _decideAccount('company', _get(companies, id, 'Company'), st, note, c, row: a);
        default:
          _decidePlacement(_get(placements, id, 'Placement'), st, note, c, row: a);
      }
      final msg = switch (st) {
        'approved' => 'Request approved',
        'rejected' => 'Request rejected',
        _ => 'Request reopened (pending)',
      };
      return _ok(_approvalJson(a, detail: true), msg);
    });
    _route('DELETE', '/approvals/{id}', (r) {
      r.auth(['coordinator']);
      final a = _get(approvals, r.id, 'Approval');
      if (a['status'] == 'pending') throw _HttpError(409, 'A pending request cannot be deleted; approve or reject it first');
      approvals.remove(a);
      return _ok(null, 'Approval record deleted');
    });
    _route('GET', '/my/approvals', (r) {
      final c = r.auth(['student', 'company']);
      final out = approvals.where((a) => _approvalConcerns(a, c)).map((a) => _approvalJson(a)).toList()
        ..sort((a, b) => '${b['updated_at']}'.compareTo('${a['updated_at']}'));
      return _ok(out);
    });

    // ---------------- Coordinator management ----------------
    _route('GET', '/coordinator/students', (r) {
      r.auth(['coordinator']);
      final list = _filterPeople(students, r, ['full_name', 'email', 'institution', 'department']);
      return _ok(list.map(_studentJson).toList());
    });
    _route('PUT', '/coordinator/students/{id}/status', (r) {
      final c = r.auth(['coordinator']);
      final s = _get(students, r.id, 'Student');
      final st = r.str('status');
      if (!['verified', 'blocked'].contains(st)) throw _HttpError(422, 'status must be verified or blocked');
      if (s['status'] == st) throw _HttpError(409, 'Student is already $st');
      final wasPending = s['status'] == 'pending';
      final wasBlocked = s['status'] == 'blocked';
      s['status'] = st;
      if (st == 'blocked') _revokeAll('student', s['id'] as int);
      // verifying a pending student resolves its approval request
      if (st == 'verified' && wasPending) _recordDecision('student', s['id'] as int, 'approved', null, c.id);
      _notify('student', s['id'] as int,
          st == 'verified' ? (wasBlocked ? 'Your account has been unblocked' : 'Your account has been verified') : 'Your account has been blocked',
          st == 'verified' ? 'You can now apply for internships.' : 'Please contact ${_agency()}.', 'account', s['id'] as int);
      return _ok(_studentJson(s), st == 'verified' ? 'Student verified' : 'Student blocked');
    });
    _route('GET', '/coordinator/companies', (r) {
      r.auth(['coordinator']);
      final list = _filterPeople(companies, r, ['company_name', 'email', 'industry', 'contact_person']);
      return _ok(list.map(_companyJson).toList());
    });
    _route('PUT', '/coordinator/companies/{id}/status', (r) {
      final c = r.auth(['coordinator']);
      final co = _get(companies, r.id, 'Company');
      final st = r.str('status');
      if (!['approved', 'blocked'].contains(st)) throw _HttpError(422, 'status must be approved or blocked');
      if (co['status'] == st) throw _HttpError(409, 'Company is already $st');
      final wasPending = co['status'] == 'pending';
      final wasBlocked = co['status'] == 'blocked';
      co['status'] = st;
      if (st == 'blocked') _revokeAll('company', co['id'] as int);
      if (st == 'approved' && wasPending) _recordDecision('company', co['id'] as int, 'approved', null, c.id);
      _notify('company', co['id'] as int,
          st == 'approved' ? (wasBlocked ? 'Your account has been unblocked' : 'Your company has been approved') : 'Your account has been blocked',
          st == 'approved' ? 'You can now post internships.' : 'Please contact ${_agency()}.', 'account', co['id'] as int);
      return _ok(_companyJson(co), st == 'approved' ? 'Company approved' : 'Company blocked');
    });
    _route('GET', '/reports/summary', _reportsSummary);
  }

  String _agency() => AppConfig.agencyName;

  /// Mock upload: {"file": <local path>} (legacy {"photo": ...} still accepted). Images only.
  String _uploadedImage(_Req r) {
    final f = r.str('file').isNotEmpty ? r.str('file') : r.str('photo');
    if (f.isEmpty) throw _HttpError(422, 'Please send the file as multipart/form-data in the field "file"');
    if (!RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(f)) {
      throw _HttpError(422, 'Only JPG, PNG or WEBP images are allowed');
    }
    return f;
  }

  // ---------------- posts helpers (same JSON keys as backend/core/builders.php) ----------------
  static const _reactionTypes = ['like', 'love', 'care'];
  static const _reactionNoticeTitle = 'New reactions on your post';

  List<String> _audienceOf(_Caller c) => switch (c.type) {
        'student' => ['all', 'students'],
        'company' => ['all', 'companies'],
        _ => ['all', 'students', 'companies'],
      };

  int _qInt(String v, String field, [int? min, int? max]) {
    final n = int.tryParse(v.trim());
    if (n == null) throw _HttpError(422, '$field must be a number');
    if ((min != null && n < min) || (max != null && n > max)) {
      throw _HttpError(422, '$field must be between ${min ?? ''}–${max ?? ''}');
    }
    return n;
  }

  int _newestFirst(Row a, Row b) {
    final x = (b['created_at'] as String).compareTo(a['created_at'] as String);
    return x != 0 ? x : (b['id'] as int).compareTo(a['id'] as int);
  }

  /// pinned first, then newest.
  int _postOrder(Row a, Row b) {
    final pa = (a['is_pinned'] ?? 0) as int;
    final pb = (b['is_pinned'] ?? 0) as int;
    if (pa != pb) return pb.compareTo(pa);
    return _newestFirst(a, b);
  }

  Row _person(String type, int id) {
    final row = _find(_table(type), id);
    return {
      'type': type,
      'id': id,
      'name': row == null ? 'Deleted account' : (type == 'company' ? row['company_name'] : row['full_name']),
      'photo': type == 'company' ? (row?['logo']) : (row?['photo']),
      'photo_url': type == 'company' ? (row?['logo']) : (row?['photo']),
      'verified': type == 'coordinator',
      if (type == 'coordinator') 'position': row?['position'],
    };
  }

  Row _visiblePost(_Caller c, int id) {
    final p = _get(posts, id, 'Post');
    if (!_audienceOf(c).contains(p['audience'])) throw _HttpError(403, 'This post is not for you');
    return p;
  }

  Row _ownPost(_Caller c, int id) {
    final p = _get(posts, id, 'Post');
    if (p['coordinator_id'] != c.id) throw _HttpError(403, 'Only the coordinator who wrote this post can change it');
    return p;
  }

  Row _comment(int id) => interactions.firstWhere((i) => i['id'] == id && i['type'] == 'comment',
      orElse: () => throw _HttpError(404, 'Comment not found'));

  List<Row> _myReactions(_Caller c, int postId) => interactions
      .where((i) => i['post_id'] == postId && i['user_type'] == c.type && i['user_id'] == c.id && _reactionTypes.contains(i['type']))
      .toList();

  Row _activeCoordinator(int id) {
    final k = _find(coordinators, id);
    if (k == null || k['status'] != 'active') throw _HttpError(404, 'Coordinator not found');
    return k;
  }

  int _followerCount(int coordinatorId) =>
      interactions.where((i) => i['type'] == 'follow' && i['coordinator_id'] == coordinatorId).length;

  bool _isFollowing(_Caller c, int coordinatorId) =>
      c.type != 'coordinator' &&
      interactions.any((i) => i['type'] == 'follow' && i['coordinator_id'] == coordinatorId && i['user_type'] == c.type && i['user_id'] == c.id);

  Row _postJson(Row p, _Caller c) {
    final id = p['id'] as int;
    final cid = p['coordinator_id'] as int;
    final mine = _myReactions(c, id);
    final reactions = {
      for (final t in _reactionTypes) t: interactions.where((i) => i['post_id'] == id && i['type'] == t).length,
    };
    final updated = (p['updated_at'] ?? p['created_at']) as String;
    return _withUrls({
      'id': id,
      'coordinator_id': cid,
      'coordinator': _person('coordinator', cid)..remove('photo'),
      'title': p['title'],
      'text': p['body'],
      'image': p['image'],
      'audience': p['audience'],
      'pinned': p['is_pinned'] == 1,
      'created_at': p['created_at'],
      'updated_at': updated,
      'edited': updated != p['created_at'],
      'reactions': reactions,
      'reaction_count': reactions.values.fold<int>(0, (a, b) => a + b),
      'my_reaction': mine.isEmpty ? null : mine.first['type'],
      'comment_count': interactions.where((i) => i['post_id'] == id && i['type'] == 'comment').length,
      'is_following': _isFollowing(c, cid),
      'is_mine': c.type == 'coordinator' && c.id == cid,
    });
  }

  Row _commentJson(Row i, _Caller c, int postOwner) {
    final mine = i['user_type'] == c.type && i['user_id'] == c.id;
    final updated = (i['updated_at'] ?? i['created_at']) as String;
    return {
      'id': i['id'],
      'post_id': i['post_id'],
      'user': _person(i['user_type'] as String, i['user_id'] as int)..remove('photo'),
      'text': i['comment_text'],
      'created_at': i['created_at'],
      'updated_at': updated,
      'edited': updated != i['created_at'],
      'can_edit': mine,
      'can_delete': mine || (c.type == 'coordinator' && c.id == postOwner),
    };
  }

  Row _postsPage(_Caller c, int page, int perPage, int? coordinatorId) {
    final all = posts
        .where((p) => _audienceOf(c).contains(p['audience']) && (coordinatorId == null || p['coordinator_id'] == coordinatorId))
        .toList()
      ..sort(_postOrder);
    final offset = (page - 1) * perPage;
    final items = all.skip(offset).take(perPage).toList();
    return {
      'items': items.map((p) => _postJson(p, c)).toList(),
      'page': page,
      'per_page': perPage,
      'total': all.length,
      'has_more': offset + items.length < all.length,
    };
  }

  void _fillPost(_Req r, Row p) {
    if (r.body.containsKey('text')) {
      if (r.str('text').isEmpty) throw _HttpError(422, 'Please write something');
      if (r.str('text').length > 5000) throw _HttpError(422, 'A post can be at most 5000 characters');
      p['body'] = r.str('text');
    }
    if (r.body.containsKey('title')) {
      if (r.str('title').length > 150) throw _HttpError(422, 'title must be at most 150 characters');
      p['title'] = r.strOrNull('title');
    }
    if (r.body.containsKey('audience')) {
      final audience = r.str('audience');
      if (!['all', 'students', 'companies'].contains(audience)) {
        throw _HttpError(422, 'audience must be all, students or companies');
      }
      p['audience'] = audience;
    }
    if (r.body.containsKey('pinned')) {
      final v = r.body['pinned'];
      p['is_pinned'] = (v == true || v == 1 || '$v' == '1' || '$v' == 'true') ? 1 : 0;
    }
  }

  /// Followers of a coordinator inside the audience (not blocked).
  List<(String, int)> _followersIn(int coordinatorId, String audience) => [
        for (final i in interactions.where((i) => i['type'] == 'follow' && i['coordinator_id'] == coordinatorId))
          if ((i['user_type'] == 'student' && audience != 'companies') || (i['user_type'] == 'company' && audience != 'students'))
            if (_find(_table(i['user_type'] as String), i['user_id'] as int)?['status'] != 'blocked')
              (i['user_type'] as String, i['user_id'] as int),
      ];

  String _excerpt(String text, [int max = 120]) {
    final t = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.length > max ? '${t.substring(0, max - 1)}…' : t;
  }

  /// ONE unread "New reactions on your post" notification per post, updated in place (no spam).
  void _notifyReaction(Row p, _Caller c) {
    final owner = p['coordinator_id'] as int;
    if (c.type == 'coordinator' && c.id == owner) return;
    final others = interactions
        .where((i) =>
            i['post_id'] == p['id'] &&
            _reactionTypes.contains(i['type']) &&
            !(i['user_type'] == c.type && i['user_id'] == c.id) &&
            !(i['user_type'] == 'coordinator' && i['user_id'] == owner))
        .length;
    final name = _person(c.type, c.id)['name'];
    var msg = others > 0 ? '$name and $others ${others == 1 ? 'other' : 'others'} reacted to your post' : '$name reacted to your post';
    msg += ': "${_excerpt('${p['body']}', 60)}"';
    final open = notifications.where((n) =>
        n['user_type'] == 'coordinator' &&
        n['user_id'] == owner &&
        n['type'] == 'post' &&
        n['ref_id'] == p['id'] &&
        n['title'] == _reactionNoticeTitle &&
        n['is_read'] == 0);
    if (open.isNotEmpty) {
      open.last
        ..['message'] = msg
        ..['created_at'] = ts(_now);
    } else {
      _notify('coordinator', owner, _reactionNoticeTitle, msg, 'post', p['id'] as int);
    }
  }

  List<Row> _filterPeople(List<Row> table, _Req r, List<String> searchIn) {
    var list = table.toList();
    final st = r.query['status'];
    if (st != null && st.isNotEmpty) list = list.where((x) => x['status'] == st).toList();
    final q = (r.query['q'] ?? '').toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((x) => searchIn.any((k) => '${x[k] ?? ''}'.toLowerCase().contains(q))).toList();
    }
    list.sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
    return list;
  }

  // =============================================================
  //  HANDLERS
  // =============================================================
  MockResponse _login(_Req r) {
    r.require(['email', 'password', 'role']);
    final role = r.str('role');
    if (!['student', 'company', 'coordinator'].contains(role)) throw _HttpError(422, 'Invalid role');
    final email = r.str('email').toLowerCase();
    final row = _table(role).where((u) => (u['email'] as String).toLowerCase() == email).firstOrNull;
    if (row == null || row['password'] != r.str('password')) {
      throw _HttpError(401, 'Incorrect email or password (check the selected role)');
    }
    if (row['status'] == 'blocked') throw _HttpError(403, 'This account has been blocked. Please contact ${_agency()}.');
    final token = _issueToken(role, row['id'] as int);
    return _ok({'token': token, 'user': _userJson(role, row)}, 'Logged in successfully');
  }

  void _checkNewAccount(_Req r, List<Row> table) {
    final email = r.str('email');
    if (!_emailRe.hasMatch(email)) throw _HttpError(422, 'Please enter a valid email');
    if (r.str('password').length < 6) throw _HttpError(422, 'Password must be at least 6 characters');
    if (_emailTaken(table, email)) throw _HttpError(409, 'This email is already registered');
  }

  MockResponse _registerStudent(_Req r) {
    r.require(['full_name', 'email', 'password', 'phone', 'institution', 'department', 'level']);
    _checkNewAccount(r, students);
    final level = _int(r.body['level'], 'level', min: 1, max: 6);
    double? gpa;
    if (r.str('gpa').isNotEmpty) {
      gpa = double.tryParse(r.str('gpa'));
      if (gpa == null || gpa < 0 || gpa > 4) throw _HttpError(422, 'GPA must be between 0 and 4');
    }
    final row = <String, dynamic>{
      'id': _nextId(students),
      'full_name': r.str('full_name'),
      'email': r.str('email').toLowerCase(),
      'phone': r.str('phone'),
      'password': r.str('password'),
      'gender': r.strOrNull('gender'),
      'institution': r.str('institution'),
      'faculty': r.strOrNull('faculty'),
      'department': r.str('department'),
      'level': level,
      'gpa': gpa,
      'skills': r.strOrNull('skills'),
      'bio': r.strOrNull('bio'),
      'cv_file': null,
      'photo': null,
      'status': 'pending',
      'created_at': ts(_now),
    };
    students.add(row);
    _openApproval('student', row['id'] as int);
    _notify('student', row['id'] as int, 'Welcome, ${row['full_name']}!',
        'Your account will be verified by ${_agency()}. In the meantime, complete your profile.', 'account', row['id'] as int);
    _notifyCoordinators('New student', '${row['full_name']} (${row['institution']}) registered and is awaiting verification', 'account',
        row['id'] as int);
    final token = _issueToken('student', row['id'] as int);
    return _created({'token': token, 'user': _userJson('student', row)},
        'Registration successful. Your account is awaiting verification.');
  }

  MockResponse _registerCompany(_Req r) {
    r.require(['company_name', 'contact_person', 'email', 'password', 'phone', 'industry', 'address']);
    _checkNewAccount(r, companies);
    final row = <String, dynamic>{
      'id': _nextId(companies),
      'company_name': r.str('company_name'),
      'contact_person': r.str('contact_person'),
      'email': r.str('email').toLowerCase(),
      'phone': r.str('phone'),
      'password': r.str('password'),
      'industry': r.str('industry'),
      'address': r.str('address'),
      'website': r.strOrNull('website'),
      'description': r.strOrNull('description'),
      'logo': null,
      'status': 'pending',
      'created_at': ts(_now),
    };
    companies.add(row);
    _openApproval('company', row['id'] as int);
    _notify('company', row['id'] as int, 'Welcome, ${row['company_name']}!',
        'Your company will be approved by ${_agency()}. After that you can post internships.', 'account', row['id'] as int);
    _notifyCoordinators('New company', '${row['company_name']} registered and is awaiting approval', 'account', row['id'] as int);
    final token = _issueToken('company', row['id'] as int);
    return _created({'token': token, 'user': _userJson('company', row)},
        'Registration successful. Your company is awaiting approval.');
  }

  MockResponse _updateProfile(_Req r) {
    final c = r.auth();
    final row = c.row;
    void set(String k) {
      if (r.body.containsKey(k)) row[k] = r.strOrNull(k);
    }

    switch (c.type) {
      case 'student':
        if (r.body.containsKey('full_name') && r.str('full_name').isEmpty) throw _HttpError(422, 'Name is required');
        for (final k in ['full_name', 'phone', 'gender', 'institution', 'faculty', 'department', 'skills', 'bio', 'address']) {
          set(k);
        }
        if (r.body.containsKey('level') && r.str('level').isNotEmpty) row['level'] = _int(r.body['level'], 'level', min: 1, max: 6);
        if (r.body.containsKey('date_of_birth')) {
          row['date_of_birth'] = r.str('date_of_birth').isEmpty ? null : _validDate(r.str('date_of_birth'), 'date_of_birth');
        }
        if (r.body.containsKey('gpa')) {
          if (r.str('gpa').isEmpty) {
            row['gpa'] = null;
          } else {
            final g = double.tryParse(r.str('gpa'));
            if (g == null || g < 0 || g > 4) throw _HttpError(422, 'GPA must be between 0 and 4');
            row['gpa'] = g;
          }
        }
      case 'company':
        if (r.body.containsKey('company_name') && r.str('company_name').isEmpty) {
          throw _HttpError(422, 'Company name is required');
        }
        for (final k in ['company_name', 'contact_person', 'phone', 'industry', 'address', 'website', 'description']) {
          set(k);
        }
      default:
        if (r.body.containsKey('full_name') && r.str('full_name').isEmpty) throw _HttpError(422, 'Name is required');
        if (r.str('bio').length > 1000) throw _HttpError(422, 'Bio must be at most 1000 characters');
        for (final k in ['full_name', 'phone', 'position', 'bio']) {
          set(k);
        }
    }
    return _ok(_userJson(c.type, row), 'Profile updated');
  }

  // ---------------- forgot password (6-digit code, SPEC §4 "Password reset") ----------------
  static const _forgotAnswer = 'If this email is registered, a code has been sent';
  static const _resetExpired = 'This reset session has expired. Please ask for a new code.';

  (String, Row?) _resetAccount(_Req r) {
    final role = r.str('role');
    if (!['student', 'company', 'coordinator'].contains(role)) throw _HttpError(422, 'Invalid role');
    final email = r.str('email').toLowerCase();
    if (!_emailRe.hasMatch(email)) throw _HttpError(422, 'Please enter a valid email');
    return (role, _table(role).where((u) => (u['email'] as String).toLowerCase() == email).firstOrNull);
  }

  MockResponse _forgotPassword(_Req r) {
    r.require(['email', 'role']);
    lastResetCode = null;
    final (role, row) = _resetAccount(r);
    // unknown or blocked account: the same answer, nothing sent
    if (row == null || row['status'] == 'blocked') return _ok(null, _forgotAnswer);
    final key = '$role:${row['id']}';
    final st = _resets[key];
    // max 1 code per 60 s
    if (st != null && st.expires.difference(_now) > const Duration(minutes: 9)) return _ok(null, _forgotAnswer);
    final code = _rnd.nextInt(1000000).toString().padLeft(6, '0');
    _resets[key] = _ResetState(code, _now.add(const Duration(minutes: 10)));
    lastResetCode = code;
    return _ok(null, _forgotAnswer);
  }

  MockResponse _verifyResetCode(_Req r) {
    r.require(['email', 'role', 'code']);
    final (role, row) = _resetAccount(r);
    final code = r.str('code').replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{6}$').hasMatch(code)) throw _HttpError(422, 'Enter the 6-digit code');
    final key = row == null ? '' : '$role:${row['id']}';
    final st = _resets[key];
    if (row == null || row['status'] == 'blocked' || st == null || st.code == null) {
      throw _HttpError(422, 'This code is not valid. Please ask for a new code.');
    }
    if (!st.expires.isAfter(_now)) {
      _resets.remove(key);
      throw _HttpError(422, 'This code has expired. Please ask for a new code.');
    }
    if (st.code != code) {
      st.attempts++;
      if (st.attempts >= 5) {
        _resets.remove(key);
        throw _HttpError(422, 'Too many wrong tries. This code was cancelled, please ask for a new code.');
      }
      final left = 5 - st.attempts;
      throw _HttpError(422, 'Wrong code. $left ${left == 1 ? 'try' : 'tries'} left.');
    }
    // the code is used up; the reset token works once, for 10 minutes
    final token = 'reset.$key.${_now.millisecondsSinceEpoch}.${++_tokenSeq}';
    _resets[key] = _ResetState(null, _now.add(const Duration(minutes: 10)))..token = token;
    _resetTokens[token] = key;
    return _ok({'reset_token': token, 'expires_in': 600}, 'Code confirmed. Choose a new password.');
  }

  MockResponse _resetPassword(_Req r) {
    r.require(['reset_token', 'new_password']);
    final token = r.str('reset_token');
    final key = _resetTokens[token];
    final st = key == null ? null : _resets[key];
    if (key == null || st == null || st.token != token || !st.expires.isAfter(_now)) throw _HttpError(422, _resetExpired);
    final parts = key.split(':');
    final row = _find(_table(parts[0]), int.parse(parts[1]));
    if (row == null || row['status'] == 'blocked') throw _HttpError(422, _resetExpired);
    if (r.str('new_password').length < 6) throw _HttpError(422, 'Password must be at least 6 characters');
    row['password'] = r.str('new_password');
    _resets.remove(key);
    _resetTokens.removeWhere((_, v) => v == key);
    return _ok({'email': row['email'], 'role': parts[0]}, 'Password changed. You can now sign in.');
  }

  MockResponse _changePassword(_Req r) {
    final c = r.auth();
    r.require(['current_password', 'new_password']);
    if (c.row['password'] != r.str('current_password')) throw _HttpError(422, 'Current password is incorrect');
    if (r.str('new_password').length < 6) throw _HttpError(422, 'New password must be at least 6 characters');
    if (r.str('new_password') == r.str('current_password')) throw _HttpError(422, 'New password must be different from the current one');
    c.row['password'] = r.str('new_password');
    return _ok(null, 'Password changed');
  }

  MockResponse _dashboard(_Req r) {
    final c = r.auth();
    final unread = notifications.where((n) => n['user_type'] == c.type && n['user_id'] == c.id && n['is_read'] == 0).length;
    switch (c.type) {
      case 'student':
        final apps = applications.where((a) => a['student_id'] == c.id).toList();
        final current = placements
            .where((p) => p['student_id'] == c.id && (p['status'] == 'ongoing' || p['status'] == 'pending_approval'))
            .firstOrNull;
        return _ok({
          'applications': apps.length,
          'open_applications': apps.where((a) => ['pending', 'shortlisted', 'interview'].contains(a['status'])).length,
          'interviews': apps.where((a) => a['status'] == 'interview').length,
          'saved': saved.where((s) => s['student_id'] == c.id).length,
          'placement_status': current?['status'],
          'placement_id': current?['id'],
          'progress_percent': current == null ? 0 : _placementJson(current)['progress_percent'],
          'profile_completion': _completion(c.row),
          'unread_notifications': unread,
        });
      case 'company':
        final mine = internships.where((i) => i['company_id'] == c.id).toList();
        final ids = mine.map((i) => i['id']).toSet();
        final apps = applications.where((a) => ids.contains(a['internship_id'])).toList();
        final pls = placements.where((p) => p['company_id'] == c.id).toList();
        final plIds = pls.map((p) => p['id']).toSet();
        return _ok({
          'vacancies': mine.length,
          'open_vacancies': mine.where((i) => i['status'] == 'open' && !_expired(i)).length,
          'applicants': apps.where((a) => a['status'] != 'withdrawn').length,
          'new_applicants': apps.where((a) => a['status'] == 'pending').length,
          'interviews': apps.where((a) => a['status'] == 'interview').length,
          'interns': pls.where((p) => p['status'] == 'ongoing').length,
          'pending_placements': pls.where((p) => p['status'] == 'pending_approval').length,
          'pending_reports': reports.where((x) => plIds.contains(x['placement_id']) && x['status'] == 'submitted').length,
          'applicants_per_vacancy': [
            for (final i in mine)
              {
                'internship_id': i['id'],
                'title': i['title'],
                'count': apps.where((a) => a['internship_id'] == i['id'] && a['status'] != 'withdrawn').length,
              }
          ],
          'unread_notifications': unread,
        });
      default:
        final pjs = placements.map((p) => _placementJson(p)).toList();
        return _ok({
          'students': students.length,
          'pending_students': students.where((s) => s['status'] == 'pending').length,
          'companies': companies.length,
          'pending_companies': companies.where((x) => x['status'] == 'pending').length,
          'open_internships': internships.where((i) => i['status'] == 'open' && !_expired(i)).length,
          'pending_placements': placements.where((p) => p['status'] == 'pending_approval').length,
          'pending_approvals': approvals.where((a) => a['status'] == 'pending').length,
          'ongoing_placements': placements.where((p) => p['status'] == 'ongoing').length,
          'completed_placements': placements.where((p) => p['status'] == 'completed').length,
          'inactive_placements': pjs.where((p) => p['inactive'] == true).length,
          'certificates_issued': placements.where((p) => p['certificate_no'] != null).length,
          'pending_reports': reports.where((x) => x['status'] == 'submitted').length,
          'posts': posts.length,
          'certificates_ready': placements
              .where((p) =>
                  p['status'] == 'completed' && p['certificate_no'] == null && evaluations.any((e) => e['placement_id'] == p['id']))
              .length,
          'unread_notifications': unread,
        });
    }
  }

  MockResponse _listInternships(_Req r) {
    final c = r.auth();
    var list = internships.where((i) => i['status'] == 'open' && !_expired(i)).toList();
    final q = (r.query['q'] ?? '').toLowerCase().trim();
    if (q.isNotEmpty) {
      list = list.where((i) {
        final co = _find(companies, i['company_id'] as int) ?? {};
        final cat = _find(categories, i['category_id'] as int) ?? {};
        return [i['title'], i['description'], i['location'], co['company_name'], cat['name']]
            .any((v) => '${v ?? ''}'.toLowerCase().contains(q));
      }).toList();
    }
    final cid = int.tryParse(r.query['category_id'] ?? '');
    if (cid != null) list = list.where((i) => i['category_id'] == cid).toList();
    final wt = r.query['work_type'] ?? '';
    if (wt.isNotEmpty) list = list.where((i) => i['work_type'] == wt).toList();
    final loc = (r.query['location'] ?? '').toLowerCase();
    if (loc.isNotEmpty) list = list.where((i) => '${i['location']}'.toLowerCase().contains(loc)).toList();
    if (r.query['featured'] == '1') list = list.where((i) => i['is_featured'] == 1).toList();
    if (r.query['sort'] == 'deadline') {
      list.sort((a, b) => '${a['deadline']}'.compareTo('${b['deadline']}'));
    } else {
      list.sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
    }
    return _ok(list.map((i) => _internshipJson(i, caller: c)).toList());
  }

  void _fillInternship(_Req r, Row row, {required bool creating}) {
    if (creating) {
      r.require(['title', 'category_id', 'description', 'location', 'work_type', 'slots', 'duration_weeks', 'deadline']);
    }
    void text(String k) {
      if (r.body.containsKey(k)) {
        if (['title', 'description', 'location'].contains(k) && r.str(k).isEmpty) throw _HttpError(422, '$k is required');
        row[k] = r.strOrNull(k);
      }
    }

    for (final k in ['title', 'description', 'requirements', 'location']) {
      text(k);
    }
    if (r.body.containsKey('category_id')) {
      final cid = _int(r.body['category_id'], 'category_id');
      final cat = _find(categories, cid);
      if (cat == null || cat['is_active'] != 1) throw _HttpError(422, 'Category not found');
      row['category_id'] = cid;
    }
    if (r.body.containsKey('work_type')) {
      if (!['onsite', 'remote', 'hybrid'].contains(r.str('work_type'))) throw _HttpError(422, 'Invalid work_type');
      row['work_type'] = r.str('work_type');
    }
    if (r.body.containsKey('slots')) row['slots'] = _int(r.body['slots'], 'slots', min: 1, max: 100);
    if (r.body.containsKey('duration_weeks')) row['duration_weeks'] = _int(r.body['duration_weeks'], 'duration_weeks', min: 1, max: 52);
    if (r.body.containsKey('deadline')) {
      final d = _validDate(r.str('deadline'), 'deadline');
      if (DateTime.parse(d).isBefore(_today)) throw _HttpError(422, 'Deadline cannot be in the past');
      row['deadline'] = d;
    }
    if (r.body.containsKey('start_date')) {
      row['start_date'] = r.str('start_date').isEmpty ? null : _validDate(r.str('start_date'), 'start_date');
    }
    final start = _parse(row['start_date']);
    final dl = _parse(row['deadline']);
    if (start != null && dl != null && start.isBefore(dl)) {
      throw _HttpError(422, 'Start date must be after the deadline');
    }
  }

  MockResponse _apply(_Req r) {
    final c = r.auth(['student']);
    final i = _get(internships, r.id, 'Internship');
    if (c.row['status'] != 'verified') {
      throw _HttpError(403, 'Your account is not verified yet. Please wait for verification by ${_agency()}.');
    }
    if (i['status'] != 'open') throw _HttpError(409, 'This internship is closed');
    if (_expired(i)) throw _HttpError(409, 'The application deadline has passed');
    final hasPlacement = placements.any(
        (p) => p['student_id'] == c.id && (p['status'] == 'pending_approval' || p['status'] == 'ongoing'));
    if (hasPlacement) throw _HttpError(409, 'You already have an ongoing placement or one pending approval');
    final existing = applications.where((a) => a['student_id'] == c.id && a['internship_id'] == i['id']).firstOrNull;
    if (existing != null && existing['status'] != 'withdrawn') {
      throw _HttpError(409, 'You have already applied for this internship');
    }
    final letter = r.str('cover_letter');
    if (letter.length < 30) throw _HttpError(422, 'Cover letter must be at least 30 characters');
    final attachCv = r.body['attach_cv'] == true || '${r.body['attach_cv']}' == '1';
    if (attachCv && (c.row['cv_file'] == null || '${c.row['cv_file']}'.isEmpty)) {
      throw _HttpError(422, 'You have no CV. Please upload your CV first.');
    }
    final Row a;
    if (existing != null) {
      // UNIQUE(student_id, internship_id): re-apply re-opens the withdrawn row
      a = existing
        ..['cover_letter'] = letter
        ..['attach_cv'] = attachCv ? 1 : 0
        ..['status'] = 'pending'
        ..['interview_date'] = null
        ..['interview_location'] = null
        ..['interview_note'] = null
        ..['company_note'] = null
        ..['applied_at'] = ts(_now)
        ..['updated_at'] = ts(_now);
    } else {
      a = {
        'id': _nextId(applications),
        'student_id': c.id,
        'internship_id': i['id'],
        'cover_letter': letter,
        'attach_cv': attachCv ? 1 : 0,
        'status': 'pending',
        'interview_date': null,
        'interview_location': null,
        'interview_note': null,
        'company_note': null,
        'applied_at': ts(_now),
        'updated_at': ts(_now),
      };
      applications.add(a);
    }
    _notify('company', i['company_id'] as int, 'New application', '${c.row['full_name']} applied for "${i['title']}"', 'application', a['id'] as int);
    _notify('student', c.id, 'Application submitted', 'You applied for "${i['title']}". The company will review it.', 'application',
        a['id'] as int);
    return _created(_applicationJson(a), 'Your application was submitted successfully');
  }

  MockResponse _applicationStatus(_Req r) {
    final c = r.auth(['company']);
    _requireApprovedCompany(c);
    final a = _get(applications, r.id, 'Application');
    final i = _ownInternship(c, a['internship_id'] as int);
    final from = a['status'] as String;
    final to = r.str('status');
    const allowed = {
      'pending': ['shortlisted', 'rejected'],
      'shortlisted': ['interview', 'selected', 'rejected'],
      'interview': ['interview', 'selected', 'rejected'],
    };
    if (!(allowed[from] ?? const []).contains(to)) {
      throw _HttpError(409, 'Application status cannot change from "$from" to "$to"');
    }
    if (to == 'interview') {
      r.require(['interview_date', 'interview_location']);
      final d = DateTime.tryParse(r.str('interview_date'));
      if (d == null) throw _HttpError(422, 'Invalid interview_date (YYYY-MM-DD HH:MM:SS)');
      if (d.isBefore(_now)) throw _HttpError(422, 'Interview date must be in the future');
      a['interview_date'] = ts(d);
      a['interview_location'] = r.str('interview_location');
      a['interview_note'] = r.strOrNull('interview_note');
    }
    if (to == 'selected') {
      if (_takenSlots(i['id'] as int, includePending: true) >= (i['slots'] as int)) {
        throw _HttpError(409, 'All slots for this internship are filled');
      }
      final busy = placements.any((p) =>
          p['student_id'] == a['student_id'] && (p['status'] == 'pending_approval' || p['status'] == 'ongoing'));
      if (busy) throw _HttpError(409, 'This student already has an ongoing or pending placement');
    }
    if (r.body.containsKey('company_note')) a['company_note'] = r.strOrNull('company_note');
    a['status'] = to;
    a['updated_at'] = ts(_now);

    final sid = a['student_id'] as int;
    final title = i['title'];
    switch (to) {
      case 'shortlisted':
        _notify('student', sid, 'You have been shortlisted', 'Your application for "$title" has been shortlisted.', 'application', a['id'] as int);
      case 'interview':
        _notify('student', sid, 'Interview scheduled',
            '"$title": ${a['interview_date']} — ${a['interview_location']}', 'application', a['id'] as int);
      case 'rejected':
        _notify('student', sid, 'Application not accepted', 'Unfortunately, your application for "$title" was not accepted.', 'application', a['id'] as int);
      case 'selected':
        final start = _parse(i['start_date']);
        final s = (start == null || start.isBefore(_today)) ? _today : start;
        final e = s.add(Duration(days: 7 * (i['duration_weeks'] as int)));
        final p = {
          'id': _nextId(placements),
          'application_id': a['id'],
          'student_id': sid,
          'internship_id': i['id'],
          'company_id': c.id,
          'coordinator_id': null,
          'workplace_supervisor': null,
          'start_date': date(s),
          'end_date': date(e),
          'status': 'pending_approval',
          'coordinator_note': null,
          'certificate_no': null,
          'certificate_date': null,
          'created_at': ts(_now),
        };
        placements.add(p);
        _openApproval('placement', p['id'] as int);
        _notify('student', sid, 'You have been selected!', 'The company selected you for "$title". ${_agency()} will now review the placement.', 'placement', p['id'] as int);
        final sname = _find(students, sid)?['full_name'];
        _notifyCoordinators('Placement pending approval', '${c.row['company_name']} selected $sname — "$title"', 'placement', p['id'] as int);
    }
    final msg = switch (to) {
      'shortlisted' => 'Applicant shortlisted',
      'interview' => 'Interview scheduled',
      'selected' => 'Applicant selected — placement is awaiting coordinator approval',
      _ => 'Application rejected',
    };
    return _ok(_applicationJson(a), msg);
  }

  void _validateReport(_Req r, {required bool creating}) {
    if (creating) r.require(['week_no', 'report_date', 'tasks', 'hours']);
    if (r.body.containsKey('tasks') && r.str('tasks').length < 20) {
      throw _HttpError(422, 'Tasks must be at least 20 characters');
    }
    if (r.body.containsKey('hours')) _int(r.body['hours'], 'hours', min: 1, max: 80);
    if (r.body.containsKey('report_date')) _validDate(r.str('report_date'), 'report_date');
  }

  MockResponse _addReport(_Req r) {
    final c = r.auth(['student']);
    final p = _placementFor(c, r.id);
    if (p['status'] != 'ongoing') throw _HttpError(409, 'Reports can only be submitted for an ongoing placement');
    _validateReport(r, creating: true);
    final weeks = (_find(internships, p['internship_id'] as int)?['duration_weeks'] ?? 52) as int;
    final week = _int(r.body['week_no'], 'week_no', min: 1, max: weeks);
    if (reports.any((x) => x['placement_id'] == p['id'] && x['week_no'] == week)) {
      throw _HttpError(409, 'A report for Week $week has already been submitted');
    }
    final row = {
      'id': _nextId(reports),
      'placement_id': p['id'],
      'week_no': week,
      'report_date': _validDate(r.str('report_date'), 'report_date'),
      'tasks': r.str('tasks'),
      'skills_learned': r.strOrNull('skills_learned'),
      'challenges': r.strOrNull('challenges'),
      'hours': _int(r.body['hours'], 'hours', min: 1, max: 80),
      'status': 'submitted',
      'company_comment': null,
      'coordinator_comment': null,
      'created_at': ts(_now),
    };
    reports.add(row);
    _notify('company', p['company_id'] as int, 'New progress report', '${c.row['full_name']} submitted Week $week', 'progress', p['id'] as int);
    return _created(_reportJson(row), 'Week $week report submitted');
  }

  MockResponse _editReport(_Req r) {
    final c = r.auth(['student']);
    final rep = _get(reports, r.id, 'Report');
    final p = _placementFor(c, rep['placement_id'] as int);
    if (rep['status'] == 'approved') throw _HttpError(409, 'An approved report cannot be edited');
    if (p['status'] != 'ongoing') throw _HttpError(409, 'This placement is not ongoing');
    _validateReport(r, creating: false);
    if (r.body.containsKey('week_no')) {
      final weeks = (_find(internships, p['internship_id'] as int)?['duration_weeks'] ?? 52) as int;
      final w = _int(r.body['week_no'], 'week_no', min: 1, max: weeks);
      if (reports.any((x) => x['placement_id'] == p['id'] && x['week_no'] == w && x['id'] != rep['id'])) {
        throw _HttpError(409, 'A report for Week $w has already been submitted');
      }
      rep['week_no'] = w;
    }
    if (r.body.containsKey('report_date')) rep['report_date'] = _validDate(r.str('report_date'), 'report_date');
    for (final k in ['tasks', 'skills_learned', 'challenges']) {
      if (r.body.containsKey(k)) rep[k] = r.strOrNull(k);
    }
    if (r.body.containsKey('hours')) rep['hours'] = _int(r.body['hours'], 'hours', min: 1, max: 80);
    final wasRevision = rep['status'] == 'needs_revision';
    rep['status'] = 'submitted'; // needs_revision → submitted
    if (wasRevision) {
      _notify('company', p['company_id'] as int, 'Report revised', '${c.row['full_name']} resubmitted Week ${rep['week_no']}', 'progress', p['id'] as int);
    }
    return _ok(_reportJson(rep), 'Report updated');
  }

  MockResponse _evaluate(_Req r) {
    final c = r.auth(['company']);
    final p = _placementFor(c, r.id);
    if (!['ongoing', 'completed'].contains(p['status'])) {
      throw _HttpError(409, 'Evaluation is only allowed for an ongoing or completed placement');
    }
    const keys = ['punctuality', 'teamwork', 'technical_skills', 'communication', 'attitude'];
    r.require([...keys, 'recommendation']);
    final scores = {for (final k in keys) k: _int(r.body[k], k, min: 1, max: 5)};
    final rec = r.str('recommendation');
    if (!['highly_recommended', 'recommended', 'not_recommended'].contains(rec)) throw _HttpError(422, 'Invalid recommendation');
    final sum = scores.values.reduce((a, b) => a + b);
    final overall = double.parse((sum / keys.length / 5 * 100).toStringAsFixed(2));
    var ev = evaluations.where((e) => e['placement_id'] == p['id']).firstOrNull;
    final isNew = ev == null;
    ev ??= {'id': _nextId(evaluations), 'placement_id': p['id'], 'created_at': ts(_now)};
    ev
      ..addAll(scores)
      ..['overall_score'] = overall
      ..['recommendation'] = rec
      ..['comments'] = r.strOrNull('comments');
    if (isNew) evaluations.add(ev);
    _notify('student', p['student_id'] as int, 'New evaluation', 'The company evaluated you: $overall%', 'evaluation', p['id'] as int);
    if (p['status'] == 'completed' && p['certificate_no'] == null) {
      final sname = _find(students, p['student_id'] as int)?['full_name'] ?? '';
      _notifyCoordinators('Certificate ready to issue', '$sname has been evaluated ($overall%) and the placement is completed.', 'evaluation', p['id'] as int);
    }
    return _ok(Map<String, dynamic>.from(ev), isNew ? 'Evaluation saved' : 'Evaluation updated');
  }

  MockResponse _certificate(_Req r) {
    r.auth(['coordinator']);
    final p = _get(placements, r.id, 'Placement');
    if (p['status'] != 'completed') throw _HttpError(409, 'A certificate can only be issued for a completed placement');
    if (!evaluations.any((e) => e['placement_id'] == p['id'])) {
      throw _HttpError(409, 'The company has not evaluated the student yet');
    }
    if (p['certificate_no'] != null) throw _HttpError(409, 'Certificate already issued');
    final year = _now.year;
    final n = placements.where((x) => '${x['certificate_no'] ?? ''}'.startsWith('ITP-$year-')).length + 1;
    p['certificate_no'] = 'ITP-$year-${n.toString().padLeft(4, '0')}';
    p['certificate_date'] = date(_today);
    _notify('student', p['student_id'] as int, 'Your certificate is ready!',
        'Certificate ${p['certificate_no']} has been issued. Download it from "My Internship".', 'evaluation', p['id'] as int);
    return _ok(_placementJson(p), 'Certificate ${p['certificate_no']} issued');
  }

  MockResponse _reportsSummary(_Req r) {
    r.auth(['coordinator']);
    final active = placements.where((p) => p['status'] != 'rejected').toList();
    final byCategory = [
      for (final cat in categories)
        {
          'category_id': cat['id'],
          'name': cat['name'],
          'color': cat['color'],
          'icon': cat['icon'],
          'count': active.where((p) => _find(internships, p['internship_id'] as int)?['category_id'] == cat['id']).length,
        }
    ];
    final byCompany = [
      for (final co in companies)
        {
          'company_id': co['id'],
          'company_name': co['company_name'],
          'count': active.where((p) => p['company_id'] == co['id']).length,
        }
    ]..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));
    final byStatus = {
      for (final s in ['pending_approval', 'ongoing', 'completed', 'terminated', 'rejected'])
        s: placements.where((p) => p['status'] == s).length,
    };
    final monthly = <Row>[];
    for (var k = 5; k >= 0; k--) {
      final m = DateTime(_now.year, _now.month - k, 1);
      final key = DateFormat('yyyy-MM').format(m);
      monthly.add({
        'month': key,
        'label': DateFormat('MMM').format(m),
        'placements': placements.where((p) => '${p['created_at']}'.startsWith(key)).length,
        'applications': applications.where((a) => '${a['applied_at']}'.startsWith(key)).length,
      });
    }
    return _ok({
      'totals': {
        'students': students.length,
        'companies': companies.length,
        'internships': internships.length,
        'applications': applications.length,
        'placements': placements.length,
        'certificates': placements.where((p) => p['certificate_no'] != null).length,
      },
      'by_category': byCategory,
      'by_company': byCompany,
      'by_status': byStatus,
      'monthly': monthly,
    });
  }
}

/// In-memory password-reset state of one account (mock of the reset_* columns).
class _ResetState {
  _ResetState(this.code, this.expires);

  /// The 6-digit code, or null once it was confirmed (then [token] is the one-time reset token).
  final String? code;
  final DateTime expires;
  int attempts = 0;
  String? token;
}
