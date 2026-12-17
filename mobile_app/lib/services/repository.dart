import '../models/models.dart';
import 'api_service.dart';

/// Typed wrappers for EVERY endpoint of docs/SPEC.md section 5.
/// Methods that change data return the server message (for snackbars).
class Repo {
  Repo._();
  static final _api = ApiService.instance;

  static List<Map<String, dynamic>> _list(dynamic body) =>
      ((body['data'] as List?) ?? []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

  static Map<String, dynamic> _map(dynamic body) => ((body['data'] as Map?) ?? {}).cast<String, dynamic>();

  static List<Map<String, dynamic>> _l(dynamic v) =>
      v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : [];

  static String _msg(dynamic body) => (body['message'] ?? 'OK').toString();

  // =============================================================
  //  Auth & profile  (login/register/logout/me live in AuthProvider)
  // =============================================================
  static Future<Map<String, dynamic>> login(String email, String password, String role) async =>
      _map(await _api.post('/auth/login', {'email': email, 'password': password, 'role': role}));

  static Future<dynamic> registerStudent(Map<String, dynamic> data) => _api.post('/auth/register/student', data);
  static Future<dynamic> registerCompany(Map<String, dynamic> data) => _api.post('/auth/register/company', data);
  static Future<void> logout() => _api.post('/auth/logout');
  static Future<AppUser> me() async => AppUser.fromJson(_map(await _api.get('/auth/me')));

  static Future<(AppUser, String)> updateProfile(Map<String, dynamic> data) async {
    final res = await _api.put('/profile', data);
    return (AppUser.fromJson(_map(res)), _msg(res));
  }

  // ---------------- forgot password (6-digit e-mail code; no login token needed) ----------------
  /// POST /auth/forgot — always the same message, registered or not.
  /// Waits up to 30 s: the server sends the e-mail (Gmail SMTP, 15 s timeouts) before it answers.
  static Future<String> forgotPassword(String email, String role) async =>
      _msg(await _api.post('/auth/forgot', {'email': email, 'role': role}, const Duration(seconds: 30)));

  /// POST /auth/verify-code → the short-lived reset token (10 minutes, purpose "reset").
  static Future<String> verifyResetCode(String email, String role, String code) async =>
      _map(await _api.post('/auth/verify-code', {'email': email, 'role': role, 'code': code}))['reset_token'].toString();

  /// POST /auth/reset → success message.
  static Future<String> resetPassword(String resetToken, String newPassword) async =>
      _msg(await _api.post('/auth/reset', {'reset_token': resetToken, 'new_password': newPassword}));

  static Future<String> changePassword(String current, String next) async =>
      _msg(await _api.put('/profile/password', {'current_password': current, 'new_password': next}));

  static Future<(AppUser, String)> _user(Future<dynamic> call) async {
    final res = await call;
    return (AppUser.fromJson(_map(res)), _msg(res));
  }

  // ---------------- uploads (multipart field `file`; demo mode stores the local path) ----------------
  /// Profile picture (company: logo). jpg/png/webp, max 5 MB.
  static Future<(AppUser, String)> uploadPhoto(String path) => _user(_api.upload('/profile/photo', path));
  static Future<(AppUser, String)> deletePhoto() => _user(_api.delete('/profile/photo'));

  /// Facebook-style cover photo (any role).
  static Future<(AppUser, String)> uploadCover(String path) => _user(_api.upload('/profile/cover', path));
  static Future<(AppUser, String)> deleteCover() => _user(_api.delete('/profile/cover'));

  /// Student CV (PDF, max 10 MB).
  static Future<(AppUser, String)> uploadCv(String path) => _user(_api.upload('/student/cv', path));

  static Future<(Internship, String)> uploadInternshipCover(int id, String path) async {
    final res = await _api.upload('/internships/$id/cover', path);
    return (Internship.fromJson(_map(res)), _msg(res));
  }

  static Future<String> deleteInternshipCover(int id) async => _msg(await _api.delete('/internships/$id/cover'));

  static Future<String> uploadPostImage(int id, String path) async => _msg(await _api.upload('/posts/$id/image', path));
  static Future<String> deletePostImage(int id) async => _msg(await _api.delete('/posts/$id/image'));

  /// Photo or PDF attached to a weekly report (student owner; not for approved reports).
  static Future<String> uploadReportAttachment(int reportId, String path) async =>
      _msg(await _api.upload('/progress/$reportId/attachment', path));

  // ---------------- public profiles ----------------
  /// Company page with its open internships (any role).
  static Future<Company> company(int id) async => Company.fromJson(_map(await _api.get('/companies/$id')));

  /// Student profile: coordinator (any) or company (own applicants).
  static Future<Student> studentProfile(int id) async => Student.fromJson(_map(await _api.get('/coordinator/students/$id')));

  // =============================================================
  //  Dashboard / notifications
  // =============================================================
  static Future<Map<String, dynamic>> dashboard() async => _map(await _api.get('/dashboard'));

  static Future<List<AppNotification>> notifications() async =>
      _list(await _api.get('/notifications')).map(AppNotification.fromJson).toList();
  static Future<void> markRead(int id) => _api.put('/notifications/$id/read');
  static Future<String> markAllRead() async => _msg(await _api.put('/notifications/read-all'));

  /// Filtered by the caller's audience; pinned first, then newest.
  // =============================================================
  //  Posts (Facebook-style) · reactions · comments · follow
  // =============================================================
  /// Feed for the caller's audience, pinned first then newest. [coordinatorId] = one author only.
  static Future<PostPage> posts({int page = 1, int perPage = 10, int? coordinatorId}) async =>
      PostPage.fromJson(_map(await _api.get('/posts', query: {
        'page': page,
        'per_page': perPage,
        if (coordinatorId != null) 'coordinator_id': coordinatorId,
      })));

  static Future<Post> post(int id) async => Post.fromJson(_map(await _api.get('/posts/$id')));

  /// Returns the new post (its id is needed to attach an image) + message.
  static Future<(Post, String)> createPost({required String text, String? title, String audience = 'all', bool pinned = false}) async {
    final res = await _api.post('/posts', {'text': text, 'title': title ?? '', 'audience': audience, 'pinned': pinned});
    return (Post.fromJson(_map(res)), _msg(res));
  }

  static Future<(Post, String)> updatePost(int id, {String? text, String? title, String? audience, bool? pinned}) async {
    final res = await _api.put('/posts/$id', {
      if (text != null) 'text': text,
      if (title != null) 'title': title,
      if (audience != null) 'audience': audience,
      if (pinned != null) 'pinned': pinned,
    });
    return (Post.fromJson(_map(res)), _msg(res));
  }

  /// Pin / unpin (toggle).
  static Future<(Post, String)> togglePin(int id) async {
    final res = await _api.post('/posts/$id/pin');
    return (Post.fromJson(_map(res)), _msg(res));
  }

  static Future<String> deletePost(int id) async => _msg(await _api.delete('/posts/$id'));

  /// like | love | care. Same type again removes it, another type replaces it. Returns the updated post.
  static Future<(Post, String)> react(int postId, String type) async {
    final res = await _api.post('/posts/$postId/react', {'type': type});
    return (Post.fromJson(_map(res)), _msg(res));
  }

  static Future<List<PostReaction>> reactions(int postId) async =>
      _l(_map(await _api.get('/posts/$postId/reactions'))['items']).map(PostReaction.fromJson).toList();

  static Future<List<PostComment>> comments(int postId) async =>
      _list(await _api.get('/posts/$postId/comments')).map(PostComment.fromJson).toList();

  static Future<(PostComment, String)> addComment(int postId, String text) async {
    final res = await _api.post('/posts/$postId/comments', {'text': text});
    return (PostComment.fromJson(_map(res)), _msg(res));
  }

  static Future<(PostComment, String)> updateComment(int id, String text) async {
    final res = await _api.put('/comments/$id', {'text': text});
    return (PostComment.fromJson(_map(res)), _msg(res));
  }

  static Future<String> deleteComment(int id) async => _msg(await _api.delete('/comments/$id'));

  /// Public coordinator profile + first page of the posts the caller can see.
  static Future<CoordinatorPublic> coordinatorPublic(int id) async =>
      CoordinatorPublic.fromJson(_map(await _api.get('/coordinators/$id/public')));

  /// Follow / unfollow (student, company). Returns (is_following, follower_count, message).
  static Future<(bool, int, String)> toggleFollow(int coordinatorId) async {
    final res = await _api.post('/coordinators/$coordinatorId/follow');
    final d = _map(res);
    return (d['is_following'] == true, (d['follower_count'] as num?)?.toInt() ?? 0, _msg(res));
  }

  // =============================================================
  //  Categories
  // =============================================================
  static Future<List<Category>> categories() async => _list(await _api.get('/categories')).map(Category.fromJson).toList();
  static Future<String> createCategory(Map<String, dynamic> data) async => _msg(await _api.post('/categories', data));
  static Future<String> updateCategory(int id, Map<String, dynamic> data) async =>
      _msg(await _api.put('/categories/$id', data));
  static Future<String> deleteCategory(int id) async => _msg(await _api.delete('/categories/$id'));

  // =============================================================
  //  Internships
  // =============================================================
  static Future<List<Internship>> internships({
    String? q,
    int? categoryId,
    String? workType,
    String? location,
    bool featured = false,
    String sort = 'newest',
  }) async =>
      _list(await _api.get('/internships', query: {
        'q': q ?? '',
        'category_id': categoryId ?? '',
        'work_type': workType ?? '',
        'location': location ?? '',
        'featured': featured ? '1' : '',
        'sort': sort,
      }))
          .map(Internship.fromJson)
          .toList();

  static Future<Internship> internship(int id) async => Internship.fromJson(_map(await _api.get('/internships/$id')));

  static Future<List<Internship>> companyInternships() async =>
      _list(await _api.get('/company/internships')).map(Internship.fromJson).toList();
  /// Returns the new internship (its id is needed to upload the cover image) + message.
  static Future<(Internship, String)> createInternship(Map<String, dynamic> data) async {
    final res = await _api.post('/internships', data);
    return (Internship.fromJson(_map(res)), _msg(res));
  }

  /// Coordinator: every internship (incl. closed / expired), featured first.
  static Future<List<Internship>> coordinatorInternships({String? q, String? status, bool featuredOnly = false}) async =>
      _list(await _api.get('/coordinator/internships', query: {'q': q ?? '', 'status': status ?? '', 'featured': featuredOnly ? '1' : ''}))
          .map(Internship.fromJson)
          .toList();
  static Future<String> updateInternship(int id, Map<String, dynamic> data) async =>
      _msg(await _api.put('/internships/$id', data));
  static Future<String> setInternshipStatus(int id, String status) async =>
      _msg(await _api.put('/internships/$id/status', {'status': status}));
  static Future<String> deleteInternship(int id) async => _msg(await _api.delete('/internships/$id'));
  static Future<String> featureInternship(int id, bool featured) async =>
      _msg(await _api.put('/internships/$id/feature', {'is_featured': featured ? 1 : 0}));

  static Future<List<Internship>> savedInternships() async =>
      _list(await _api.get('/student/saved')).map(Internship.fromJson).toList();
  static Future<String> save(int id) async => _msg(await _api.post('/internships/$id/save'));
  static Future<String> unsave(int id) async => _msg(await _api.delete('/internships/$id/save'));

  // =============================================================
  //  Applications
  // =============================================================
  static Future<String> apply(int internshipId, {required String coverLetter, bool attachCv = false}) async =>
      _msg(await _api.post('/internships/$internshipId/apply', {'cover_letter': coverLetter, 'attach_cv': attachCv}));

  static Future<List<Application>> myApplications() async =>
      _list(await _api.get('/student/applications')).map(Application.fromJson).toList();
  static Future<String> withdraw(int id) async => _msg(await _api.put('/applications/$id/withdraw'));

  static Future<List<Application>> companyApplications({int? internshipId, String? status}) async =>
      _list(await _api.get('/company/applications', query: {'internship_id': internshipId ?? '', 'status': status ?? ''}))
          .map(Application.fromJson)
          .toList();
  static Future<Application> application(int id) async => Application.fromJson(_map(await _api.get('/applications/$id')));

  /// status: shortlisted | interview | selected | rejected
  static Future<String> setApplicationStatus(
    int id,
    String status, {
    String? interviewDate,
    String? interviewLocation,
    String? interviewNote,
    String? companyNote,
  }) async =>
      _msg(await _api.put('/applications/$id/status', {
        'status': status,
        if (interviewDate != null) 'interview_date': interviewDate,
        if (interviewLocation != null) 'interview_location': interviewLocation,
        if (interviewNote != null) 'interview_note': interviewNote,
        if (companyNote != null) 'company_note': companyNote,
      }));

  // =============================================================
  //  Placements & progress
  // =============================================================
  /// Filtered by role on the server. Coordinator extras: company_id, inactive=1 ("no report 7+ days"), q.
  static Future<List<Placement>> placements({String? status, int? companyId, bool inactiveOnly = false, String? q}) async =>
      _list(await _api.get('/placements', query: {
        'status': status ?? '',
        'company_id': companyId ?? '',
        'inactive': inactiveOnly ? '1' : '',
        'q': q ?? '',
      }))
          .map(Placement.fromJson)
          .toList();
  static Future<Placement> placement(int id) async => Placement.fromJson(_map(await _api.get('/placements/$id')));

  /// Company owner while pending/ongoing; coordinator any time. Dates as yyyy-MM-dd.
  static Future<String> updatePlacement(int id, {String? startDate, String? endDate, String? workplaceSupervisor}) async =>
      _msg(await _api.put('/placements/$id', {
        if (startDate != null) 'start_date': startDate,
        if (endDate != null) 'end_date': endDate,
        if (workplaceSupervisor != null) 'workplace_supervisor': workplaceSupervisor,
      }));

  /// Coordinator; only rejected placements.
  static Future<String> deletePlacement(int id) async => _msg(await _api.delete('/placements/$id'));

  static Future<String> approvePlacement(int id, {String? note}) async =>
      _msg(await _api.put('/placements/$id/approve', {if (note != null) 'note': note}));
  static Future<String> rejectPlacement(int id, String note) async =>
      _msg(await _api.put('/placements/$id/reject', {'note': note}));
  static Future<String> setWorkplaceSupervisor(int id, String name) async =>
      _msg(await _api.put('/placements/$id/supervisor', {'workplace_supervisor': name}));

  /// status: completed | terminated
  static Future<String> setPlacementStatus(int id, String status) async =>
      _msg(await _api.put('/placements/$id/status', {'status': status}));

  static Future<List<ProgressReport>> progressReports(int placementId) async =>
      _list(await _api.get('/placements/$placementId/progress')).map(ProgressReport.fromJson).toList();
  /// Returns the new report (its id is needed to attach a file) + message.
  static Future<(ProgressReport, String)> addProgressReport(int placementId, Map<String, dynamic> data) async {
    final res = await _api.post('/placements/$placementId/progress', data);
    return (ProgressReport.fromJson(_map(res)), _msg(res));
  }
  static Future<String> updateProgressReport(int id, Map<String, dynamic> data) async =>
      _msg(await _api.put('/progress/$id', data));

  /// status: approved | needs_revision
  static Future<String> reviewProgressReport(int id, String status, {String? comment}) async =>
      _msg(await _api.put('/progress/$id/review', {'status': status, if (comment != null) 'comment': comment}));
  static Future<String> commentProgressReport(int id, String comment) async =>
      _msg(await _api.put('/progress/$id/comment', {'comment': comment}));

  static Future<String> evaluate(int placementId, Map<String, dynamic> data) async =>
      _msg(await _api.post('/placements/$placementId/evaluate', data));
  static Future<String> issueCertificate(int placementId) async =>
      _msg(await _api.post('/placements/$placementId/certificate'));

  // =============================================================
  //  Approvals (module)
  // =============================================================
  /// Coordinator: entityType student | company | placement, status pending | approved | rejected.
  static Future<List<Approval>> approvals({String? entityType, String? status, String? q}) async =>
      _list(await _api.get('/approvals', query: {'entity_type': entityType ?? '', 'status': status ?? '', 'q': q ?? ''}))
          .map(Approval.fromJson)
          .toList();

  /// With the entity (student / company / placement) in `entity`.
  static Future<Approval> approval(int id) async => Approval.fromJson(_map(await _api.get('/approvals/$id')));

  /// status: approved | rejected (note required) | pending (reopen). Updates the entity too.
  static Future<String> decideApproval(int id, String status, {String? note}) async =>
      _msg(await _api.put('/approvals/$id', {'status': status, if (note != null && note.isNotEmpty) 'note': note}));

  /// Only approved/rejected rows (history clean-up).
  static Future<String> deleteApproval(int id) async => _msg(await _api.delete('/approvals/$id'));

  /// Student / company: own account approvals + approvals of their placements.
  static Future<List<Approval>> myApprovals() async => _list(await _api.get('/my/approvals')).map(Approval.fromJson).toList();

  // =============================================================
  //  Coordinator management & reports
  // =============================================================
  static Future<List<Student>> coordinatorStudents({String? status, String? q}) async =>
      _list(await _api.get('/coordinator/students', query: {'status': status ?? '', 'q': q ?? ''}))
          .map(Student.fromJson)
          .toList();

  /// status: verified | blocked
  static Future<String> setStudentStatus(int id, String status) async =>
      _msg(await _api.put('/coordinator/students/$id/status', {'status': status}));

  static Future<List<Company>> coordinatorCompanies({String? status, String? q}) async =>
      _list(await _api.get('/coordinator/companies', query: {'status': status ?? '', 'q': q ?? ''}))
          .map(Company.fromJson)
          .toList();

  /// status: approved | blocked
  static Future<String> setCompanyStatus(int id, String status) async =>
      _msg(await _api.put('/coordinator/companies/$id/status', {'status': status}));

  /// {totals, by_category, by_company, by_status, monthly}
  static Future<Map<String, dynamic>> reportsSummary() async => _map(await _api.get('/reports/summary'));
}
