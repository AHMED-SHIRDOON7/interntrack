part of 'mock_backend.dart';

// =============================================================
//  SEED DATA  (docs/SPEC.md section 8) — all names are fictional.
//  Dates are relative to "today" so deadlines never expire by accident.
//  Passwords: coordinator = admin123, everyone else = password123.
// =============================================================
extension _Seed on MockBackend {
  void _seed() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String day(int offset) => MockBackend.date(today.add(Duration(days: offset)));
    String at(int daysAgo, [int hour = 10, int minute = 0]) =>
        MockBackend.ts(today.subtract(Duration(days: daysAgo)).add(Duration(hours: hour, minutes: minute)));
    String future(int days, int hour, [int minute = 0]) =>
        MockBackend.ts(today.add(Duration(days: days, hours: hour, minutes: minute)));

    // ---------------- coordinators ----------------
    coordinators.addAll([
      {
        'id': 1,
        'full_name': 'Ilhan Abdullahi Nur',
        'email': 'coordinator@agency.so',
        'phone': '+252 61 500 1001',
        'password': 'admin123',
        'position': 'Placement Coordinator',
        'bio': 'Helping students find the right internship and companies find great interns. Follow for news, workshops and deadlines.',
        'photo': null,
        'status': 'active',
        'created_at': at(400),
      },
      {
        'id': 2,
        'full_name': 'Abdiqani Farah Jama',
        'email': 'coordinator2@agency.so',
        'phone': '+252 61 500 1002',
        'password': 'admin123',
        'position': 'Monitoring Officer',
        'bio': 'I monitor ongoing placements and weekly reports. Reminders for companies and interns are posted here.',
        'photo': null,
        'status': 'active',
        'created_at': at(380),
      },
    ]);

    // ---------------- categories (SPEC section 6 palette) ----------------
    const cats = [
      ('Information Technology', 'computer', '#6366F1'),
      ('Finance & Banking', 'account_balance', '#10B981'),
      ('Health', 'local_hospital', '#EC4899'),
      ('Engineering', 'engineering', '#F97316'),
      ('Telecom', 'cell_tower', '#0EA5E9'),
      ('NGO & Social Work', 'volunteer_activism', '#8B5CF6'),
      ('Media & Marketing', 'campaign', '#F43F5E'),
      ('Education', 'school', '#14B8A6'),
    ];
    for (var k = 0; k < cats.length; k++) {
      categories.add({
        'id': k + 1,
        'name': cats[k].$1,
        'icon': cats[k].$2,
        'color': cats[k].$3,
        'is_active': 1,
        'created_at': at(390),
      });
    }

    // ---------------- companies (6, fictional) ----------------
    Row company(int id, String name, String contact, String email, String industry, String address, String desc,
            {String status = 'approved', int daysAgo = 300}) =>
        {
          'id': id,
          'company_name': name,
          'contact_person': contact,
          'email': email,
          'phone': '+252 61 7${id}0 ${2000 + id * 37}',
          'password': 'password123',
          'industry': industry,
          'address': address,
          'website': 'www.${name.split(' ').first.toLowerCase()}.so',
          'description': desc,
          'logo': null,
          'status': status,
          'created_at': at(daysAgo),
        };
    companies.addAll([
      company(1, 'Geeska Tech Solutions', 'Abdikarim Hassan', 'company@internship.so', 'Information Technology',
          'Maka Al-Mukarama Rd, Mogadishu',
          'A software company building mobile apps, websites and management systems for Somali businesses.'),
      company(2, 'Badbaado Health Center', 'Dr. Amina Yusuf', 'company2@internship.so', 'Health', 'Hodan District, Mogadishu',
          'A health center providing outpatient, laboratory and pharmacy services.'),
      company(3, 'Xamar Finance Group', 'Mahad Ali Omar', 'company3@internship.so', 'Finance & Banking', 'KM4, Mogadishu',
          'A finance and microfinance group supporting small businesses.'),
      company(4, 'Sahan Telecom Services', 'Eng. Liban Warsame', 'company4@internship.so', 'Telecom', 'Taleex, Mogadishu',
          'A telecommunications, internet and networking service provider.'),
      company(5, 'Hiil Relief & Development', 'Sahra Mohamed', 'company5@internship.so', 'NGO & Social Work', 'Baidoa, South West',
          'A humanitarian organization working in education, community health and development.'),
      company(6, 'Nabad Media House', 'Hamza Abdi', 'pending.company@internship.so', 'Media & Marketing', 'Hargeisa',
          'A digital media house: video, photography and online marketing.',
          status: 'pending', daysAgo: 2),
    ]);

    // ---------------- students (12) ----------------
    Row student(int id, String name, String email, String gender, String inst, String faculty, String dept, int level,
            double gpa, String skills, String bio,
            {String status = 'verified', String? cv, int daysAgo = 200}) =>
        {
          'id': id,
          'full_name': name,
          'email': email,
          'phone': '+252 61 4${id.toString().padLeft(2, '0')} ${3100 + id * 41}',
          'password': 'password123',
          'gender': gender,
          'institution': inst,
          'faculty': faculty,
          'department': dept,
          'level': level,
          'gpa': gpa,
          'skills': skills,
          'bio': bio,
          'cv_file': cv,
          'photo': null,
          'status': status,
          'created_at': at(daysAgo),
        };
    students.addAll([
      student(1, 'Hodan Mohamed Ali', 'student@internship.so', 'female', 'SIMAD University', 'Faculty of Computing',
          'Computer Science', 4, 3.6, 'Flutter,Dart,Firebase,UI Design,Git',
          'Student passionate about mobile development and UI design, looking for real-world experience.',
          cv: 'Hodan_Mohamed_CV.pdf', daysAgo: 320),
      student(2, 'Abdirahman Yusuf Warsame', 'student2@internship.so', 'male', 'Mogadishu University', 'Faculty of Economics',
          'Accounting', 3, 3.2, 'Excel,QuickBooks,Bookkeeping', 'Interested in accounting and finance.',
          cv: 'Abdirahman_CV.pdf'),
      student(3, 'Ayaan Abdi Hassan', 'student3@internship.so', 'female', 'Benadir University', 'Faculty of Health Sciences',
          'Nursing', 4, 3.4, 'Patient Care,First Aid,Vital Signs', 'Future nurse.', cv: 'Ayaan_CV.pdf'),
      student(4, 'Mohamed Hassan Nur', 'student4@internship.so', 'male', 'Jamhuriya University', 'Faculty of Engineering',
          'Electrical Engineering', 4, 3.1, 'Networking,Cisco,Electrical Wiring', 'Aspiring electrical and network engineer.',
          cv: 'Mohamed_Hassan_CV.pdf'),
      student(5, 'Khadra Omar Farah', 'student5@internship.so', 'female', 'City University', 'Faculty of Social Sciences',
          'Journalism & Media', 3, 3.5, 'Writing,Photography,Social Media', 'Young journalist.', cv: 'Khadra_CV.pdf'),
      student(6, 'Abdullahi Ahmed Jama', 'student6@internship.so', 'male', 'Somali National University', 'Faculty of Computing',
          'Information Technology', 3, 3.0, 'HTML,CSS,JavaScript,PHP,MySQL', 'Junior web developer.', cv: 'Abdullahi_CV.pdf'),
      student(7, 'Fartun Ali Osman', 'student7@internship.so', 'female', 'SIMAD University', 'Faculty of Accounting',
          'Banking & Finance', 4, 3.7, 'Excel,Financial Analysis', 'Interested in Islamic banking.'),
      student(8, 'Yusuf Ibrahim Aden', 'student8@internship.so', 'male', 'Plasma University', 'Faculty of Health Sciences',
          'Public Health', 2, 2.9, 'Data Collection,Community Health', 'Passionate about community health.'),
      student(9, 'Sagal Mahad Hirsi', 'student9@internship.so', 'female', 'Mogadishu University', 'Faculty of Education',
          'Mathematics Education', 3, 3.3, 'Teaching,Lesson Planning', 'Future teacher.'),
      student(10, 'Ilyas Abdi Warsame', 'student10@internship.so', 'male', 'Jamhuriya University', 'Faculty of Engineering',
          'Telecommunication Engineering', 4, 3.2, 'Fiber Optics,RF,Linux', 'Aspiring telecom engineer.', cv: 'Ilyas_CV.pdf'),
      student(11, 'Najma Hassan Ali', 'pending.student@internship.so', 'female', 'Benadir University', 'Faculty of Computing',
          'Software Engineering', 2, 3.8, 'Java,Python', 'New student awaiting verification.',
          status: 'pending', daysAgo: 1),
      student(12, 'Bashir Osman Yusuf', 'blocked.student@internship.so', 'male', 'City University', 'Faculty of Business',
          'Marketing', 3, 2.5, 'Sales', 'Blocked account.',
          status: 'blocked', daysAgo: 90),
    ]);

    // ---------------- internships (15: 3 featured, 1 expired, 1 closed) ----------------
    Row job(int id, int companyId, int categoryId, String title, String location, String workType, int slots, int weeks,
            {required String deadline,
            String? start,
            bool featured = false,
            String status = 'open',
            required int createdDaysAgo,
            required String desc,
            required String req}) =>
        {
          'id': id,
          'company_id': companyId,
          'category_id': categoryId,
          'title': title,
          'description': desc,
          'requirements': req,
          'location': location,
          'work_type': workType,
          'slots': slots,
          'duration_weeks': weeks,
          'start_date': start,
          'deadline': deadline,
          'is_featured': featured ? 1 : 0,
          'status': status,
          'created_at': at(createdDaysAgo),
        };
    internships.addAll([
      job(1, 1, 1, 'Mobile App Developer Intern', 'Mogadishu', 'hybrid', 3, 12,
          deadline: day(21), start: day(35), featured: true, createdDaysAgo: 3,
          desc: 'Join our mobile team and help build Flutter apps used by thousands of people. '
              'You will work with experienced developers on code reviews and app releases.',
          req: '- Basic knowledge of Dart/Flutter\n- Understanding of REST APIs and JSON\n- Git\n- 3rd-year student or above'),
      job(2, 1, 1, 'Web Developer Intern (PHP & MySQL)', 'Remote', 'remote', 2, 10,
          deadline: day(14), start: day(28), featured: true, createdDaysAgo: 8,
          desc: 'Build and maintain business websites and dashboards. Remote work with a weekly team meeting.',
          req: '- HTML, CSS, JavaScript\n- PHP and MySQL\n- Ability to work independently'),
      job(3, 1, 1, 'UI/UX Design Intern', 'Mogadishu', 'onsite', 1, 8,
          deadline: day(10), start: day(20), createdDaysAgo: 12,
          desc: 'Design app screens (wireframes, prototypes) and work closely with developers.',
          req: '- Figma or a similar tool\n- A small portfolio\n- Interest in user research'),
      job(4, 3, 2, 'Accounting & Finance Intern', 'Mogadishu', 'onsite', 2, 8,
          deadline: day(18), start: day(30), featured: true, createdDaysAgo: 5,
          desc: 'Support the accounting team with bookkeeping, bank reconciliation and monthly reports.',
          req: '- Accounting or Finance student\n- Good Excel skills\n- Honesty and attention to confidentiality'),
      job(5, 3, 2, 'Microfinance Officer Intern', 'Hargeisa', 'onsite', 2, 10,
          deadline: day(25), start: day(40), createdDaysAgo: 15,
          desc: 'Work with small-business clients: loan assessment and repayment follow-up.',
          req: '- Business, Economics or Finance\n- Communication skills\n- Somali and English'),
      job(6, 2, 3, 'Clinical Nursing Intern', 'Mogadishu', 'onsite', 3, 8,
          deadline: day(12), start: day(22), createdDaysAgo: 20,
          desc: 'Work in inpatient and outpatient wards under the supervision of a senior nurse.',
          req: '- Nursing student, 3rd year or above\n- First Aid knowledge\n- Available for shifts'),
      job(7, 2, 3, 'Pharmacy Assistant Intern', 'Mogadishu', 'onsite', 1, 6,
          deadline: day(9), start: day(16), createdDaysAgo: 9,
          desc: 'Assist the pharmacist with medicine management and patient counselling.',
          req: '- Pharmacy or Health Sciences student\n- Attention to detail and organization'),
      job(8, 4, 4, 'Network Engineering Intern', 'Mogadishu', 'onsite', 2, 12,
          deadline: day(16), start: day(30), createdDaysAgo: 25,
          desc: 'Take part in installing and maintaining networks (routers, switches, fiber).',
          req: '- Electrical/Telecom Engineering\n- CCNA knowledge is a plus'),
      job(9, 4, 5, 'Customer Experience Intern', 'Mogadishu', 'hybrid', 4, 8,
          deadline: day(30), start: day(45), createdDaysAgo: 2,
          desc: 'Work in the customer service center: CRM, calls and complaint resolution.',
          req: '- Good communication skills\n- Computer basics'),
      job(10, 4, 5, 'Telecom Field Technician Intern', 'Garowe', 'onsite', 2, 10,
          deadline: day(20), start: day(35), createdDaysAgo: 30,
          desc: 'Accompany technicians on tower sites and customer installations.',
          req: '- Telecom or Electrical Engineering\n- Willing to travel'),
      job(11, 5, 6, 'Community Program Assistant', 'Baidoa', 'onsite', 2, 12,
          deadline: day(15), start: day(25), createdDaysAgo: 11,
          desc: 'Support community programs: data collection, meetings and reporting.',
          req: '- Social Sciences, Public Health or Development Studies\n- Af-Maay is an advantage'),
      job(12, 5, 8, 'Teacher Training Assistant', 'Mogadishu', 'onsite', 2, 8,
          deadline: day(19), start: day(30), createdDaysAgo: 6,
          desc: 'Support teacher training sessions and the preparation of learning materials.',
          req: '- Education student\n- Presentation skills'),
      job(13, 5, 7, 'Digital Marketing Intern', 'Remote', 'remote', 1, 8,
          deadline: day(11), start: day(21), createdDaysAgo: 14,
          desc: 'Manage social media channels, write content and measure campaign results.',
          req: '- Social media\n- Good writing skills (Somali & English)\n- Canva'),
      // closed: Hodan's current placement (slot filled)
      job(14, 1, 1, 'Software Developer Intern', 'Mogadishu', 'onsite', 1, 12,
          deadline: day(-45), start: day(-35), status: 'closed', createdDaysAgo: 70,
          desc: 'Work on backend and mobile features of the company ERP system.',
          req: '- Flutter or Java\n- SQL\n- 4th-year student'),
      // expired: deadline passed (Hodan's completed internship last term)
      job(15, 3, 1, 'IT Support Intern', 'Mogadishu', 'onsite', 1, 8,
          deadline: day(-210), start: day(-200), createdDaysAgo: 240,
          desc: 'IT support: computers, the office network and end users.',
          req: '- Computer hardware & software basics'),
    ]);

    // ---------------- applications (every status) ----------------
    Row app(int id, int studentId, int internshipId, String status, int daysAgo,
            {String? interviewDate, String? interviewLocation, String? interviewNote, String? note}) =>
        {
          'id': id,
          'student_id': studentId,
          'internship_id': internshipId,
          'cover_letter': 'I am very interested in this opportunity because it matches my studies and '
              'my skills. I am ready to learn and work hard.',
          'status': status,
          'interview_date': interviewDate,
          'interview_location': interviewLocation,
          'interview_note': interviewNote,
          'company_note': note,
          'applied_at': at(daysAgo, 9, 30),
          'updated_at': at(daysAgo > 1 ? daysAgo - 1 : 0, 15),
        };
    applications.addAll([
      app(1, 1, 14, 'selected', 50),
      app(2, 1, 15, 'selected', 215),
      app(3, 1, 2, 'withdrawn', 40), // auto-withdrawn when placement 1 was approved
      app(4, 3, 6, 'selected', 32),
      app(5, 4, 8, 'selected', 6),
      app(6, 2, 4, 'pending', 2),
      app(7, 2, 5, 'interview', 9,
          interviewDate: future(3, 10), interviewLocation: 'Xamar Finance HQ, KM4 — 2nd floor',
          interviewNote: 'Bring a copy of your CV and your student ID card.'),
      app(8, 2, 2, 'shortlisted', 7),
      app(9, 5, 11, 'shortlisted', 8),
      app(10, 5, 13, 'rejected', 12, note: 'We selected a candidate with more experience. Thank you for applying.'),
      app(11, 6, 1, 'pending', 1),
      app(12, 6, 3, 'interview', 10,
          interviewDate: future(5, 14, 30), interviewLocation: 'Online — meet.google.com/abc-defg-hij',
          interviewNote: 'Prepare your portfolio (Figma link).'),
      app(13, 7, 4, 'pending', 3),
      app(14, 8, 7, 'pending', 4),
      app(15, 9, 12, 'pending', 2),
      app(16, 10, 10, 'withdrawn', 15),
      app(17, 10, 9, 'pending', 1),
      app(18, 4, 10, 'pending', 8), // becomes withdrawn when placement 4 is approved
      app(19, 8, 11, 'rejected', 20), // selected, then the placement was rejected by the coordinator
    ]);

    // ---------------- placements: 1 pending, 2 ongoing, 1 completed, 1 rejected ----------------
    placements.addAll([
      {
        'id': 1,
        'application_id': 1,
        'student_id': 1,
        'internship_id': 14,
        'company_id': 1,
        'coordinator_id': 1,
        'workplace_supervisor': 'Eng. Abdikarim Hassan',
        'start_date': day(-35),
        'end_date': day(-35 + 7 * 12),
        'status': 'ongoing',
        'coordinator_note': 'Approved — please submit a progress report every week.',
        'certificate_no': null,
        'certificate_date': null,
        'created_at': at(42),
      },
      {
        'id': 2,
        'application_id': 4,
        'student_id': 3,
        'internship_id': 6,
        'company_id': 2,
        'coordinator_id': 1,
        'workplace_supervisor': 'Dr. Amina Yusuf',
        'start_date': day(-24),
        'end_date': day(-24 + 7 * 8),
        'status': 'ongoing',
        'coordinator_note': null,
        'certificate_no': null,
        'certificate_date': null,
        'created_at': at(28),
      },
      {
        'id': 3,
        'application_id': 2,
        'student_id': 1,
        'internship_id': 15,
        'company_id': 3,
        'coordinator_id': 2,
        'workplace_supervisor': 'Mahad Ali Omar',
        'start_date': day(-200),
        'end_date': day(-144),
        'status': 'completed',
        'coordinator_note': null,
        'certificate_no': 'ITP-${today.subtract(const Duration(days: 130)).year}-0001',
        'certificate_date': day(-130),
        'created_at': at(205),
      },
      {
        'id': 4,
        'application_id': 5,
        'student_id': 4,
        'internship_id': 8,
        'company_id': 4,
        'coordinator_id': null,
        'workplace_supervisor': null,
        'start_date': day(30),
        'end_date': day(30 + 7 * 12),
        'status': 'pending_approval',
        'coordinator_note': null,
        'certificate_no': null,
        'certificate_date': null,
        'created_at': at(1),
      },
      {
        'id': 5,
        'application_id': 19,
        'student_id': 8,
        'internship_id': 11,
        'company_id': 5,
        'coordinator_id': 1,
        'workplace_supervisor': null,
        'start_date': day(-10),
        'end_date': day(-10 + 7 * 12),
        'status': 'rejected',
        'coordinator_note': 'The internship dates clash with the student\'s exam period. Please re-apply next term.',
        'certificate_no': null,
        'certificate_date': null,
        'created_at': at(18),
        'updated_at': at(17, 15),
      },
    ]);

    // ---------------- progress reports (all statuses) ----------------
    var rid = 0;
    Row report(int placementId, int week, String date, String status, String tasks,
            {String? skills, String? challenges, int hours = 38, String? companyComment, String? coordinatorComment}) =>
        {
          'id': ++rid,
          'placement_id': placementId,
          'week_no': week,
          'report_date': date,
          'tasks': tasks,
          'skills_learned': skills,
          'challenges': challenges,
          'hours': hours,
          'status': status,
          'company_comment': companyComment,
          'coordinator_comment': coordinatorComment,
          'created_at': '$date 16:00:00',
        };
    reports.addAll([
      // placement 1 (Hodan, ongoing): 3 approved, 1 needs_revision, 1 submitted
      report(1, 1, day(-30), 'approved', 'Onboarding, Flutter SDK setup and learning the company codebase.',
          skills: 'Git workflow, project structure', companyComment: 'Good start!'),
      report(1, 2, day(-23), 'approved', 'Built the login screen and form validation; took part in code review.',
          skills: 'Form validation, Provider', challenges: 'State management was difficult at first', hours: 40,
          companyComment: 'Clean work.', coordinatorComment: 'Good progress, keep it up.'),
      report(1, 3, day(-16), 'approved', 'Connected the app to the REST API; built list and detail screens.',
          skills: 'HTTP, JSON parsing', hours: 40),
      report(1, 4, day(-9), 'needs_revision', 'Work.', // intentionally too short → company asked for detail
          skills: 'Testing', hours: 30,
          companyComment: 'Please describe the tasks you completed and their results in more detail.'),
      report(1, 5, day(-2), 'submitted', 'Built the notifications screen and pull-to-refresh; fixed 4 bugs.',
          skills: 'Debugging, UI polish', challenges: 'Overflow on small screens', hours: 39),
      // placement 2 (Ayaan, ongoing): last report 10 days ago → "inactive" flag
      report(2, 1, day(-17), 'approved', 'Learned the hospital workflow and how to measure vital signs.',
          skills: 'Vital signs, patient records', hours: 42, companyComment: 'Very good.'),
      report(2, 2, day(-10), 'submitted', 'Assisted with patient care in the women\'s ward and medication preparation.',
          skills: 'Medication rounds', hours: 40),
      // placement 3 (Hodan, completed): 8 approved
      for (var w = 1; w <= 8; w++)
        report(3, w, day(-200 + 7 * w), 'approved', 'IT support week $w: computer repairs, software installation and staff support.',
            skills: w.isEven ? 'Networking basics' : 'Troubleshooting', hours: 36),
    ]);

    // ---------------- evaluation (completed placement) ----------------
    evaluations.add({
      'id': 1,
      'placement_id': 3,
      'punctuality': 5,
      'teamwork': 4,
      'technical_skills': 5,
      'communication': 4,
      'attitude': 5,
      'overall_score': 92.0,
      'recommendation': 'highly_recommended',
      'comments': 'Hodan was a hard-working, punctual student who learns quickly.',
      'created_at': at(140),
    });

    // ---------------- saved internships ----------------
    saved.addAll([
      {'id': 1, 'student_id': 1, 'internship_id': 1, 'created_at': at(2)},
      {'id': 2, 'student_id': 1, 'internship_id': 4, 'created_at': at(3)},
      {'id': 3, 'student_id': 1, 'internship_id': 9, 'created_at': at(1)},
      {'id': 4, 'student_id': 2, 'internship_id': 2, 'created_at': at(6)},
    ]);

    // ---------------- posts (3; the former announcements) ----------------
    posts.addAll([
      {
        'id': 1,
        'coordinator_id': 1,
        'title': 'Welcome to the new internship season!',
        'body': 'New internship opportunities have been posted. Complete your profile and upload your CV to apply.',
        'audience': 'all',
        'is_pinned': 0,
        'created_at': at(1, 8),
      },
      {
        'id': 2,
        'coordinator_id': 1,
        'title': 'Workshop: How to write a strong CV',
        'body': 'Next Thursday at 10:00 AM in the agency hall. All students are invited.',
        'audience': 'students',
        'is_pinned': 1,
        'created_at': at(4, 11),
      },
      {
        'id': 3,
        'coordinator_id': 2,
        'title': 'Reminder: Intern evaluations',
        'body': 'Companies with interns finishing this month, please complete the evaluations so certificates can be issued.',
        'audience': 'companies',
        'is_pinned': 0,
        'created_at': at(6, 9),
      },
    ]);

    for (final p in posts) {
      p['image'] = null;
      p['updated_at'] = p['created_at'];
    }

    // ---------------- interactions: follows, reactions, comments ----------------
    var iid = 0;
    void ia(String type, String userType, int userId, {int? post, int? coordinator, String? text, int daysAgo = 0, int hour = 12}) =>
        interactions.add({
          'id': ++iid,
          'type': type,
          'user_type': userType,
          'user_id': userId,
          'post_id': post,
          'coordinator_id': coordinator,
          'comment_text': text,
          'created_at': at(daysAgo, hour),
          'updated_at': at(daysAgo, hour),
        });
    ia('follow', 'student', 1, coordinator: 1, daysAgo: 30); // Hodan follows Ilhan
    ia('follow', 'student', 2, coordinator: 1, daysAgo: 20);
    ia('follow', 'company', 1, coordinator: 2, daysAgo: 15); // Geeska Tech follows Abdiqani
    ia('like', 'student', 1, post: 1, daysAgo: 1, hour: 9);
    ia('love', 'student', 2, post: 1, daysAgo: 1, hour: 10);
    ia('care', 'company', 1, post: 1, daysAgo: 1, hour: 11);
    ia('like', 'student', 3, post: 2, daysAgo: 3, hour: 9);
    ia('like', 'company', 1, post: 3, daysAgo: 5, hour: 10);
    ia('comment', 'student', 1, post: 1, text: 'Thank you! My CV is ready.', daysAgo: 1, hour: 9);
    ia('comment', 'student', 2, post: 2, text: 'Will the workshop be recorded?', daysAgo: 3, hour: 13);
    ia('comment', 'coordinator', 1, post: 2, text: 'Yes, the slides will be shared here afterwards.', daysAgo: 3, hour: 14);

    // ---------------- notifications ----------------
    var nid = 0;
    void n(String type, int userId, String title, String msg, String kind, int daysAgo, int? ref, {bool read = false, int hour = 9}) =>
        notifications.add({
          'id': ++nid,
          'user_type': type,
          'user_id': userId,
          'title': title,
          'message': msg,
          'type': kind,
          'ref_id': ref,
          'is_read': read ? 1 : 0,
          'created_at': at(daysAgo, hour),
        });
    // student 1 (Hodan)
    n('student', 1, 'Report needs revision', 'Week 4: Please describe the tasks you completed in more detail.', 'progress', 0, 1, hour: 0);
    n('student', 1, 'New post from Ilhan Abdullahi Nur', 'Welcome to the new internship season!', 'post', 1, 1, hour: 8);
    n('student', 1, 'Report approved', 'Week 3: approved', 'progress', 12, 1, read: true);
    n('student', 1, 'Coordinator comment', 'Week 2: Good progress, keep it up.', 'progress', 20, 1, read: true);
    n('student', 1, 'Placement approved!', 'Your internship "Software Developer Intern" has started.', 'placement', 36, 1, read: true);
    // student 2 (Abdirahman)
    n('student', 2, 'Interview scheduled', '"Microfinance Officer Intern": Xamar Finance HQ, KM4', 'application', 1, 7);
    n('student', 2, 'You have been shortlisted', 'Your application for "Web Developer Intern" has been shortlisted.', 'application', 5, 8);
    // student 11 (pending)
    n('student', 11, 'Welcome, Najma!', 'Your account will be verified by ${_agency()}. In the meantime, complete your profile.', 'account', 1, 11);
    // companies
    n('company', 1, 'New application', 'Abdullahi Ahmed Jama applied for "Mobile App Developer Intern"', 'application', 1, 11);
    n('company', 1, 'New progress report', 'Hodan Mohamed Ali submitted Week 5', 'progress', 2, 1);
    n('company', 3, 'New application', 'Abdirahman Yusuf Warsame applied for "Accounting & Finance Intern"', 'application', 2, 6);
    n('company', 6, 'Welcome, Nabad Media House!', 'Your company will be approved by ${_agency()}.', 'account', 2, 6);
    // coordinators
    n('coordinator', 1, 'Placement pending approval', 'Sahan Telecom Services selected Mohamed Hassan Nur — "Network Engineering Intern"', 'placement', 1, 4);
    n('coordinator', 1, 'New student', 'Najma Hassan Ali (Benadir University) registered and is awaiting verification', 'account', 1, 11);
    n('coordinator', 1, 'New company', 'Nabad Media House registered and is awaiting approval', 'account', 2, 6);
    // rejected placement (placement 5)
    n('student', 8, 'Placement not approved',
        'The placement for "Community Program Assistant" was rejected: The internship dates clash with the student\'s exam period. '
            'Please re-apply next term.',
        'placement', 17, 5, read: true);
    n('company', 5, 'Placement not approved',
        'The coordinator rejected the placement of Yusuf Ibrahim Aden for "Community Program Assistant".', 'placement', 17, 5, read: true);

    // ---------------- approvals (audit trail behind the status fields) ----------------
    // students 1–10 + 12 verified (12 was blocked later), 11 pending, 9 has a rejected → approved history;
    // companies 1–5 approved (5 with a rejected → approved history), 6 pending;
    // placements: 1–3 approved, 4 pending, 5 rejected.
    String later(String created, int days) => MockBackend.ts(DateTime.parse(created).add(Duration(days: days, hours: 4)));
    void approval(String type, int entityId, String status, String created, {String? note, int reviewer = 1, int afterDays = 1}) {
      final reviewed = status == 'pending' ? null : later(created, afterDays);
      approvals.add({
        'id': approvals.length + 1,
        'entity_type': type,
        'entity_id': entityId,
        'status': status,
        'note': note,
        'reviewed_by': status == 'pending' ? null : reviewer,
        'reviewed_at': reviewed,
        'created_at': created,
        'updated_at': reviewed ?? created,
      });
    }

    for (final s in students) {
      final id = s['id'] as int;
      final created = s['created_at'] as String;
      if (s['status'] == 'pending') {
        approval('student', id, 'pending', created);
      } else if (id == 9) {
        approval('student', id, 'rejected', created, note: 'The student ID card is not readable. Please upload a clear copy.');
        approval('student', id, 'approved', later(created, 2), reviewer: 2);
      } else {
        approval('student', id, 'approved', created, reviewer: id.isEven ? 2 : 1);
      }
    }
    for (final co in companies) {
      final id = co['id'] as int;
      final created = co['created_at'] as String;
      if (co['status'] == 'pending') {
        approval('company', id, 'pending', created);
      } else if (id == 5) {
        approval('company', id, 'rejected', created, note: 'Please add the organization\'s registration number to the profile.');
        approval('company', id, 'approved', later(created, 3));
      } else {
        approval('company', id, 'approved', created);
      }
    }
    for (final p in placements) {
      final created = p['created_at'] as String;
      switch (p['status']) {
        case 'pending_approval':
          approval('placement', p['id'] as int, 'pending', created);
        case 'rejected':
          approval('placement', p['id'] as int, 'rejected', created, note: p['coordinator_note'] as String?);
        default:
          approval('placement', p['id'] as int, 'approved', created,
              note: p['coordinator_note'] as String?, reviewer: (p['coordinator_id'] ?? 1) as int);
      }
    }
  }
}
