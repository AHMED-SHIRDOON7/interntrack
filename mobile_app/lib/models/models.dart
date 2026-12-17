import '../services/server_config.dart';

// =============================================================
//  DATA MODELS  —  one class per table in docs/SPEC.md section 3
//  (+ AppUser: the logged-in account of any role).
//  JSON keys are the MySQL column names (snake_case). Extra joined
//  fields (company_name, category_color, ...) come from the API.
//  Parsers are tolerant: PHP/MySQL often returns numbers as strings.
// =============================================================

int _i(dynamic v, [int d = 0]) {
  if (v == null) return d;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? double.tryParse('$v')?.toInt() ?? d;
}

int? _in(dynamic v) => (v == null || '$v'.isEmpty) ? null : _i(v);

double _d(dynamic v, [double d = 0]) {
  if (v == null) return d;
  if (v is num) return v.toDouble();
  return double.tryParse('$v') ?? d;
}

double? _dn(dynamic v) => (v == null || '$v'.isEmpty) ? null : _d(v);
String _s(dynamic v, [String d = '']) => v == null ? d : '$v';
String? _sn(dynamic v) => (v == null || '$v'.isEmpty) ? null : '$v';
bool _b(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';

Map<String, dynamic>? _m(dynamic v) => v is Map ? v.cast<String, dynamic>() : null;
List<Map<String, dynamic>> _l(dynamic v) => v is List ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList() : [];

List<String> _skills(dynamic v) {
  if (v is List) return v.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
  return _s(v).split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
}

DateTime? parseDate(String? s) => (s == null || s.isEmpty) ? null : DateTime.tryParse(s);

/// Displayable file URL: the API's "<key>_url" (full URL), else the stored path
/// (relative "uploads/..." is resolved against the Server URL; demo mode keeps local paths).
String? _media(Map<String, dynamic> j, String key) => ServerConfig.media(_sn(j['${key}_url']), _sn(j[key]));

// -------------------------------------------------------------
//  ROLES
// -------------------------------------------------------------
class Roles {
  Roles._();
  static const student = 'student';
  static const company = 'company';
  static const coordinator = 'coordinator';
  static const all = [student, company, coordinator];
}

// -------------------------------------------------------------
//  1. coordinators
// -------------------------------------------------------------
class Coordinator {
  final int id;
  final String fullName, email, status;
  final String? phone, position, bio, photo, coverPhoto, createdAt;

  Coordinator({
    required this.id,
    required this.fullName,
    required this.email,
    this.status = 'active',
    this.phone,
    this.position,
    this.bio,
    this.photo,
    this.coverPhoto,
    this.createdAt,
  });

  factory Coordinator.fromJson(Map<String, dynamic> j) => Coordinator(
        id: _i(j['id']),
        fullName: _s(j['full_name']),
        email: _s(j['email']),
        status: _s(j['status'], 'active'),
        phone: _sn(j['phone']),
        position: _sn(j['position']),
        bio: _sn(j['bio']),
        photo: _media(j, 'photo'),
        coverPhoto: _media(j, 'cover_photo'),
        createdAt: _sn(j['created_at']),
      );
}

// -------------------------------------------------------------
//  2. students
// -------------------------------------------------------------
class Student {
  final int id;
  final String fullName, email, status;
  final String? phone, gender, institution, faculty, department, bio, cvFile, photo, createdAt;

  /// Facebook-style cover photo, full URL of the CV, extra profile columns.
  final String? coverPhoto, cvUrl, dateOfBirth, address;
  final int? level;
  final double? gpa;
  final List<String> skills;

  /// 0–100, computed by the API from the filled profile fields.
  final int profileCompletion;

  Student({
    required this.id,
    required this.fullName,
    required this.email,
    this.status = 'pending',
    this.phone,
    this.gender,
    this.institution,
    this.faculty,
    this.department,
    this.level,
    this.gpa,
    this.skills = const [],
    this.bio,
    this.cvFile,
    this.photo,
    this.createdAt,
    this.profileCompletion = 0,
    this.coverPhoto,
    this.cvUrl,
    this.dateOfBirth,
    this.address,
  });

  bool get isVerified => status == 'verified';

  factory Student.fromJson(Map<String, dynamic> j) => Student(
        id: _i(j['id']),
        fullName: _s(j['full_name']),
        email: _s(j['email']),
        status: _s(j['status'], 'pending'),
        phone: _sn(j['phone']),
        gender: _sn(j['gender']),
        institution: _sn(j['institution']),
        faculty: _sn(j['faculty']),
        department: _sn(j['department']),
        level: _in(j['level']),
        gpa: _dn(j['gpa']),
        skills: _skills(j['skills']),
        bio: _sn(j['bio']),
        cvFile: _sn(j['cv_file']),
        photo: _media(j, 'photo'),
        createdAt: _sn(j['created_at']),
        profileCompletion: _i(j['profile_completion']),
        coverPhoto: _media(j, 'cover_photo'),
        cvUrl: _media(j, 'cv_file'),
        dateOfBirth: _sn(j['date_of_birth']),
        address: _sn(j['address']),
      );
}

// -------------------------------------------------------------
//  3. companies
// -------------------------------------------------------------
class Company {
  final int id;
  final String companyName, email, status;
  final String? contactPerson, phone, industry, address, website, description, logo, coverPhoto, createdAt;
  final int openInternships;

  /// Only on GET /companies/{id}: the company's open vacancies.
  final List<Internship> internships;

  Company({
    required this.id,
    required this.companyName,
    required this.email,
    this.status = 'pending',
    this.contactPerson,
    this.phone,
    this.industry,
    this.address,
    this.website,
    this.description,
    this.logo,
    this.coverPhoto,
    this.createdAt,
    this.openInternships = 0,
    this.internships = const [],
  });

  bool get isApproved => status == 'approved';

  factory Company.fromJson(Map<String, dynamic> j) => Company(
        id: _i(j['id']),
        companyName: _s(j['company_name']),
        email: _s(j['email']),
        status: _s(j['status'], 'pending'),
        contactPerson: _sn(j['contact_person']),
        phone: _sn(j['phone']),
        industry: _sn(j['industry']),
        address: _sn(j['address']),
        website: _sn(j['website']),
        description: _sn(j['description']),
        logo: _media(j, 'logo'),
        coverPhoto: _media(j, 'cover_photo'),
        createdAt: _sn(j['created_at']),
        openInternships: _i(j['open_internships']),
        internships: _l(j['internships']).map(Internship.fromJson).toList(),
      );
}

// -------------------------------------------------------------
//  4. categories
// -------------------------------------------------------------
class Category {
  final int id;
  final String name;

  /// Material icon key, e.g. "computer" (see utils/category_style.dart)
  final String icon;

  /// Hex colour, e.g. "#6366F1"
  final String color;
  final bool isActive;
  final int openInternships;

  Category({
    required this.id,
    required this.name,
    this.icon = 'work',
    this.color = '#1565C0',
    this.isActive = true,
    this.openInternships = 0,
  });

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: _i(j['id']),
        name: _s(j['name']),
        icon: _s(j['icon'], 'work'),
        color: _s(j['color'], '#1565C0'),
        isActive: j['is_active'] == null ? true : _b(j['is_active']),
        openInternships: _i(j['open_internships']),
      );
}

// -------------------------------------------------------------
//  5. internships
// -------------------------------------------------------------
class Internship {
  final int id, companyId, categoryId, slots, durationWeeks;
  final String title, description, location, workType, status;
  final String? requirements, startDate, deadline, createdAt, coverImage;
  final bool isFeatured;

  // joined
  final String companyName;
  final String? companyLogo, companyIndustry;
  final String categoryName, categoryIcon, categoryColor;
  final int applicants, remainingSlots;
  final bool isSaved;
  final String? myApplicationStatus;
  final int? myApplicationId;
  final Company? company;

  Internship({
    required this.id,
    required this.companyId,
    required this.categoryId,
    required this.title,
    this.description = '',
    this.requirements,
    this.location = '',
    this.workType = 'onsite',
    this.slots = 1,
    this.durationWeeks = 8,
    this.startDate,
    this.deadline,
    this.isFeatured = false,
    this.status = 'open',
    this.createdAt,
    this.coverImage,
    this.companyName = '',
    this.companyLogo,
    this.companyIndustry,
    this.categoryName = '',
    this.categoryIcon = 'work',
    this.categoryColor = '#1565C0',
    this.applicants = 0,
    this.remainingSlots = 0,
    this.isSaved = false,
    this.myApplicationStatus,
    this.myApplicationId,
    this.company,
  });

  bool get isOpen => status == 'open';

  bool get isExpired {
    final d = parseDate(deadline);
    if (d == null) return false;
    final today = DateTime.now();
    return DateTime(d.year, d.month, d.day).isBefore(DateTime(today.year, today.month, today.day));
  }

  /// Days until the deadline (negative = passed).
  int? get daysLeft {
    final d = parseDate(deadline);
    if (d == null) return null;
    final t = DateTime.now();
    return DateTime(d.year, d.month, d.day).difference(DateTime(t.year, t.month, t.day)).inDays;
  }

  /// true when the student has an application that is still active.
  bool get hasActiveApplication => myApplicationStatus != null && myApplicationStatus != 'withdrawn';

  List<String> get requirementList =>
      _s(requirements).split('\n').map((e) => e.replaceFirst(RegExp(r'^[-•*]\s*'), '').trim()).where((e) => e.isNotEmpty).toList();

  Internship copyWith({bool? isSaved, String? myApplicationStatus}) => Internship(
        id: id,
        companyId: companyId,
        categoryId: categoryId,
        title: title,
        description: description,
        requirements: requirements,
        location: location,
        workType: workType,
        slots: slots,
        durationWeeks: durationWeeks,
        startDate: startDate,
        deadline: deadline,
        isFeatured: isFeatured,
        status: status,
        createdAt: createdAt,
        coverImage: coverImage,
        companyName: companyName,
        companyLogo: companyLogo,
        companyIndustry: companyIndustry,
        categoryName: categoryName,
        categoryIcon: categoryIcon,
        categoryColor: categoryColor,
        applicants: applicants,
        remainingSlots: remainingSlots,
        isSaved: isSaved ?? this.isSaved,
        myApplicationStatus: myApplicationStatus ?? this.myApplicationStatus,
        myApplicationId: myApplicationId,
        company: company,
      );

  factory Internship.fromJson(Map<String, dynamic> j) => Internship(
        id: _i(j['id']),
        companyId: _i(j['company_id']),
        categoryId: _i(j['category_id']),
        title: _s(j['title']),
        description: _s(j['description']),
        requirements: _sn(j['requirements']),
        location: _s(j['location']),
        workType: _s(j['work_type'], 'onsite'),
        slots: _i(j['slots'], 1),
        durationWeeks: _i(j['duration_weeks'], 8),
        startDate: _sn(j['start_date']),
        deadline: _sn(j['deadline']),
        isFeatured: _b(j['is_featured']),
        status: _s(j['status'], 'open'),
        createdAt: _sn(j['created_at']),
        coverImage: _media(j, 'cover_image'),
        companyName: _s(j['company_name']),
        companyLogo: _media(j, 'company_logo'),
        companyIndustry: _sn(j['company_industry']),
        categoryName: _s(j['category_name']),
        categoryIcon: _s(j['category_icon'], 'work'),
        categoryColor: _s(j['category_color'], '#1565C0'),
        applicants: _i(j['applicants']),
        remainingSlots: _i(j['remaining_slots']),
        isSaved: _b(j['is_saved']),
        myApplicationStatus: _sn(j['my_application_status']),
        myApplicationId: _in(j['my_application_id']),
        company: _m(j['company']) == null ? null : Company.fromJson(_m(j['company'])!),
      );
}

// -------------------------------------------------------------
//  6. applications
// -------------------------------------------------------------
class Application {
  final int id, studentId, internshipId;
  final String coverLetter, status;
  final String? interviewDate, interviewLocation, interviewNote, companyNote, appliedAt, updatedAt;

  // joined (internship side)
  final String internshipTitle, companyName;
  final String? companyLogo, location, workType;
  final String categoryName, categoryIcon, categoryColor;

  // joined (student side, for company / coordinator)
  final String? studentName, studentPhoto, studentInstitution, studentDepartment, studentCv, studentCvUrl;
  final bool attachCv;
  final double? studentGpa;
  final List<String> studentSkills;

  // placement created from this application (if selected)
  final int? placementId;
  final String? placementStatus;

  final Student? student;
  final Internship? internship;

  Application({
    required this.id,
    required this.studentId,
    required this.internshipId,
    this.coverLetter = '',
    this.status = 'pending',
    this.interviewDate,
    this.interviewLocation,
    this.interviewNote,
    this.companyNote,
    this.appliedAt,
    this.updatedAt,
    this.internshipTitle = '',
    this.companyName = '',
    this.companyLogo,
    this.location,
    this.workType,
    this.categoryName = '',
    this.categoryIcon = 'work',
    this.categoryColor = '#1565C0',
    this.studentName,
    this.studentPhoto,
    this.studentInstitution,
    this.studentDepartment,
    this.studentCv,
    this.studentCvUrl,
    this.attachCv = false,
    this.studentGpa,
    this.studentSkills = const [],
    this.placementId,
    this.placementStatus,
    this.student,
    this.internship,
  });

  /// Student may withdraw only pending / shortlisted applications.
  bool get canWithdraw => status == 'pending' || status == 'shortlisted';
  bool get isOpen => const ['pending', 'shortlisted', 'interview'].contains(status);

  factory Application.fromJson(Map<String, dynamic> j) => Application(
        id: _i(j['id']),
        studentId: _i(j['student_id']),
        internshipId: _i(j['internship_id']),
        coverLetter: _s(j['cover_letter']),
        status: _s(j['status'], 'pending'),
        interviewDate: _sn(j['interview_date']),
        interviewLocation: _sn(j['interview_location']),
        interviewNote: _sn(j['interview_note']),
        companyNote: _sn(j['company_note']),
        appliedAt: _sn(j['applied_at']),
        updatedAt: _sn(j['updated_at']),
        internshipTitle: _s(j['internship_title']),
        companyName: _s(j['company_name']),
        companyLogo: _media(j, 'company_logo'),
        location: _sn(j['location']),
        workType: _sn(j['work_type']),
        categoryName: _s(j['category_name']),
        categoryIcon: _s(j['category_icon'], 'work'),
        categoryColor: _s(j['category_color'], '#1565C0'),
        studentName: _sn(j['student_name']),
        studentPhoto: _media(j, 'student_photo'),
        studentInstitution: _sn(j['student_institution']),
        studentDepartment: _sn(j['student_department']),
        studentCv: _sn(j['student_cv']),
        studentCvUrl: _media(j, 'student_cv'),
        attachCv: _b(j['attach_cv']),
        studentGpa: _dn(j['student_gpa']),
        studentSkills: _skills(j['student_skills']),
        placementId: _in(j['placement_id']),
        placementStatus: _sn(j['placement_status']),
        student: _m(j['student']) == null ? null : Student.fromJson(_m(j['student'])!),
        internship: _m(j['internship']) == null ? null : Internship.fromJson(_m(j['internship'])!),
      );
}

// -------------------------------------------------------------
//  7. placements
// -------------------------------------------------------------
class Placement {
  final int id, applicationId, studentId, internshipId, companyId;
  final int? coordinatorId;
  final String status;
  final String? workplaceSupervisor, startDate, endDate, coordinatorNote, certificateNo, certificateDate, createdAt;

  // joined
  final String studentName, internshipTitle, companyName;
  final String? studentPhoto, institution, companyLogo;
  final String categoryName, categoryIcon, categoryColor;
  final int durationWeeks, progressPercent, approvedReports, totalReports;
  final String? lastReportDate;
  final int? daysSinceLastReport;

  /// Ongoing placement without a report for 7+ days.
  final bool inactive;
  final bool hasEvaluation;
  final double? overallScore;
  final String? updatedAt;

  /// Latest approval request of this placement (approvals table).
  final int? approvalId;
  final String? approvalStatus, approvalNote;

  // detail only
  final List<ProgressReport> reports;
  final Evaluation? evaluation;
  final Student? student;
  final Company? company;
  final Internship? internship;

  Placement({
    required this.id,
    required this.applicationId,
    required this.studentId,
    required this.internshipId,
    required this.companyId,
    this.coordinatorId,
    this.status = 'pending_approval',
    this.workplaceSupervisor,
    this.startDate,
    this.endDate,
    this.coordinatorNote,
    this.certificateNo,
    this.certificateDate,
    this.createdAt,
    this.studentName = '',
    this.internshipTitle = '',
    this.companyName = '',
    this.studentPhoto,
    this.institution,
    this.companyLogo,
    this.categoryName = '',
    this.categoryIcon = 'work',
    this.categoryColor = '#1565C0',
    this.durationWeeks = 8,
    this.progressPercent = 0,
    this.approvedReports = 0,
    this.totalReports = 0,
    this.lastReportDate,
    this.daysSinceLastReport,
    this.inactive = false,
    this.hasEvaluation = false,
    this.overallScore,
    this.updatedAt,
    this.approvalId,
    this.approvalStatus,
    this.approvalNote,
    this.reports = const [],
    this.evaluation,
    this.student,
    this.company,
    this.internship,
  });

  bool get isOngoing => status == 'ongoing';
  bool get isPendingApproval => status == 'pending_approval';
  bool get hasCertificate => certificateNo != null;

  /// Company may edit dates/supervisor only while pending or ongoing (coordinator any time).
  bool get isEditableByCompany => status == 'pending_approval' || status == 'ongoing';

  /// Completed + evaluated + no certificate yet.
  bool get canIssueCertificate => status == 'completed' && hasEvaluation && !hasCertificate;

  /// Week numbers that have no report yet (1..durationWeeks).
  List<int> get freeWeeks {
    final used = reports.map((r) => r.weekNo).toSet();
    return [for (var w = 1; w <= durationWeeks; w++) if (!used.contains(w)) w];
  }

  factory Placement.fromJson(Map<String, dynamic> j) => Placement(
        id: _i(j['id']),
        applicationId: _i(j['application_id']),
        studentId: _i(j['student_id']),
        internshipId: _i(j['internship_id']),
        companyId: _i(j['company_id']),
        coordinatorId: _in(j['coordinator_id']),
        status: _s(j['status'], 'pending_approval'),
        workplaceSupervisor: _sn(j['workplace_supervisor']),
        startDate: _sn(j['start_date']),
        endDate: _sn(j['end_date']),
        coordinatorNote: _sn(j['coordinator_note']),
        certificateNo: _sn(j['certificate_no']),
        certificateDate: _sn(j['certificate_date']),
        createdAt: _sn(j['created_at']),
        studentName: _s(j['student_name']),
        internshipTitle: _s(j['internship_title']),
        companyName: _s(j['company_name']),
        studentPhoto: _media(j, 'student_photo'),
        institution: _sn(j['institution']),
        companyLogo: _media(j, 'company_logo'),
        categoryName: _s(j['category_name']),
        categoryIcon: _s(j['category_icon'], 'work'),
        categoryColor: _s(j['category_color'], '#1565C0'),
        durationWeeks: _i(j['duration_weeks'], 8),
        progressPercent: _i(j['progress_percent']),
        approvedReports: _i(j['approved_reports']),
        totalReports: _i(j['total_reports']),
        lastReportDate: _sn(j['last_report_date']),
        daysSinceLastReport: _in(j['days_since_last_report']),
        inactive: _b(j['inactive']),
        hasEvaluation: _b(j['has_evaluation']),
        overallScore: _dn(j['overall_score']),
        updatedAt: _sn(j['updated_at']),
        approvalId: _in(j['approval_id']),
        approvalStatus: _sn(j['approval_status']),
        approvalNote: _sn(j['approval_note']),
        reports: _l(j['progress_reports']).map(ProgressReport.fromJson).toList(),
        evaluation: _m(j['evaluation']) == null ? null : Evaluation.fromJson(_m(j['evaluation'])!),
        student: _m(j['student']) == null ? null : Student.fromJson(_m(j['student'])!),
        company: _m(j['company']) == null ? null : Company.fromJson(_m(j['company'])!),
        internship: _m(j['internship']) == null ? null : Internship.fromJson(_m(j['internship'])!),
      );
}

// -------------------------------------------------------------
//  8. progress_reports
// -------------------------------------------------------------
class ProgressReport {
  final int id, placementId, weekNo, hours;
  final String tasks, status;
  final String? reportDate, skillsLearned, challenges, companyComment, coordinatorComment, createdAt;

  /// Optional photo / PDF (full URL, or local path in demo mode).
  final String? attachment;

  ProgressReport({
    required this.id,
    required this.placementId,
    required this.weekNo,
    this.hours = 0,
    this.tasks = '',
    this.status = 'submitted',
    this.reportDate,
    this.skillsLearned,
    this.challenges,
    this.companyComment,
    this.coordinatorComment,
    this.createdAt,
    this.attachment,
  });

  bool get attachmentIsPdf => (attachment ?? '').toLowerCase().endsWith('.pdf');

  /// Approved reports are locked.
  bool get canEdit => status != 'approved';

  factory ProgressReport.fromJson(Map<String, dynamic> j) => ProgressReport(
        id: _i(j['id']),
        placementId: _i(j['placement_id']),
        weekNo: _i(j['week_no']),
        hours: _i(j['hours']),
        tasks: _s(j['tasks']),
        status: _s(j['status'], 'submitted'),
        reportDate: _sn(j['report_date']),
        skillsLearned: _sn(j['skills_learned']),
        challenges: _sn(j['challenges']),
        companyComment: _sn(j['company_comment']),
        coordinatorComment: _sn(j['coordinator_comment']),
        createdAt: _sn(j['created_at']),
        attachment: _media(j, 'attachment'),
      );
}

// -------------------------------------------------------------
//  9. evaluations
// -------------------------------------------------------------
class Evaluation {
  final int id, placementId;
  final int punctuality, teamwork, technicalSkills, communication, attitude;

  /// percentage: average / 5 * 100
  final double overallScore;
  final String recommendation;
  final String? comments, createdAt;

  Evaluation({
    required this.id,
    required this.placementId,
    required this.punctuality,
    required this.teamwork,
    required this.technicalSkills,
    required this.communication,
    required this.attitude,
    required this.overallScore,
    this.recommendation = 'recommended',
    this.comments,
    this.createdAt,
  });

  /// Criteria in display order: key → score
  Map<String, int> get criteria => {
        'punctuality': punctuality,
        'teamwork': teamwork,
        'technical_skills': technicalSkills,
        'communication': communication,
        'attitude': attitude,
      };

  factory Evaluation.fromJson(Map<String, dynamic> j) => Evaluation(
        id: _i(j['id']),
        placementId: _i(j['placement_id']),
        punctuality: _i(j['punctuality']),
        teamwork: _i(j['teamwork']),
        technicalSkills: _i(j['technical_skills']),
        communication: _i(j['communication']),
        attitude: _i(j['attitude']),
        overallScore: _d(j['overall_score']),
        recommendation: _s(j['recommendation'], 'recommended'),
        comments: _sn(j['comments']),
        createdAt: _sn(j['created_at']),
      );
}

// -------------------------------------------------------------
//  10. saved_internships
// -------------------------------------------------------------
class SavedInternship {
  final int id, studentId, internshipId;
  final String? createdAt;
  SavedInternship({required this.id, required this.studentId, required this.internshipId, this.createdAt});

  factory SavedInternship.fromJson(Map<String, dynamic> j) => SavedInternship(
        id: _i(j['id']),
        studentId: _i(j['student_id']),
        internshipId: _i(j['internship_id']),
        createdAt: _sn(j['created_at']),
      );
}

// -------------------------------------------------------------
//  11. notifications
// -------------------------------------------------------------
class AppNotification {
  final int id, userId;

  /// id of the related application / placement / internship / account
  final int? refId;
  final String userType, title, message, type;
  final bool isRead;
  final String? createdAt;

  AppNotification({
    required this.id,
    required this.userId,
    required this.userType,
    required this.title,
    required this.message,
    this.type = 'account',
    this.isRead = false,
    this.createdAt,
    this.refId,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: _i(j['id']),
        userId: _i(j['user_id']),
        userType: _s(j['user_type']),
        title: _s(j['title']),
        message: _s(j['message']),
        type: _s(j['type'], 'account'),
        isRead: _b(j['is_read']),
        createdAt: _sn(j['created_at']),
        refId: _in(j['ref_id']),
      );
}

// -------------------------------------------------------------
//  12. posts (Facebook-style; the former announcements)
//  14. interactions: reactions, comments, follows
// -------------------------------------------------------------
class Reactions {
  Reactions._();
  static const like = 'like';
  static const love = 'love';
  static const care = 'care';
  static const all = [like, love, care];
}

/// Small public card of any account (post author, commenter, reactor).
class PersonRef {
  final String type; // student | company | coordinator
  final int id;
  final String name;
  final String? photo, position;

  /// Coordinators are always verified (blue badge).
  final bool verified;

  const PersonRef({required this.type, required this.id, required this.name, this.photo, this.position, this.verified = false});

  bool get isCoordinator => type == Roles.coordinator;

  factory PersonRef.fromJson(Map<String, dynamic> j) => PersonRef(
        type: _s(j['type'], Roles.coordinator),
        id: _i(j['id']),
        name: _s(j['name'], 'Unknown'),
        photo: _media(j, 'photo'),
        position: _sn(j['position']),
        verified: _b(j['verified']),
      );
}

class Post {
  final int id, coordinatorId;
  final PersonRef coordinator;
  final String? title;
  final String text, audience;

  /// Optional image (full URL, or local path in demo mode).
  final String? image;
  final bool pinned, edited, isFollowing, isMine;
  final String? createdAt, updatedAt;

  /// like / love / care → count.
  final Map<String, int> reactions;
  final int reactionCount, commentCount;
  final String? myReaction;

  const Post({
    required this.id,
    required this.coordinatorId,
    required this.coordinator,
    required this.text,
    this.title,
    this.audience = 'all',
    this.image,
    this.pinned = false,
    this.edited = false,
    this.isFollowing = false,
    this.isMine = false,
    this.createdAt,
    this.updatedAt,
    this.reactions = const {},
    this.reactionCount = 0,
    this.commentCount = 0,
    this.myReaction,
  });

  /// Reaction types used on this post, most used first (for the icon row).
  List<String> get topReactions {
    final l = Reactions.all.where((t) => (reactions[t] ?? 0) > 0).toList()
      ..sort((a, b) => (reactions[b] ?? 0).compareTo(reactions[a] ?? 0));
    return l;
  }

  Post copyWith({bool? isFollowing, int? commentCount}) => Post(
        id: id,
        coordinatorId: coordinatorId,
        coordinator: coordinator,
        text: text,
        title: title,
        audience: audience,
        image: image,
        pinned: pinned,
        edited: edited,
        isFollowing: isFollowing ?? this.isFollowing,
        isMine: isMine,
        createdAt: createdAt,
        updatedAt: updatedAt,
        reactions: reactions,
        reactionCount: reactionCount,
        commentCount: commentCount ?? this.commentCount,
        myReaction: myReaction,
      );

  /// Local (optimistic) reaction toggle with the same rules as the server:
  /// same type again = remove, another type = replace.
  Post withReaction(String type) {
    final r = {for (final t in Reactions.all) t: reactions[t] ?? 0};
    String? mine;
    if (myReaction != null) r[myReaction!] = (r[myReaction!]! - 1).clamp(0, 1 << 30);
    if (myReaction != type) {
      r[type] = r[type]! + 1;
      mine = type;
    }
    return Post(
      id: id,
      coordinatorId: coordinatorId,
      coordinator: coordinator,
      text: text,
      title: title,
      audience: audience,
      image: image,
      pinned: pinned,
      edited: edited,
      isFollowing: isFollowing,
      isMine: isMine,
      createdAt: createdAt,
      updatedAt: updatedAt,
      reactions: r,
      reactionCount: r.values.fold(0, (a, b) => a + b),
      commentCount: commentCount,
      myReaction: mine,
    );
  }

  factory Post.fromJson(Map<String, dynamic> j) {
    final r = _m(j['reactions']) ?? {};
    return Post(
      id: _i(j['id']),
      coordinatorId: _i(j['coordinator_id']),
      coordinator: PersonRef.fromJson(_m(j['coordinator']) ?? {'id': j['coordinator_id']}),
      title: _sn(j['title']),
      text: _s(j['text']),
      audience: _s(j['audience'], 'all'),
      image: _media(j, 'image'),
      pinned: _b(j['pinned']),
      edited: _b(j['edited']),
      isFollowing: _b(j['is_following']),
      isMine: _b(j['is_mine']),
      createdAt: _sn(j['created_at']),
      updatedAt: _sn(j['updated_at']),
      reactions: {for (final t in Reactions.all) t: _i(r[t])},
      reactionCount: _i(j['reaction_count']),
      commentCount: _i(j['comment_count']),
      myReaction: _sn(j['my_reaction']),
    );
  }
}

/// One page of GET /posts.
class PostPage {
  final List<Post> items;
  final int page, perPage, total;
  final bool hasMore;
  const PostPage({required this.items, this.page = 1, this.perPage = 10, this.total = 0, this.hasMore = false});

  factory PostPage.fromJson(Map<String, dynamic> j) => PostPage(
        items: _l(j['items']).map(Post.fromJson).toList(),
        page: _i(j['page'], 1),
        perPage: _i(j['per_page'], 10),
        total: _i(j['total']),
        hasMore: _b(j['has_more']),
      );
}

class PostComment {
  final int id, postId;
  final PersonRef user;
  final String text;
  final String? createdAt;
  final bool edited, canEdit, canDelete;

  const PostComment({
    required this.id,
    required this.postId,
    required this.user,
    required this.text,
    this.createdAt,
    this.edited = false,
    this.canEdit = false,
    this.canDelete = false,
  });

  factory PostComment.fromJson(Map<String, dynamic> j) => PostComment(
        id: _i(j['id']),
        postId: _i(j['post_id']),
        user: PersonRef.fromJson(_m(j['user']) ?? {}),
        text: _s(j['text']),
        createdAt: _sn(j['created_at']),
        edited: _b(j['edited']),
        canEdit: _b(j['can_edit']),
        canDelete: _b(j['can_delete']),
      );
}

/// One reaction row of GET /posts/{id}/reactions.
class PostReaction {
  final int id;
  final String type;
  final PersonRef user;
  final String? createdAt;
  const PostReaction({required this.id, required this.type, required this.user, this.createdAt});

  factory PostReaction.fromJson(Map<String, dynamic> j) => PostReaction(
        id: _i(j['id']),
        type: _s(j['type'], Reactions.like),
        user: PersonRef.fromJson(_m(j['user']) ?? {}),
        createdAt: _sn(j['created_at']),
      );
}

/// GET /coordinators/{id}/public.
class CoordinatorPublic {
  final int id;
  final String fullName;
  final String? position, bio, photo, coverPhoto, createdAt;
  final bool verified, isFollowing, isMe, canFollow, hasMorePosts;
  final int followerCount, postCount;
  final List<Post> posts;

  const CoordinatorPublic({
    required this.id,
    required this.fullName,
    this.position,
    this.bio,
    this.photo,
    this.coverPhoto,
    this.createdAt,
    this.verified = true,
    this.isFollowing = false,
    this.isMe = false,
    this.canFollow = false,
    this.hasMorePosts = false,
    this.followerCount = 0,
    this.postCount = 0,
    this.posts = const [],
  });

  factory CoordinatorPublic.fromJson(Map<String, dynamic> j) => CoordinatorPublic(
        id: _i(j['id']),
        fullName: _s(j['full_name']),
        position: _sn(j['position']),
        bio: _sn(j['bio']),
        photo: _media(j, 'photo'),
        coverPhoto: _media(j, 'cover_photo'),
        createdAt: _sn(j['created_at']),
        verified: j['verified'] == null || _b(j['verified']),
        isFollowing: _b(j['is_following']),
        isMe: _b(j['is_me']),
        canFollow: _b(j['can_follow']),
        hasMorePosts: _b(j['has_more_posts']),
        followerCount: _i(j['follower_count']),
        postCount: _i(j['post_count']),
        posts: _l(j['posts']).map(Post.fromJson).toList(),
      );
}

// -------------------------------------------------------------
//  13. approvals  —  audit trail behind students.status,
//  companies.status and placements.status (SPEC section 3).
// -------------------------------------------------------------
class Approval {
  final int id, entityId;
  final String entityType; // student | company | placement
  final String status; // pending | approved | rejected
  final String? note, reviewedAt, createdAt, updatedAt;
  final int? reviewedBy;

  // joined
  final String? reviewerName;
  final String displayName;
  final String subtitle;
  final String? email, photo, entityStatus;
  final bool isLatest;
  final int? studentId, companyId;
  final String? internshipTitle, companyName;
  final String categoryIcon, categoryColor;

  // detail only (GET /approvals/{id}): the entity itself
  final Student? student;
  final Company? company;
  final Placement? placement;

  Approval({
    required this.id,
    required this.entityType,
    required this.entityId,
    this.status = 'pending',
    this.note,
    this.reviewedBy,
    this.reviewedAt,
    this.createdAt,
    this.updatedAt,
    this.reviewerName,
    this.displayName = '',
    this.subtitle = '',
    this.email,
    this.photo,
    this.entityStatus,
    this.isLatest = true,
    this.studentId,
    this.companyId,
    this.internshipTitle,
    this.companyName,
    this.categoryIcon = 'work',
    this.categoryColor = '#1565C0',
    this.student,
    this.company,
    this.placement,
  });

  bool get isPending => status == 'pending';
  bool get isResolved => !isPending;

  factory Approval.fromJson(Map<String, dynamic> j) {
    final type = _s(j['entity_type'], 'student');
    final e = _m(j['entity']);
    return Approval(
      id: _i(j['id']),
      entityType: type,
      entityId: _i(j['entity_id']),
      status: _s(j['status'], 'pending'),
      note: _sn(j['note']),
      reviewedBy: _in(j['reviewed_by']),
      reviewedAt: _sn(j['reviewed_at']),
      createdAt: _sn(j['created_at']),
      updatedAt: _sn(j['updated_at']),
      reviewerName: _sn(j['reviewer_name']),
      displayName: _s(j['display_name']),
      subtitle: _s(j['subtitle']),
      email: _sn(j['email']),
      photo: _media(j, 'photo'),
      entityStatus: _sn(j['entity_status']),
      isLatest: j['is_latest'] == null || _b(j['is_latest']),
      studentId: _in(j['student_id']),
      companyId: _in(j['company_id']),
      internshipTitle: _sn(j['internship_title']),
      companyName: _sn(j['company_name']),
      categoryIcon: _s(j['category_icon'], 'work'),
      categoryColor: _s(j['category_color'], '#1565C0'),
      student: e != null && type == 'student' ? Student.fromJson(e) : null,
      company: e != null && type == 'company' ? Company.fromJson(e) : null,
      placement: e != null && type == 'placement' ? Placement.fromJson(e) : null,
    );
  }
}

// -------------------------------------------------------------
//  AppUser  —  logged-in account (any role). The API returns the
//  role's table row (without password) + "role".
// -------------------------------------------------------------
class AppUser {
  final String role;
  final Map<String, dynamic> raw;
  final Student? student;
  final Company? company;
  final Coordinator? coordinator;

  AppUser._(this.role, this.raw, {this.student, this.company, this.coordinator});

  factory AppUser.fromJson(Map<String, dynamic> j) {
    final role = _s(j['role']);
    return AppUser._(
      role,
      j,
      student: role == Roles.student ? Student.fromJson(j) : null,
      company: role == Roles.company ? Company.fromJson(j) : null,
      coordinator: role == Roles.coordinator ? Coordinator.fromJson(j) : null,
    );
  }

  int get id => _i(raw['id']);
  String get name => student?.fullName ?? company?.companyName ?? coordinator?.fullName ?? '';
  String get email => _s(raw['email']);
  String? get phone => _sn(raw['phone']);
  String? get photo => student?.photo ?? company?.logo ?? coordinator?.photo;
  String? get coverPhoto => student?.coverPhoto ?? company?.coverPhoto ?? coordinator?.coverPhoto;
  String get status => _s(raw['status']);

  bool get isStudent => role == Roles.student;
  bool get isCompany => role == Roles.company;
  bool get isCoordinator => role == Roles.coordinator;

  /// pending users can log in but cannot act (apply / post).
  bool get isPending => status == 'pending';

  /// Latest verification/approval request of the account (student/company), with the coordinator's note.
  String? get approvalStatus => _sn(raw['approval_status']);
  String? get approvalNote => _sn(raw['approval_note']);
}
