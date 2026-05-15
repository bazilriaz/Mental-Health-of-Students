import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'student_dashboard_screen.dart';
import 'student_feedback_history_screen.dart';
import 'login_screen.dart';
import 'manage_professionals_screen.dart';
import 'student_card_screen.dart';



class AdvisorDashboardScreen extends StatefulWidget {
  final String advisorId;
  final String advisorName;
  final String department;
  final String expertise;
  final String officeLocation;
  final String availability;

  const AdvisorDashboardScreen({
    super.key,
    required this.advisorId,
    required this.advisorName,
    required this.department,
    required this.expertise,
    required this.officeLocation,
    required this.availability,
  });

  @override
  State<AdvisorDashboardScreen> createState() => _AdvisorDashboardScreenState();
}

class _AdvisorDashboardScreenState extends State<AdvisorDashboardScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  List<dynamic> assignedStudents = [];
  List<dynamic> appointments = [];
  List<dynamic> referrals = [];
  List<dynamic> externalReferrals = [];
  List<dynamic> highRiskAlerts = [];
  List<dynamic> professionals = [];

  // NEW: Daily Questions state variables
  List<dynamic> dailyQuestions = [];
  List<dynamic> parentQuestions = [];

  // NEW: Remedy-related state variables
  List<dynamic> remedies = [];
  List<dynamic> subCategories = [];

  bool isLoading = true;
  String? errorMessage;
  int _selectedIndex = 0;

  // NEW: Daily/Critical Report state variables (ADD ONLY)
  String _reportMode = 'daily'; // 'daily' or 'critical'
  List<dynamic> dailyReports = [];
  bool isLoadingReports = false;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => isLoading = true);
    try {
      await Future.wait([
        _loadStudents(),
        _loadAppointments(),
        _loadReferrals(),
        _loadExternalReferrals(),
        _loadProfessionals(),
        _loadRemedies(), // NEW
        _loadSubCategories(), // NEW
        _loadDailyQuestions(), // NEW
        _loadReportMode(), // NEW - ADD THIS LINE ONLY
        _loadDailyReports(), // NEW - ADD THIS LINE ONLY
      ]);
    } catch (e) {
      setState(() => errorMessage = e.toString());
    } finally {
      setState(() => isLoading = false);
    }
  }

  // NEW: Load system report mode config (ADD ONLY)
  Future<void> _loadReportMode() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/config/report-mode'),
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() => _reportMode = data['report_mode'] ?? 'daily');
        }
      }
    } catch (e) {
      debugPrint('Error loading report mode: $e');
    }
  }

  // NEW: Load daily reports based on mode (ADD ONLY)
  Future<void> _loadDailyReports() async {
    setState(() => isLoadingReports = true);
    try {
      final endpoint = _reportMode == 'critical'
          ? '$baseUrl/api/advisor/critical-reports/${widget.advisorId}'
          : '$baseUrl/api/advisor/daily-reports/${widget.advisorId}';

      final response = await http.get(
        Uri.parse(endpoint),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() => dailyReports = data['reports'] ?? []);
        }
      }
    } catch (e) {
      debugPrint('Error loading daily reports: $e');
    } finally {
      setState(() => isLoadingReports = false);
    }
  }


  Future<void> _loadStudents() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/advisor/students/${widget.advisorId}'),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success']) {
        setState(() {
          assignedStudents = data['students'] ?? [];
          highRiskAlerts =
              assignedStudents.where((s) => s['is_high_risk'] == true).toList();
        });
      }
    }
  }

  Future<void> _loadAppointments() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/advisor/appointments/${widget.advisorId}'),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success']) {
        setState(() => appointments = data['appointments'] ?? []);
      }
    }
  }

  Future<void> _loadReferrals() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/advisor/referrals/${widget.advisorId}'),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success']) {
        setState(() => referrals = data['referrals'] ?? []);
      }
    }
  }

  Future<void> _loadExternalReferrals() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/advisor/external-referrals/${widget.advisorId}'),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success']) {
        setState(() => externalReferrals = data['external_referrals'] ?? []);
      }
    }
  }

  Future<void> _loadProfessionals() async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/professionals'),
    );
    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      if (data['success']) {
        setState(() => professionals = data['professionals'] ?? []);
      }
    }
  }

  // NEW: Load remedies
  Future<void> _loadRemedies() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/remedies'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          setState(() => remedies = data['remedies'] ?? []);
        }
      }
    } catch (e) {
      debugPrint('Error loading remedies: $e');
    }
  }

  // NEW: Load sub-categories
  Future<void> _loadSubCategories() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/sub-categories'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          setState(() => subCategories = data['sub_categories'] ?? []);
        }
      }
    } catch (e) {
      debugPrint('Error loading sub-categories: $e');
    }
  }

  // NEW: Load daily questions
  Future<void> _loadDailyQuestions() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/daily-questions'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          setState(() {
            dailyQuestions = data['questions'] ?? [];
            parentQuestions = dailyQuestions
                .where((q) =>
            q['Input_Type'] == 'dropdown' || q['Input_Type'] == 'radio' ||
                q['Input_Type'] == 'yes_no')
                .toList();
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading daily questions: $e');
    }
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('Logout'),
            content: const Text('Are you sure you want to logout?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(
                        builder: (context) => const LoginScreen()),
                        (Route<dynamic> route) => false,
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                    'Logout', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Advisor Dashboard'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          if (highRiskAlerts.isNotEmpty)
            Badge(
              label: Text('${highRiskAlerts.length}'),
              child: IconButton(
                icon: const Icon(Icons.notifications_active),
                onPressed: () => _showAlertsDialog(),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllData,
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : _buildBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: Colors.teal,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.dashboard), label: 'Dashboard'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Students'),
          BottomNavigationBarItem(
              icon: Icon(Icons.calendar_today), label: 'Meetings'),
          BottomNavigationBarItem(
              icon: Icon(Icons.assignment), label: 'Referrals'),
          BottomNavigationBarItem(
              icon: Icon(Icons.medical_services), label: 'External'),
          BottomNavigationBarItem(icon: Icon(Icons.healing), label: 'Remedies'),
          BottomNavigationBarItem(
              icon: Icon(Icons.question_answer), label: 'Daily Qs'), // NEW TAB
          BottomNavigationBarItem(
              icon: Icon(Icons.assessment), label: 'Reports'), // NEW TAB
          BottomNavigationBarItem(
              icon: Icon(Icons.psychology_outlined), label: 'Professionals'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
      floatingActionButton: _getFloatingActionButton(),
    );
  }

  Widget? _getFloatingActionButton() {
    if (_selectedIndex == 2) {
      return FloatingActionButton.extended(
        onPressed: () => _showScheduleMeetingDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Schedule Meeting'),
        backgroundColor: Colors.teal,
      );
    } else if (_selectedIndex == 3) {
      return FloatingActionButton.extended(
        onPressed: () => _showCreateReferralDialog(),
        icon: const Icon(Icons.person_add),
        label: const Text('New Referral'),
        backgroundColor: Colors.orange,
      );
    } else if (_selectedIndex == 4) {
      return FloatingActionButton.extended(
        onPressed: () => _showInitiateExternalReferralDialog(),
        icon: const Icon(Icons.medical_services),
        label: const Text('External Referral'),
        backgroundColor: Colors.purple,
      );
    } else if (_selectedIndex == 5) { // Remedies tab FAB
      return FloatingActionButton.extended(
        onPressed: () => _showCreateRemedyDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Remedy'),
        backgroundColor: Colors.green,
      );
    } else if (_selectedIndex == 6) { // NEW: Daily Questions tab FAB
      return FloatingActionButton.extended(
        onPressed: () => _showCreateDailyQuestionDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Question'),
        backgroundColor: Colors.indigo,
      );
    }
    return null;
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return _buildDashboardTab();
      case 1:
        return _buildStudentsTab();
      case 2:
        return _buildMeetingsTab();
      case 3:
        return _buildReferralsTab();
      case 4:
        return _buildExternalReferralsTab();
      case 5:
        return _buildRemediesTab();
      case 6:
        return _buildDailyQuestionsTab(); // NEW
      case 7:
        return _buildDailyReportsTab(); // NEW - ADD THIS
      case 8: // ← NEW
        return ManageProfessionalsScreen(advisorId: widget.advisorId);
      case 9:
        return _buildProfileTab();
      default:
        return _buildDashboardTab();
    }
  }

  // ============================================================================
  // REMEDIES TAB (NEW)
  // ============================================================================
  Widget _buildRemediesTab() {
    if (remedies.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.healing, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No remedies in library yet',
                style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () => _showCreateRemedyDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add First Remedy'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: remedies.length,
      itemBuilder: (context, index) {
        final remedy = remedies[index];
        return _buildRemedyCard(remedy);
      },
    );
  }

  Widget _buildRemedyCard(dynamic remedy) {
    final Color typeColor = _getRemedyTypeColor(remedy['Remedy_Type']);
    final Color severityColor = _getSeverityColor(remedy['Target_Severity']);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: typeColor.withOpacity(0.15),
          child: Icon(Icons.healing, color: typeColor, size: 20),
        ),
        title: Text(remedy['Title'] ?? 'Untitled',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: typeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                remedy['Remedy_Type'] ?? 'General',
                style: TextStyle(fontSize: 11, color: typeColor),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: severityColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                remedy['Target_Severity'] ?? 'Low',
                style: TextStyle(fontSize: 11, color: severityColor),
              ),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(remedy['Description'] ?? 'No description'),
                const SizedBox(height: 12),

                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _buildRemedyDetailChip(
                        Icons.timer,
                        '${remedy['Duration_Minutes'] ?? 0} min',
                        Colors.blue
                    ),
                    _buildRemedyDetailChip(
                        Icons.coronavirus_outlined,
                        remedy['Target_Disease'] ?? 'General',
                        Colors.orange
                    ),
                    if (remedy['Linked_Sub_Category_ID'] != null)
                      _buildRemedyDetailChip(
                          Icons.category,
                          remedy['Linked_Sub_Category_ID'],
                          Colors.purple
                      ),
                  ],
                ),

                const SizedBox(height: 12),

                if (remedy['Resource_Link'] != null && remedy['Resource_Link']
                    .toString()
                    .isNotEmpty)
                  InkWell(
                    onTap: () => _openResourceLink(remedy['Resource_Link']),
                    child: Row(
                      children: [
                        Icon(Icons.link, size: 16, color: Colors.blue.shade700),
                        const SizedBox(width: 4),
                        Text(
                          'View Resource',
                          style: TextStyle(
                            color: Colors.blue.shade700,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 16),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _assignRemedyToStudent(remedy),
                      icon: const Icon(
                          Icons.person_add, size: 16, color: Colors.teal),
                      label: const Text('Assign to Student',
                          style: TextStyle(fontSize: 12, color: Colors.teal)),
                    ),
                    TextButton.icon(
                      onPressed: () => _showEditRemedyDialog(remedy),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Edit', style: TextStyle(fontSize: 12)),
                    ),
                    TextButton.icon(
                      onPressed: () => _deleteRemedy(remedy['Remedy_ID']),
                      icon: const Icon(
                          Icons.delete, size: 16, color: Colors.red),
                      label: const Text('Delete',
                          style: TextStyle(fontSize: 12, color: Colors.red)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRemedyDetailChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(
              fontSize: 12, color: color, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Color _getRemedyTypeColor(String? type) {
    switch (type?.toLowerCase()) {
      case 'exercise':
        return Colors.green;
      case 'meditation':
        return Colors.purple;
      case 'breathing':
        return Colors.blue;
      case 'counseling':
        return Colors.teal;
      case 'journaling':
        return Colors.orange;
      case 'sleep hygiene':
        return Colors.indigo;
      case 'social':
        return Colors.pink;
      default:
        return Colors.grey;
    }
  }

  // ============================================================================
  // DASHBOARD TAB
  // ============================================================================
  Widget _buildDashboardTab() {
    final upcomingMeetings = appointments.where((a) =>
    a['status'] == 'Scheduled' || a['status'] == 'Pending').toList();
    final activeReferrals = referrals
        .where((r) => r['status'] == 'Active')
        .toList();
    final pendingExternal = externalReferrals.where((er) =>
    er['status'] == 'Advisor_Initiated' ||
        er['status'] == 'Professional_Available').toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWelcomeCard(),
          const SizedBox(height: 20),

          // Quick Stats Row 1
          Row(
            children: [
              _buildStatCard(
                  'Students', '${assignedStudents.length}', Icons.people,
                  Colors.blue),
              const SizedBox(width: 12),
              _buildStatCard(
                  'High Risk', '${highRiskAlerts.length}', Icons.warning,
                  Colors.red),
            ],
          ),
          const SizedBox(height: 12),

          // Quick Stats Row 2
          Row(
            children: [
              _buildStatCard('Upcoming', '${upcomingMeetings.length}',
                  Icons.calendar_today, Colors.teal),
              const SizedBox(width: 12),
              _buildStatCard('External', '${pendingExternal.length}',
                  Icons.medical_services, Colors.purple),
            ],
          ),
          const SizedBox(height: 20),

          // External Referrals Alert Section
          if (pendingExternal.isNotEmpty) ...[
            Card(
              color: Colors.purple.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.medical_services,
                            color: Colors.purple.shade700),
                        const SizedBox(width: 8),
                        Text(
                          'External Referrals Requiring Attention',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.purple.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...pendingExternal.take(3).map((er) =>
                        ListTile(
                          dense: true,
                          leading: _getExternalStatusIcon(er['status']),
                          title: Text(
                              er['student_name'], style: const TextStyle(
                              fontSize: 14)),
                          subtitle: Text(
                            '${er['professional_name']} • ${er['issue_category']}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: er['status'] == 'Advisor_Initiated'
                                  ? Colors.orange.shade100
                                  : Colors.green.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              er['status'] == 'Advisor_Initiated'
                                  ? 'Awaiting Professional'
                                  : 'Awaiting Student',
                              style: TextStyle(
                                fontSize: 10,
                                color: er['status'] == 'Advisor_Initiated'
                                    ? Colors.orange.shade700
                                    : Colors.green.shade700,
                              ),
                            ),
                          ),
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Upcoming Meetings Preview
          if (upcomingMeetings.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Upcoming Meetings', style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
                TextButton(
                  onPressed: () => setState(() => _selectedIndex = 2),
                  child: const Text('View All'),
                ),
              ],
            ),
            ...upcomingMeetings.take(3).map((appt) =>
                _buildAppointmentPreviewCard(appt)),
            const SizedBox(height: 20),
          ],

          // High Risk Alerts
          if (highRiskAlerts.isNotEmpty) ...[
            const Text(
              '🚨 High Risk Students Need Attention',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold, color: Colors.red),
            ),
            const SizedBox(height: 12),
            ...highRiskAlerts.take(3).map((student) =>
                _buildHighRiskCard(student)),
          ],
        ],
      ),
    );
  }

  // ============================================================================
  // STUDENTS TAB
  // ============================================================================
  Widget _buildStudentsTab() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: assignedStudents.length,
      itemBuilder: (context, index) {
        final student = assignedStudents[index];
        return _buildStudentCard(student);
      },
    );
  }

  // ============================================================================
  // MEETINGS TAB
  // ============================================================================
  Widget _buildMeetingsTab() {
    final upcoming = appointments.where((a) =>
    a['status'] == 'Scheduled' || a['status'] == 'Pending').toList();
    final completed = appointments
        .where((a) => a['status'] == 'Completed')
        .toList();
    final cancelled = appointments
        .where((a) => a['status'] == 'Cancelled')
        .toList();

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Completed'),
              Tab(text: 'Cancelled'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildAppointmentsList(upcoming, isUpcoming: true),
                _buildAppointmentsList(completed, isUpcoming: false),
                _buildAppointmentsList(cancelled, isUpcoming: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentsList(List<dynamic> appts,
      {required bool isUpcoming}) {
    if (appts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No ${isUpcoming ? 'upcoming' : ''} appointments',
                style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: appts.length,
      itemBuilder: (context, index) =>
          _buildAppointmentDetailCard(appts[index]),
    );
  }

  // ============================================================================
  // REFERRALS TAB (Internal)
  // ============================================================================
  Widget _buildReferralsTab() {
    final active = referrals.where((r) =>
    r['status'] == 'Active' || r['status'] == 'Pending').toList();
    final resolved = referrals.where((r) =>
    r['status'] == 'Resolved' || r['status'] == 'Closed').toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Active'),
              Tab(text: 'Resolved'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildReferralsList(active, isActive: true),
                _buildReferralsList(resolved, isActive: false),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReferralsList(List<dynamic> refs, {required bool isActive}) {
    if (refs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(isActive ? 'No active referrals' : 'No resolved referrals',
                style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: refs.length,
      itemBuilder: (context, index) => _buildReferralDetailCard(refs[index]),
    );
  }

  // ============================================================================
  // EXTERNAL REFERRALS TAB
  // ============================================================================
  Widget _buildExternalReferralsTab() {
    final awaitingProf = externalReferrals.where((er) =>
    er['status'] == 'Advisor_Initiated').toList();
    final awaitingStudent = externalReferrals.where((er) =>
    er['status'] == 'Professional_Available').toList();
    final confirmed = externalReferrals.where((er) =>
    er['status'] == 'Confirmed' || er['status'] == 'Completed').toList();

    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: 'Awaiting Prof (${awaitingProf.length})'),
              Tab(text: 'Awaiting Student (${awaitingStudent.length})'),
              Tab(text: 'Confirmed (${confirmed.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildExternalReferralsList(
                    awaitingProf, 'Awaiting Professional Response'),
                _buildExternalReferralsList(
                    awaitingStudent, 'Awaiting Student Confirmation'),
                _buildExternalReferralsList(confirmed, 'Confirmed Sessions'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExternalReferralsList(List<dynamic> referrals,
      String emptyMessage) {
    if (referrals.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.medical_services, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(emptyMessage, style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: referrals.length,
      itemBuilder: (context, index) =>
          _buildExternalReferralDetailCard(referrals[index]),
    );
  }

  // ============================================================================
  // PROFILE TAB
  // ============================================================================
  Widget _buildProfileTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundColor: Colors.teal,
            child: Text(
              widget.advisorName.substring(0, 1),
              style: const TextStyle(fontSize: 40,
                  color: Colors.white,
                  fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),
          Text(widget.advisorName, style: const TextStyle(
              fontSize: 24, fontWeight: FontWeight.bold)),
          Text(widget.department,
              style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
          const SizedBox(height: 24),
          _buildProfileCard('Expertise', widget.expertise, Icons.psychology),
          _buildProfileCard('Office', widget.officeLocation, Icons.location_on),
          _buildProfileCard('Hours', widget.availability, Icons.schedule),
          _buildProfileCard(
              'Total Students', '${assignedStudents.length}', Icons.people),
          _buildProfileCard('Upcoming Meetings', '${appointments
              .where((a) => a['status'] == 'Scheduled')
              .length}', Icons.calendar_today),
          _buildProfileCard('External Referrals', '${externalReferrals.length}',
              Icons.medical_services),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // CARD BUILDERS
  // ============================================================================
  Widget _buildWelcomeCard() {
    return Card(
      color: Colors.teal.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: Colors.teal,
              child: Text(
                widget.advisorName.substring(0, 1),
                style: const TextStyle(fontSize: 24,
                    color: Colors.white,
                    fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Welcome back,', style: TextStyle(
                      fontSize: 14, color: Colors.grey.shade600)),
                  Text(widget.advisorName, style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold)),
                  Text(widget.department, style: TextStyle(
                      fontSize: 14, color: Colors.teal.shade700)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon,
      Color color) {
    return Expanded(
      child: Card(
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(
                  fontSize: 24, fontWeight: FontWeight.bold)),
              Text(title, textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildStudentCard(dynamic student) {
    final riskLevel = student['overall_level'] ?? 'Unknown';
    final isHighRisk = student['is_high_risk'] == true;
    final Color riskColor = _getRiskColor(riskLevel);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: InkWell(
        onTap: () => _viewStudentDetails(student['arid_no']),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: riskColor.withOpacity(0.15),
                    child: Text(student['first_name']?.substring(0, 1) ?? '?',
                        style: TextStyle(color: riskColor)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(student['student_name'] ?? 'Unknown',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text('${student['arid_no']} • ${student['department']}'),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: riskColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: riskColor),
                    ),
                    child: Text(riskLevel, style: TextStyle(color: riskColor,
                        fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ),

              // Mental health stats
              if (student['latest_session'] != null) ...[
                const Divider(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMiniStat('Stress',
                        '${student['stress_percent']?.toStringAsFixed(0) ?? 0}%', Colors.orange),
                    _buildMiniStat('Anxiety',
                        '${student['anxiety_percent']?.toStringAsFixed(0) ?? 0}%', Colors.blue),
                    _buildMiniStat('Depression',
                        '${student['depression_percent']?.toStringAsFixed(0) ?? 0}%', Colors.purple),
                  ],
                ),
              ],

              // High risk warning
              if (isHighRisk)
                Container(
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning, color: Colors.red.shade700, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                            'High risk - Schedule urgent meeting or external referral',
                            style: TextStyle(color: Colors.red.shade700, fontSize: 12)),
                      ),
                    ],
                  ),
                ),

              // Action buttons - Row 1
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _quickScheduleMeeting(student),
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: const Text('Meet', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _createReferralForStudent(student),
                      icon: const Icon(Icons.assignment, size: 16),
                      label: const Text('Refer', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _initiateExternalReferral(student),
                      icon: const Icon(Icons.medical_services, size: 16, color: Colors.purple),
                      label: const Text('External',
                          style: TextStyle(fontSize: 12, color: Colors.purple)),
                    ),
                  ),
                ],
              ),

              // Action buttons - Row 2
              Row(
                children: [
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _viewStudentDetails(student['arid_no']),
                      icon: const Icon(Icons.visibility, size: 16),
                      label: const Text('View', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => StudentFeedbackHistoryScreen(
                              studentAridNo: student['arid_no'],
                              studentName: student['student_name'] ?? 'Unknown',
                              userRole: 'advisor',
                              userId: int.parse(widget.advisorId),
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.psychology, size: 16, color: Colors.purple),
                      label: const Text('expert comment',
                          style: TextStyle(fontSize: 12, color: Colors.purple)),
                    ),
                  ),
                  // Inside _buildStudentCard, in the second Row of action buttons:
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => StudentCardScreen(
                            studentAridNo: student['arid_no'],
                            studentName: student['student_name'] ?? 'Unknown',
                            userRole: 'advisor',
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.credit_card, size: 16, color: Colors.deepPurple),
                      label: const Text('Student Card', style: TextStyle(fontSize: 12, color: Colors.deepPurple)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _buildHighRiskCard(dynamic student) {
    return Card(
      color: Colors.red.shade50,
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        leading: const Icon(Icons.warning, color: Colors.red),
        title: Text(student['student_name'],
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
            '${student['arid_no']} • Last: ${student['last_assessment_date']
                ?.toString()
                .split('T')[0] ?? 'Unknown'}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _quickScheduleMeeting(student),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red),
                        icon: const Icon(Icons.calendar_today),
                        label: const Text('Schedule Meeting'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _initiateExternalReferral(student),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.purple),
                        icon: const Icon(Icons.medical_services),
                        label: const Text('External Referral'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => StudentFeedbackHistoryScreen(
                            studentAridNo: student['arid_no'],
                            studentName: student['student_name'] ?? 'Unknown',
                            userRole: 'advisor',
                            userId: int.parse(widget.advisorId),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.history, color: Colors.purple),
                    label: const Text('Expert comment', style: TextStyle(color: Colors.purple)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentPreviewCard(dynamic appt) {
    final date = DateTime.parse(appt['appointment_date']);
    final isPending = appt['status'] == 'Pending';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isPending ? Colors.orange.shade100 : Colors.teal
              .shade100,
          child: Icon(Icons.calendar_today,
              color: isPending ? Colors.orange : Colors.teal, size: 20),
        ),
        title: Text(appt['student_name'] ?? 'Unknown'),
        subtitle: Text(
            '${date.day}/${date.month}/${date.year} at ${date.hour}:${date
                .minute.toString().padLeft(2, '0')}'),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isPending ? Colors.orange.shade50 : Colors.teal.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            appt['status'],
            style: TextStyle(
              color: isPending ? Colors.orange.shade700 : Colors.teal.shade700,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppointmentDetailCard(dynamic appt) {
    final date = DateTime.parse(appt['appointment_date']);
    final mentalHealth = appt['mental_health_status'] ?? {};

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 3,
      child: ExpansionTile(
        leading: _getStatusIcon(appt['status']),
        title: Text(appt['student_name'] ?? 'Unknown'),
        subtitle: Text(
            '${date.day}/${date.month}/${date.year} at ${date.hour}:${date
                .minute.toString().padLeft(2, '0')}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mentalHealth.isNotEmpty) ...[
                  const Text('Mental Health Status:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _getSeverityColor(mentalHealth['severity'])
                          .withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Severity: ${mentalHealth['severity'] ??
                                'Unknown'}'),
                            Text('Session ${mentalHealth['session_number'] ??
                                'N/A'}'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (mentalHealth['stress_percent'] ?? 0) / 100,
                          backgroundColor: Colors.grey.shade200,
                          valueColor: const AlwaysStoppedAnimation(Colors
                              .orange),
                        ),
                        Text('Stress: ${mentalHealth['stress_percent']
                            ?.toStringAsFixed(1) ?? 0}%'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (appt['student_concerns'] != null && appt['student_concerns']
                    .toString()
                    .isNotEmpty) ...[
                  const Text('Student Concerns:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(appt['student_concerns']),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    if (appt['status'] == 'Scheduled' ||
                        appt['status'] == 'Pending')
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _completeAppointment(appt),
                          icon: const Icon(Icons.check),
                          label: const Text('Complete & Add Feedback'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green),
                        ),
                      ),
                    if (appt['status'] == 'Scheduled') ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _cancelAppointment(appt['appointment_id']),
                        icon: const Icon(Icons.cancel, color: Colors.red),
                        label: const Text(
                            'Cancel', style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReferralDetailCard(dynamic referral) {
    final mentalHealth = referral['mental_health_context'] ?? {};

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 3,
      child: ExpansionTile(
        leading: _getReferralStatusIcon(referral['status']),
        title: Text(referral['student_name'] ?? 'Unknown'),
        subtitle: Text(
            '${referral['issue_category']} • ${referral['referral_date']
                ?.toString()
                .split('T')[0]}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mentalHealth.isNotEmpty) ...[
                  const Text('Assessment Context:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _getSeverityColor(mentalHealth['severity'])
                          .withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Severity: ${mentalHealth['severity'] ??
                            'Unknown'}'),
                        Text('Stress: ${mentalHealth['stress_percent']
                            ?.toStringAsFixed(1) ?? 0}%'),
                        Text('Anxiety: ${mentalHealth['anxiety_percent']
                            ?.toStringAsFixed(1) ?? 0}%'),
                        Text('Depression: ${mentalHealth['depression_percent']
                            ?.toStringAsFixed(1) ?? 0}%'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text('Referral Reason:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(referral['referral_reason'] ?? 'No reason provided'),
                const SizedBox(height: 16),
                if (referral['advisor_notes'] != null) ...[
                  const Text('Support Notes:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(referral['advisor_notes']),
                  ),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    if (referral['status'] == 'Active' ||
                        referral['status'] == 'Pending')
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _addReferralFeedback(referral),
                          icon: const Icon(Icons.feedback),
                          label: const Text('Add Support Feedback'),
                        ),
                      ),
                    const SizedBox(width: 8),
                    if (referral['status'] == 'Active')
                      OutlinedButton.icon(
                        onPressed: () =>
                            _resolveReferral(referral['referral_id']),
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Mark Resolved'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExternalReferralDetailCard(dynamic er) {
    final mentalHealth = er['mental_health_context'] ?? {};
    final isAwaitingProf = er['status'] == 'Advisor_Initiated';
    final isAwaitingStudent = er['status'] == 'Professional_Available';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 3,
      color: isAwaitingProf ? Colors.orange.shade50 : isAwaitingStudent ? Colors
          .green.shade50 : Colors.grey.shade50,
      child: ExpansionTile(
        leading: _getExternalStatusIcon(er['status']),
        title: Text(er['student_name'] ?? 'Unknown'),
        subtitle: Text('${er['professional_name']} • ${er['issue_category']}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getExternalStatusColor(er['status']).withOpacity(
                        0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: _getExternalStatusColor(er['status'])),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isAwaitingProf ? Icons.pending : isAwaitingStudent
                            ? Icons.check_circle
                            : Icons.done_all,
                        color: _getExternalStatusColor(er['status']),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isAwaitingProf
                              ? 'Waiting for professional to propose time'
                              : isAwaitingStudent
                              ? 'Professional proposed: ${er['professional_proposed_date']
                              ?.toString()
                              .split('T')[0]}'
                              : 'Session confirmed for: ${er['final_session_date']
                              ?.toString()
                              .split('T')[0]}',
                          style: TextStyle(
                            color: _getExternalStatusColor(er['status']),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                const Text('Professional Details:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.person),
                  title: Text('${er['professional_name']}'),
                  subtitle: Text(
                      '${er['professional_designation']} • ${er['clinic_name']}'),
                ),
                const SizedBox(height: 12),

                if (mentalHealth.isNotEmpty) ...[
                  const Text('Mental Health Context:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _getSeverityColor(mentalHealth['severity'])
                          .withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Severity: ${mentalHealth['severity'] ??
                            'Unknown'}'),
                        Text('Stress: ${mentalHealth['stress_percent']
                            ?.toStringAsFixed(1) ?? 0}%'),
                        Text('Anxiety: ${mentalHealth['anxiety_percent']
                            ?.toStringAsFixed(1) ?? 0}%'),
                        Text('Depression: ${mentalHealth['depression_percent']
                            ?.toStringAsFixed(1) ?? 0}%'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                const Text('Referral Reason:',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text(er['referral_reason'] ?? 'No reason provided'),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: er['urgency_level'] == 'Crisis'
                        ? Colors.red.shade100
                        : er['urgency_level'] == 'Urgent'
                        ? Colors.orange.shade100
                        : Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Urgency: ${er['urgency_level']}',
                    style: TextStyle(
                      color: er['urgency_level'] == 'Crisis'
                          ? Colors.red.shade700
                          : er['urgency_level'] == 'Urgent'
                          ? Colors.orange.shade700
                          : Colors.blue.shade700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                if (isAwaitingProf) ...[
                  const SizedBox(height: 16),
                  const Text(
                      'Professional has not yet responded with available time slots.',
                      style: TextStyle(
                          fontStyle: FontStyle.italic, color: Colors.grey)),
                ],

                // ↓↓↓ ADDED: View Psychological History button ↓↓↓
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => StudentFeedbackHistoryScreen(
                          studentAridNo: er['student_arid_no'] ?? '',
                          studentName: er['student_name'] ?? 'Unknown',
                          userRole: 'advisor',
                          userId: int.parse(widget.advisorId),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history, color: Colors.purple),
                  label: const Text('View Psychological History', style: TextStyle(color: Colors.purple)),
                ),
                // ↑↑↑ END ADDED ↑↑↑

              ],
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildProfileCard(String title, String value, IconData icon) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: Colors.teal),
        title: Text(
            title, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        subtitle: Text(value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(
            fontSize: 14, fontWeight: FontWeight.bold, color: color)),
        Text(
            label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text('Error: $errorMessage'),
          ElevatedButton.icon(
            onPressed: _loadAllData,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // REMEDY DIALOGS (NEW)
  // ============================================================================
  Future<void> _showCreateRemedyDialog() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final durationController = TextEditingController(text: '15');
    final resourceController = TextEditingController();
    final imageController = TextEditingController();

    String remedyType = 'Exercise';
    String targetDisease = 'Stress';
    String targetSeverity = 'Low';
    String? selectedSubCategory;

    final remedyTypes = ['Exercise', 'Meditation', 'Breathing', 'Counseling',
      'Journaling', 'Sleep Hygiene', 'Social', 'Other'];
    final diseases = ['Stress', 'Anxiety', 'Depression', 'General'];
    final severities = ['Low', 'Moderate', 'High'];

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: const Row(
                    children: [
                      Icon(Icons.healing, color: Colors.green),
                      SizedBox(width: 8),
                      Text('Add New Remedy'),
                    ],
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: titleController,
                          decoration: const InputDecoration(
                            labelText: 'Title *',
                            hintText: 'e.g., Morning Meditation Routine',
                            prefixIcon: Icon(Icons.title),
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: descriptionController,
                          decoration: const InputDecoration(
                            labelText: 'Description *',
                            hintText: 'Detailed instructions for the remedy',
                            prefixIcon: Icon(Icons.description),
                          ),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: remedyType,
                          decoration: const InputDecoration(
                            labelText: 'Remedy Type *',
                            prefixIcon: Icon(Icons.category),
                          ),
                          items: remedyTypes.map((type) =>
                              DropdownMenuItem(value: type, child: Text(type))
                          ).toList(),
                          onChanged: (v) =>
                              setDialogState(() => remedyType = v!),
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: targetDisease,
                          decoration: const InputDecoration(
                            labelText: 'Target Disease *',
                            prefixIcon: Icon(Icons.coronavirus_outlined),
                          ),
                          items: diseases.map((d) =>
                              DropdownMenuItem(value: d, child: Text(d))
                          ).toList(),
                          onChanged: (v) =>
                              setDialogState(() => targetDisease = v!),
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: targetSeverity,
                          decoration: const InputDecoration(
                            labelText: 'Target Severity *',
                            prefixIcon: Icon(Icons.warning_amber),
                          ),
                          items: severities.map((s) =>
                              DropdownMenuItem(value: s, child: Text(s))
                          ).toList(),
                          onChanged: (v) =>
                              setDialogState(() => targetSeverity = v!),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: durationController,
                          decoration: const InputDecoration(
                            labelText: 'Duration (minutes) *',
                            prefixIcon: Icon(Icons.timer),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 12),

                        if (subCategories.isNotEmpty)
                          DropdownButtonFormField<String?>(
                            value: selectedSubCategory,
                            decoration: const InputDecoration(
                              labelText: 'Linked Sub-Category (Optional)',
                              prefixIcon: Icon(Icons.link),
                              hintText: 'Select a sub-category',
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                  value: null, child: Text('None')),
                              ...subCategories.map<DropdownMenuItem<String?>>((
                                  sc) =>
                                  DropdownMenuItem<String?>(
                                    value: sc['Sub_Category_Code'] as String,
                                    child: Text(
                                        '${sc['Sub_Category_Code']} - ${sc['Sub_Category_Name']}'),
                                  )).toList(),
                            ],
                            onChanged: (v) =>
                                setDialogState(() => selectedSubCategory = v),
                          ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: resourceController,
                          decoration: const InputDecoration(
                            labelText: 'Resource Link (Optional)',
                            hintText: 'https://...',
                            prefixIcon: Icon(Icons.link),
                          ),
                          keyboardType: TextInputType.url,
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: imageController,
                          decoration: const InputDecoration(
                            labelText: 'Image Path (Optional)',
                            hintText: 'assets/images/... or URL',
                            prefixIcon: Icon(Icons.image),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green),
                      onPressed: (titleController.text.isNotEmpty &&
                          descriptionController.text.isNotEmpty)
                          ? () async {
                        Navigator.pop(context);
                        await _submitRemedy(
                          title: titleController.text,
                          description: descriptionController.text,
                          remedyType: remedyType,
                          targetDisease: targetDisease,
                          targetSeverity: targetSeverity,
                          durationMinutes: int.tryParse(
                              durationController.text) ?? 15,
                          linkedSubCategory: selectedSubCategory,
                          resourceLink: resourceController.text,
                          imagePath: imageController.text,
                        );
                      }
                          : null,
                      icon: const Icon(Icons.save, color: Colors.white),
                      label: const Text(
                          'Save Remedy', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _showEditRemedyDialog(dynamic remedy) async {
    final titleController = TextEditingController(text: remedy['Title'] ?? '');
    final descriptionController = TextEditingController(
        text: remedy['Description'] ?? '');
    final durationController = TextEditingController(
        text: '${remedy['Duration_Minutes'] ?? 15}');
    final resourceController = TextEditingController(
        text: remedy['Resource_Link'] ?? '');
    final imageController = TextEditingController(
        text: remedy['Image_Path'] ?? '');

    String remedyType = remedy['Remedy_Type'] ?? 'Exercise';
    String targetDisease = remedy['Target_Disease'] ?? 'Stress';
    String targetSeverity = remedy['Target_Severity'] ?? 'Low';
    String? selectedSubCategory = remedy['Linked_Sub_Category_ID'];
    bool isActive = remedy['Is_Active'] == 1 || remedy['Is_Active'] == true;

    final remedyTypes = ['Exercise', 'Meditation', 'Breathing', 'Counseling',
      'Journaling', 'Sleep Hygiene', 'Social', 'Other'];
    final diseases = ['Stress', 'Anxiety', 'Depression', 'General'];
    final severities = ['Low', 'Moderate', 'High'];

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: const Row(
                    children: [
                      Icon(Icons.edit, color: Colors.orange),
                      SizedBox(width: 8),
                      Text('Edit Remedy'),
                    ],
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: titleController,
                          decoration: const InputDecoration(
                            labelText: 'Title *',
                            prefixIcon: Icon(Icons.title),
                          ),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: descriptionController,
                          decoration: const InputDecoration(
                            labelText: 'Description *',
                            prefixIcon: Icon(Icons.description),
                          ),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: remedyType,
                          decoration: const InputDecoration(
                            labelText: 'Remedy Type *',
                            prefixIcon: Icon(Icons.category),
                          ),
                          items: remedyTypes.map((type) =>
                              DropdownMenuItem(value: type, child: Text(type))
                          ).toList(),
                          onChanged: (v) =>
                              setDialogState(() => remedyType = v!),
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: targetDisease,
                          decoration: const InputDecoration(
                            labelText: 'Target Disease *',
                            prefixIcon: Icon(Icons.coronavirus_outlined),
                          ),
                          items: diseases.map((d) =>
                              DropdownMenuItem(value: d, child: Text(d))
                          ).toList(),
                          onChanged: (v) =>
                              setDialogState(() => targetDisease = v!),
                        ),
                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          value: targetSeverity,
                          decoration: const InputDecoration(
                            labelText: 'Target Severity *',
                            prefixIcon: Icon(Icons.warning_amber),
                          ),
                          items: severities.map((s) =>
                              DropdownMenuItem(value: s, child: Text(s))
                          ).toList(),
                          onChanged: (v) =>
                              setDialogState(() => targetSeverity = v!),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: durationController,
                          decoration: const InputDecoration(
                            labelText: 'Duration (minutes) *',
                            prefixIcon: Icon(Icons.timer),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                        const SizedBox(height: 12),

                        if (subCategories.isNotEmpty)
                          DropdownButtonFormField<String?>(
                            value: selectedSubCategory,
                            decoration: const InputDecoration(
                              labelText: 'Linked Sub-Category (Optional)',
                              prefixIcon: Icon(Icons.link),
                              hintText: 'Select a sub-category',
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                  value: null, child: Text('None')),
                              ...subCategories.map<DropdownMenuItem<String?>>((
                                  sc) =>
                                  DropdownMenuItem<String?>(
                                    value: sc['Sub_Category_Code'] as String,
                                    child: Text(
                                        '${sc['Sub_Category_Code']} - ${sc['Sub_Category_Name']}'),
                                  )).toList(),
                            ],
                            onChanged: (v) =>
                                setDialogState(() => selectedSubCategory = v),
                          ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: resourceController,
                          decoration: const InputDecoration(
                            labelText: 'Resource Link (Optional)',
                            prefixIcon: Icon(Icons.link),
                          ),
                          keyboardType: TextInputType.url,
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: imageController,
                          decoration: const InputDecoration(
                            labelText: 'Image Path (Optional)',
                            prefixIcon: Icon(Icons.image),
                          ),
                        ),
                        const SizedBox(height: 12),

                        SwitchListTile(
                          title: const Text('Active'),
                          subtitle: const Text('Enable or disable this remedy'),
                          value: isActive,
                          onChanged: (v) => setDialogState(() => isActive = v),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange),
                      onPressed: (titleController.text.isNotEmpty &&
                          descriptionController.text.isNotEmpty)
                          ? () async {
                        Navigator.pop(context);
                        await _updateRemedy(
                          remedyId: remedy['Remedy_ID'],
                          title: titleController.text,
                          description: descriptionController.text,
                          remedyType: remedyType,
                          targetDisease: targetDisease,
                          targetSeverity: targetSeverity,
                          durationMinutes: int.tryParse(
                              durationController.text) ?? 15,
                          linkedSubCategory: selectedSubCategory,
                          resourceLink: resourceController.text,
                          imagePath: imageController.text,
                          isActive: isActive,
                        );
                      }
                          : null,
                      icon: const Icon(Icons.save, color: Colors.white),
                      label: const Text('Update Remedy',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _submitRemedy({
    required String title,
    required String description,
    required String remedyType,
    required String targetDisease,
    required String targetSeverity,
    required int durationMinutes,
    String? linkedSubCategory,
    required String resourceLink,
    required String imagePath,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/remedies/create'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'title': title,
          'description': description,
          'remedy_type': remedyType,
          'target_disease': targetDisease,
          'target_severity': targetSeverity,
          'duration_minutes': durationMinutes,
          'linked_sub_category_id': linkedSubCategory,
          'resource_link': resourceLink,
          'image_path': imagePath,
          'is_active': true,
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ ${data['message']}'),
            backgroundColor: Colors.green,
          ),
        );
        _loadRemedies();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['error'] ?? 'Failed to create remedy')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _updateRemedy({
    required int remedyId,
    required String title,
    required String description,
    required String remedyType,
    required String targetDisease,
    required String targetSeverity,
    required int durationMinutes,
    String? linkedSubCategory,
    required String resourceLink,
    required String imagePath,
    required bool isActive,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/remedies/$remedyId'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'title': title,
          'description': description,
          'remedy_type': remedyType,
          'target_disease': targetDisease,
          'target_severity': targetSeverity,
          'duration_minutes': durationMinutes,
          'linked_sub_category_id': linkedSubCategory,
          'resource_link': resourceLink,
          'image_path': imagePath,
          'is_active': isActive,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ ${data['message']}'),
            backgroundColor: Colors.orange,
          ),
        );
        _loadRemedies();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['error'] ?? 'Failed to update remedy')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _deleteRemedy(int remedyId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('Delete Remedy?'),
            content: const Text(
                'This action cannot be undone. The remedy will be permanently removed.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                    'Delete', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        final response = await http.delete(
          Uri.parse('$baseUrl/api/remedies/$remedyId'),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('🗑️ Remedy deleted successfully'),
              backgroundColor: Colors.red,
            ),
          );
          _loadRemedies();
        } else {
          final data = json.decode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data['error'] ?? 'Failed to delete remedy')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _assignRemedyToStudent(dynamic remedy) async {
    final student = await _showStudentSelector();
    if (student == null) return;

    final notesController = TextEditingController();
    DateTime? dueDate;

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: Text('Assign "${remedy['Title']}"'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person),
                          title: Text(student['student_name']),
                          subtitle: Text(student['arid_no']),
                        ),
                        const Divider(),
                        ListTile(
                          title: const Text('Due Date (Optional)'),
                          subtitle: Text(dueDate != null
                              ? '${dueDate!.day}/${dueDate!.month}/${dueDate!
                              .year}'
                              : 'Tap to select'),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now().add(
                                  const Duration(days: 7)),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                  const Duration(days: 90)),
                            );
                            if (date != null) setDialogState(() =>
                            dueDate = date);
                          },
                        ),
                        TextField(
                          controller: notesController,
                          decoration: const InputDecoration(
                            labelText: 'Notes for Student',
                            hintText: 'Any specific instructions...',
                          ),
                          maxLines: 3,
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal),
                      onPressed: () async {
                        Navigator.pop(context);
                        await _submitAssignRemedy(
                          remedyId: remedy['Remedy_ID'],
                          studentArid: student['arid_no'],
                          dueDate: dueDate,
                          notes: notesController.text,
                        );
                      },
                      icon: const Icon(Icons.send, color: Colors.white),
                      label: const Text(
                          'Assign', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _submitAssignRemedy({
    required int remedyId,
    required String studentArid,
    DateTime? dueDate,
    required String notes,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/remedies/assign'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'remedy_id': remedyId,
          'student_arid_no': studentArid,
          'advisor_id': int.parse(widget.advisorId),
          'due_date': dueDate?.toIso8601String(),
          'notes': notes,
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ ${data['message']}'),
            backgroundColor: Colors.teal,
          ),
        );
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['error'] ?? 'Failed to assign remedy')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  void _openResourceLink(String url) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Open: $url')),
    );
  }

  // ============================================================================
  // HELPER METHODS
  // ============================================================================
  Color _getRiskColor(String? level) {
    switch (level?.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'moderate':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  Color _getSeverityColor(String? severity) {
    switch (severity?.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'moderate':
        return Colors.orange;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  Color _getExternalStatusColor(String? status) {
    switch (status) {
      case 'Advisor_Initiated':
        return Colors.orange;
      case 'Pending_Professional_Confirmation':
        return Colors.orange;
      case 'Professional_Available':
        return Colors.green;
      case 'Confirmed':
        return Colors.blue;
      case 'Completed':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  Widget _getStatusIcon(String status) {
    switch (status) {
      case 'Scheduled':
        return const Icon(Icons.event_available, color: Colors.teal);
      case 'Pending':
        return const Icon(Icons.pending, color: Colors.orange);
      case 'Completed':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'Cancelled':
        return const Icon(Icons.cancel, color: Colors.red);
      default:
        return const Icon(Icons.event, color: Colors.grey);
    }
  }

  Widget _getReferralStatusIcon(String status) {
    switch (status) {
      case 'Active':
        return const Icon(Icons.priority_high, color: Colors.red);
      case 'Pending':
        return const Icon(Icons.pending, color: Colors.orange);
      case 'Resolved':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'Closed':
        return const Icon(Icons.done_all, color: Colors.grey);
      default:
        return const Icon(Icons.assignment, color: Colors.grey);
    }
  }

  Widget _getExternalStatusIcon(String status) {
    switch (status) {
      case 'Advisor_Initiated':
        return const Icon(Icons.send, color: Colors.orange);
      case 'Pending_Professional_Confirmation':
        return const Icon(Icons.pending, color: Colors.orange);
      case 'Professional_Available':
        return const Icon(Icons.check_circle, color: Colors.green);
      case 'Confirmed':
        return const Icon(Icons.event_available, color: Colors.blue);
      case 'Completed':
        return const Icon(Icons.done_all, color: Colors.grey);
      default:
        return const Icon(Icons.medical_services, color: Colors.grey);
    }
  }

  // ============================================================================
  // NAVIGATION & ACTIONS
  // ============================================================================
  void _viewStudentDetails(String aridNo) {
    final student = assignedStudents.firstWhere(
          (s) => s['arid_no'] == aridNo,
      orElse: () => {'student_name': 'Student'},
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            StudentDashboardScreen(
              aridNo: aridNo,
              studentName: student['student_name'],
            ),
      ),
    );
  }

  void _showAlertsDialog() {
    showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('High Risk Alerts'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: highRiskAlerts.length,
                itemBuilder: (context, index) {
                  final alert = highRiskAlerts[index];
                  return ListTile(
                    leading: const Icon(Icons.warning, color: Colors.red),
                    title: Text(alert['student_name']),
                    subtitle: Text('Risk: ${alert['overall_level']}'),
                    onTap: () {
                      Navigator.pop(context);
                      _showHighRiskActionDialog(alert);
                    },
                  );
                },
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context),
                  child: const Text('Close')),
            ],
          ),
    );
  }

  void _showHighRiskActionDialog(dynamic student) {
    showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: Text('High Risk: ${student['student_name']}'),
            content: const Text(
                'This student shows high risk indicators. What action would you like to take?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _quickScheduleMeeting(student);
                },
                icon: const Icon(Icons.calendar_today),
                label: const Text('Schedule Meeting'),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _initiateExternalReferral(student);
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                icon: const Icon(Icons.medical_services),
                label: const Text('External Referral'),
              ),
            ],
          ),
    );
  }

  // ============================================================================
  // MEETING DIALOGS
  // ============================================================================
  Future<void> _showScheduleMeetingDialog() async {
    final student = await _showStudentSelector();
    if (student == null) return;
    _showMeetingScheduler(student);
  }

  Future<void> _quickScheduleMeeting(dynamic student) async {
    _showMeetingScheduler(student);
  }

  Future<dynamic> _showStudentSelector() async {
    dynamic selectedStudent;
    await showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('Select Student'),
            content: SizedBox(
              width: double.maxFinite,
              height: 300,
              child: ListView.builder(
                itemCount: assignedStudents.length,
                itemBuilder: (context, index) {
                  final s = assignedStudents[index];
                  return ListTile(
                    title: Text(s['student_name']),
                    subtitle: Text(s['arid_no']),
                    onTap: () {
                      selectedStudent = s;
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ),
    );
    return selectedStudent;
  }

  Future<void> _showMeetingScheduler(dynamic student) async {
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
    final durationController = TextEditingController(text: '30');
    final notesController = TextEditingController();
    final concernsController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: Text('Schedule with ${student['student_name']}'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          title: const Text('Date'),
                          subtitle: Text(selectedDate != null
                              ? '${selectedDate!.day}/${selectedDate!
                              .month}/${selectedDate!.year}'
                              : 'Tap to select'),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now().add(
                                  const Duration(days: 1)),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                  const Duration(days: 30)),
                            );
                            if (date != null) setDialogState(() =>
                            selectedDate = date);
                          },
                        ),
                        ListTile(
                          title: const Text('Time'),
                          subtitle: Text(selectedTime != null
                              ? '${selectedTime!.hour}:${selectedTime!.minute
                              .toString().padLeft(2, '0')}'
                              : 'Tap to select'),
                          trailing: const Icon(Icons.access_time),
                          onTap: () async {
                            final time = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.now(),
                            );
                            if (time != null) setDialogState(() =>
                            selectedTime = time);
                          },
                        ),
                        TextField(
                          controller: durationController,
                          decoration: const InputDecoration(
                              labelText: 'Duration (minutes)'),
                          keyboardType: TextInputType.number,
                        ),
                        TextField(
                          controller: notesController,
                          decoration: const InputDecoration(
                              labelText: 'Meeting Notes'),
                          maxLines: 2,
                        ),
                        TextField(
                          controller: concernsController,
                          decoration: const InputDecoration(
                              labelText: 'Student Concerns to Address'),
                          maxLines: 2,
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: selectedDate != null && selectedTime != null
                          ? () async {
                        final dateTime = DateTime(
                          selectedDate!.year,
                          selectedDate!.month,
                          selectedDate!.day,
                          selectedTime!.hour,
                          selectedTime!.minute,
                        );

                        await _scheduleMeeting(
                          studentArid: student['arid_no'],
                          dateTime: dateTime,
                          duration: int.tryParse(durationController.text) ?? 30,
                          notes: notesController.text,
                          concerns: concernsController.text,
                        );

                        Navigator.pop(context);
                      }
                          : null,
                      child: const Text('Schedule'),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _scheduleMeeting({
    required String studentArid,
    required DateTime dateTime,
    required int duration,
    required String notes,
    required String concerns,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/advisor/appointments/schedule'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'student_arid_no': studentArid,
          'advisor_id': int.parse(widget.advisorId),
          'appointment_date': dateTime.toIso8601String(),
          'duration_minutes': duration,
          'notes': notes,
          'student_concerns': concerns,
        }),
      );

      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Meeting scheduled successfully')),
        );
        _loadAppointments();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to schedule')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _completeAppointment(dynamic appt) async {
    final feedbackController = TextEditingController();
    final recommendationsController = TextEditingController();
    bool followUpNeeded = false;
    bool notImproving = false;

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: const Text('Complete Meeting & Add Feedback'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Student: ${appt['student_name']}'),
                        const Divider(),
                        TextField(
                          controller: feedbackController,
                          decoration: const InputDecoration(
                            labelText: 'Meeting Feedback',
                            hintText: 'What was discussed? How did the student respond?',
                          ),
                          maxLines: 4,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: recommendationsController,
                          decoration: const InputDecoration(
                            labelText: 'Recommendations',
                            hintText: 'Next steps, resources suggested, etc.',
                          ),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 16),
                        CheckboxListTile(
                          title: const Text('Follow-up meeting needed?'),
                          value: followUpNeeded,
                          onChanged: (v) =>
                              setDialogState(() => followUpNeeded = v ?? false),
                        ),
                        CheckboxListTile(
                          title: const Text(
                              'Student not improving - External referral needed?'),
                          subtitle: const Text(
                              'Refer to psychiatrist/psychologist',
                              style: TextStyle(fontSize: 12)),
                          value: notImproving,
                          activeColor: Colors.purple,
                          onChanged: (v) =>
                              setDialogState(() => notImproving = v ?? false),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);

                        try {
                          final response = await http.post(
                            Uri.parse(
                                '$baseUrl/api/advisor/appointments/${appt['appointment_id']}/feedback'),
                            headers: {'Content-Type': 'application/json'},
                            body: json.encode({
                              'feedback': feedbackController.text,
                              'recommendations': recommendationsController.text,
                              'follow_up_needed': followUpNeeded,
                            }),
                          );

                          if (response.statusCode == 200) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text(
                                  'Meeting completed and feedback saved')),
                            );
                            _loadAppointments();

                            if (notImproving) {
                              final student = assignedStudents.firstWhere(
                                    (s) =>
                                s['arid_no'] == appt['student_arid_no'],
                                orElse: () =>
                                {
                                  'student_name': appt['student_name'],
                                  'arid_no': appt['student_arid_no']
                                },
                              );
                              _initiateExternalReferral(student);
                            }
                          }
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
                        }
                      },
                      child: const Text('Save & Complete'),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _cancelAppointment(int appointmentId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('Cancel Meeting?'),
            content: const Text('This action cannot be undone.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false),
                  child: const Text('No')),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text('Cancel Meeting'),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        final response = await http.post(
          Uri.parse('$baseUrl/api/advisor/appointments/$appointmentId/update'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'status': 'Cancelled'}),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Meeting cancelled')),
          );
          _loadAppointments();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  // ============================================================================
  // INTERNAL REFERRAL METHODS
  // ============================================================================
  Future<void> _showCreateReferralDialog() async {
    final student = await _showStudentSelector();
    if (student == null) return;
    _createReferralForStudent(student);
  }

  Future<void> _createReferralForStudent(dynamic student) async {
    final categoryController = TextEditingController();
    final reasonController = TextEditingController();
    final notesController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: Text('Create Referral for ${student['student_name']}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    decoration: const InputDecoration(
                        labelText: 'Issue Category'),
                    items: const [
                      DropdownMenuItem(value: 'Academic Stress',
                          child: Text('Academic Stress')),
                      DropdownMenuItem(value: 'Financial Issues',
                          child: Text('Financial Issues')),
                      DropdownMenuItem(
                          value: 'Mental Health', child: Text('Mental Health')),
                      DropdownMenuItem(value: 'Career Guidance',
                          child: Text('Career Guidance')),
                      DropdownMenuItem(value: 'Personal Issues',
                          child: Text('Personal Issues')),
                      DropdownMenuItem(value: 'Other', child: Text('Other')),
                    ],
                    onChanged: (v) => categoryController.text = v ?? '',
                  ),
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Referral Reason',
                      hintText: 'Why is this referral being created?',
                    ),
                    maxLines: 3,
                  ),
                  TextField(
                    controller: notesController,
                    decoration: const InputDecoration(
                        labelText: 'Initial Notes'),
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  try {
                    final response = await http.post(
                      Uri.parse('$baseUrl/api/advisor/referrals/create'),
                      headers: {'Content-Type': 'application/json'},
                      body: json.encode({
                        'student_arid_no': student['arid_no'],
                        'advisor_id': int.parse(widget.advisorId),
                        'issue_category': categoryController.text,
                        'referral_reason': reasonController.text,
                        'advisor_notes': notesController.text,
                      }),
                    );

                    if (response.statusCode == 201) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Referral created successfully')),
                      );
                      _loadReferrals();
                    } else {
                      final data = json.decode(response.body);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(
                            data['message'] ?? 'Failed to create')),
                      );
                    }
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')),
                    );
                  }
                  Navigator.pop(context);
                },
                child: const Text('Create Referral'),
              ),
            ],
          ),
    );
  }

  Future<void> _addReferralFeedback(dynamic referral) async {
    final supportController = TextEditingController();
    final actionController = TextEditingController();
    String progress = 'Stable';

    await showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: Text('Support Feedback: ${referral['student_name']}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Record your support session details:'),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: progress,
                    decoration: const InputDecoration(
                        labelText: 'Student Progress'),
                    items: const [
                      DropdownMenuItem(
                          value: 'Improving', child: Text('Improving')),
                      DropdownMenuItem(value: 'Stable', child: Text('Stable')),
                      DropdownMenuItem(
                          value: 'Declining', child: Text('Declining')),
                    ],
                    onChanged: (v) => progress = v ?? 'Stable',
                  ),
                  TextField(
                    controller: actionController,
                    decoration: const InputDecoration(
                      labelText: 'Action Taken',
                      hintText: 'What support was provided?',
                    ),
                    maxLines: 2,
                  ),
                  TextField(
                    controller: supportController,
                    decoration: const InputDecoration(
                      labelText: 'Detailed Notes',
                      hintText: 'Observations, student response, recommendations...',
                    ),
                    maxLines: 4,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  try {
                    final response = await http.post(
                      Uri.parse(
                          '$baseUrl/api/advisor/referrals/${referral['referral_id']}/feedback'),
                      headers: {'Content-Type': 'application/json'},
                      body: json.encode({
                        'support_notes': supportController.text,
                        'action_taken': actionController.text,
                        'student_progress': progress,
                      }),
                    );

                    if (response.statusCode == 200) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(
                            'Support feedback recorded. Status: $progress')),
                      );
                      _loadReferrals();
                    }
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')),
                    );
                  }
                  Navigator.pop(context);
                },
                child: const Text('Save Feedback'),
              ),
            ],
          ),
    );
  }

  Future<void> _resolveReferral(int referralId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('Mark Referral as Resolved?'),
            content: const Text(
                'Confirm that this issue has been successfully addressed.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Mark Resolved'),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        final response = await http.post(
          Uri.parse('$baseUrl/api/advisor/referrals/$referralId/update'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'status': 'Resolved'}),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Referral marked as resolved')),
          );
          _loadReferrals();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  // ============================================================================
  // EXTERNAL REFERRAL METHODS
  // ============================================================================
  Future<void> _showInitiateExternalReferralDialog() async {
    final student = await _showStudentSelector();
    if (student == null) return;
    _initiateExternalReferral(student);
  }

  Future<void> _initiateExternalReferral(dynamic student) async {
    final professional = await _showProfessionalSelector();
    if (professional == null) return;

    final reasonController = TextEditingController();
    final notesController = TextEditingController();
    String urgencyLevel = 'Normal';
    DateTime? preferredStart;
    DateTime? preferredEnd;

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: Text('External Referral: ${student['student_name']}'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Card(
                          color: Colors.purple.shade50,
                          child: ListTile(
                            leading: const Icon(
                                Icons.psychology, color: Colors.purple),
                            title: Text(professional['full_name']),
                            subtitle: Text(
                                '${professional['designation']} • ${professional['specialization']}'),
                          ),
                        ),
                        const SizedBox(height: 16),

                        DropdownButtonFormField<String>(
                          value: urgencyLevel,
                          decoration: const InputDecoration(
                              labelText: 'Urgency Level'),
                          items: const [
                            DropdownMenuItem(
                                value: 'Normal', child: Text('Normal')),
                            DropdownMenuItem(
                                value: 'Urgent', child: Text('Urgent')),
                            DropdownMenuItem(
                                value: 'Crisis', child: Text('Crisis')),
                          ],
                          onChanged: (v) =>
                              setDialogState(() => urgencyLevel = v!),
                        ),
                        const SizedBox(height: 12),

                        TextField(
                          controller: reasonController,
                          decoration: const InputDecoration(
                            labelText: 'Referral Reason',
                            hintText: 'Why external professional help is needed?',
                          ),
                          maxLines: 3,
                        ),
                        const SizedBox(height: 12),

                        const Text('Preferred Date Range:',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        ListTile(
                          title: const Text('Start Date'),
                          subtitle: Text(preferredStart != null
                              ? '${preferredStart!.day}/${preferredStart!
                              .month}/${preferredStart!.year}'
                              : 'Tap to select'),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now().add(
                                  const Duration(days: 1)),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(
                                  const Duration(days: 30)),
                            );
                            if (date != null) setDialogState(() =>
                            preferredStart = date);
                          },
                        ),
                        ListTile(
                          title: const Text('End Date'),
                          subtitle: Text(preferredEnd != null
                              ? '${preferredEnd!.day}/${preferredEnd!
                              .month}/${preferredEnd!.year}'
                              : 'Tap to select'),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: preferredStart ?? DateTime.now().add(
                                  const Duration(days: 7)),
                              firstDate: preferredStart ?? DateTime.now(),
                              lastDate: DateTime.now().add(
                                  const Duration(days: 30)),
                            );
                            if (date != null) setDialogState(() =>
                            preferredEnd = date);
                          },
                        ),

                        TextField(
                          controller: notesController,
                          decoration: const InputDecoration(
                            labelText: 'Additional Notes for Professional',
                            hintText: 'Background, student concerns, etc.',
                          ),
                          maxLines: 3,
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.purple),
                      onPressed: (reasonController.text.isNotEmpty &&
                          preferredStart != null && preferredEnd != null)
                          ? () async {
                        Navigator.pop(context);
                        await _submitExternalReferral(
                          student: student,
                          professional: professional,
                          urgencyLevel: urgencyLevel,
                          reason: reasonController.text,
                          notes: notesController.text,
                          preferredStart: preferredStart!,
                          preferredEnd: preferredEnd!,
                        );
                      }
                          : null,
                      child: const Text('Send Referral',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<dynamic> _showProfessionalSelector() async {
    dynamic selectedProfessional;

    if (professionals.isEmpty) {
      await _loadProfessionals();
    }

    await showDialog(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Text('Select Mental Health Professional'),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child: professionals.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                itemCount: professionals.length,
                itemBuilder: (context, index) {
                  final p = professionals[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    color: Colors.purple.shade50,
                    child: ListTile(
                      leading: const Icon(
                          Icons.psychology, color: Colors.purple),
                      title: Text(p['full_name']),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${p['designation']}'),
                          Text('${p['specialization']}', style: const TextStyle(
                              fontSize: 12)),
                          Text('${p['clinic_name']}', style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade600)),
                        ],
                      ),
                      isThreeLine: true,
                      onTap: () {
                        selectedProfessional = p;
                        Navigator.pop(context);
                      },
                    ),
                  );
                },
              ),
            ),
          ),
    );

    return selectedProfessional;
  }

  Future<void> _submitExternalReferral({
    required dynamic student,
    required dynamic professional,
    required String urgencyLevel,
    required String reason,
    required String notes,
    required DateTime preferredStart,
    required DateTime preferredEnd,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/external-referrals/initiate'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'student_arid_no': student['arid_no'],
          'advisor_id': int.parse(widget.advisorId),
          'professional_id': professional['professional_id'],
          'issue_category': 'Mental Health',
          'referral_reason': reason,
          'urgency_level': urgencyLevel,
          'preferred_date_start': preferredStart.toIso8601String(),
          'preferred_date_end': preferredEnd.toIso8601String(),
          'advisor_notes': notes,
          'student_concerns': student['student_concerns'] ?? '',
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ External referral initiated: ${data['message']}'),
            backgroundColor: Colors.purple,
          ),
        );
        _loadExternalReferrals();
        setState(() => _selectedIndex = 4);
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(data['message'] ?? 'Failed to create referral')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // ============================================================================
  // DAILY QUESTIONS TAB (NEW - INTEGRATED)
  // ============================================================================
  Widget _buildDailyQuestionsTab() {
    if (dailyQuestions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.question_answer, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No daily questions configured',
                style: TextStyle(color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () => _showCreateDailyQuestionDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add First Question'),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: dailyQuestions.length,
      itemBuilder: (context, index) {
        final q = dailyQuestions[index];
        return _buildDailyQuestionCard(q, index);
      },
    );
  }

  Widget _buildDailyQuestionCard(dynamic q, int index) {
    final bool isActive = q['Is_Active'] ?? true;
    final Color typeColor = _getDailyQuestionTypeColor(q['Input_Type']);
    final bool hasParent = q['Parent_Question_ID'] != null;
    final bool hasOptions = q['Options_JSON'] != null &&
        (q['Options_JSON'] as Map).isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isActive ? BorderSide.none : BorderSide(
            color: Colors.grey.shade300, width: 1),
      ),
      child: ExpansionTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: typeColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              '${q['Display_Order'] ?? index + 1}',
              style: TextStyle(
                  color: typeColor, fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
        ),
        title: Text(
          q['Question_Text'] ?? 'Untitled Question',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            decoration: isActive ? null : TextDecoration.lineThrough,
            color: isActive ? Colors.black87 : Colors.grey.shade500,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _buildDailyQuestionChip(
                  q['Input_Type']?.toString().toUpperCase() ?? 'TEXT',
                  typeColor),
              _buildDailyQuestionChip(
                  q['Target_Column'] ?? 'Custom', Colors.blue),
              if (hasParent) _buildDailyQuestionChip(
                  'Conditional', Colors.purple, icon: Icons.account_tree),
              if (hasOptions) _buildDailyQuestionChip(
                  '${(q['Options_JSON'] as Map).length} Options', Colors.teal,
                  icon: Icons.list),
              if (!isActive) _buildDailyQuestionChip(
                  'INACTIVE', Colors.red, icon: Icons.cancel),
              if (q['Created_By'] != null) _buildDailyQuestionChip(
                  'By: ${q['Created_By']}', Colors.orange,
                  icon: Icons.person_outline),
            ],
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                _buildDailyQuestionDetailRow(
                    'Question ID', '#${q['D_Question_ID']}'),
                _buildDailyQuestionDetailRow(
                    'Display Order', '${q['Display_Order'] ?? 'Not set'}'),
                _buildDailyQuestionDetailRow(
                    'Target Column', q['Target_Column'] ?? 'N/A'),
                if (q['Parent_Question_ID'] != null) ...[
                  _buildDailyQuestionDetailRow(
                      'Parent Question', 'ID: ${q['Parent_Question_ID']}'),
                  _buildDailyQuestionDetailRow(
                      'Show When', q['Show_When_Value'] ?? 'Any value'),
                ],
                if (hasOptions) ...[
                  const SizedBox(height: 8),
                  const Text('Options:', style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: (q['Options_JSON'] as Map).entries.map<Widget>((
                        e) {
                      return Chip(
                        label: Text('${e.key}: ${e.value}',
                            style: const TextStyle(fontSize: 11)),
                        backgroundColor: Colors.grey.shade100,
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      );
                    }).toList(),
                  ),
                ],
                if (q['Created_At'] != null) _buildDailyQuestionDetailRow(
                    'Created', _formatDailyQuestionDate(q['Created_At'])),
                const SizedBox(height: 12),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          _toggleDailyQuestionActive(
                              q['D_Question_ID'], !isActive),
                      icon: Icon(isActive ? Icons.cancel : Icons.check_circle,
                          size: 18,
                          color: isActive ? Colors.orange : Colors.green),
                      label: Text(isActive ? 'Deactivate' : 'Activate',
                          style: TextStyle(fontSize: 12,
                              color: isActive ? Colors.orange : Colors.green)),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => _showEditDailyQuestionDialog(q),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () =>
                          _deleteDailyQuestion(
                              q['D_Question_ID'], q['Question_Text']),
                      icon: const Icon(
                          Icons.delete, size: 18, color: Colors.red),
                      label: const Text('Delete',
                          style: TextStyle(fontSize: 12, color: Colors.red)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyQuestionChip(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4)
          ],
          Text(label, style: TextStyle(
              fontSize: 10, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildDailyQuestionDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text('$label:', style: TextStyle(fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  String _formatDailyQuestionDate(String? isoDate) {
    if (isoDate == null) return 'N/A';
    try {
      final date = DateTime.parse(isoDate);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute
          .toString().padLeft(2, '0')}';
    } catch (e) {
      return isoDate;
    }
  }

  Color _getDailyQuestionTypeColor(String? type) {
    switch (type?.toLowerCase()) {
      case 'slider':
        return Colors.blue;
      case 'dropdown':
        return Colors.purple;
      case 'text':
        return Colors.grey.shade700;
      case 'number':
        return Colors.teal;
      case 'date':
        return Colors.orange;
      case 'checkbox':
        return Colors.green;
      case 'radio':
        return Colors.pink;
      case 'yes_no':
        return Colors.indigo;
      default:
        return Colors.grey;
    }
  }

  // ============================================================================
  // DAILY QUESTION DIALOGS
  // ============================================================================
  Future<void> _showCreateDailyQuestionDialog() async {
    final questionController = TextEditingController();
    final targetCustomController = TextEditingController();
    final showWhenController = TextEditingController();
    final optionsTextController = TextEditingController();

    String inputType = 'slider';
    String targetColumn = 'Mood_Score';
    int displayOrder = dailyQuestions.isEmpty ? 1 : (dailyQuestions.map((
        q) => q['Display_Order'] ?? 0).reduce((a, b) => a > b ? a : b) + 1);
    int? parentQuestionId;
    Map<String, dynamic> optionsJson = {};

    final List<String> inputTypes = [
      'slider',
      'dropdown',
      'text',
      'number',
      'date',
      'checkbox',
      'radio',
      'yes_no'
    ];
    final List<String> targetColumns = [
      'Mood_Score', 'Sleep_Hours', 'Stress_Level', 'Quiz_Subject',
      'Assignment_Due_Date', 'Note', 'Family_Status_Update',
      'Family_Loss_Relation', 'Remedies_Completed_Count', 'Custom'
    ];

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: const Row(
                    children: [
                      Icon(Icons.add_circle, color: Colors.indigo),
                      SizedBox(width: 8),
                      Text('Add Daily Question'),
                    ],
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: questionController,
                          decoration: const InputDecoration(
                            labelText: 'Question Text *',
                            hintText: 'e.g., How did you sleep last night?',
                            prefixIcon: Icon(Icons.help_outline),
                            border: OutlineInputBorder(),
                          ),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: inputType,
                          decoration: const InputDecoration(
                            labelText: 'Input Type *',
                            prefixIcon: Icon(Icons.input),
                            border: OutlineInputBorder(),
                          ),
                          items: inputTypes.map((type) =>
                              DropdownMenuItem(value: type, child: Text(
                                  type.toUpperCase()))).toList(),
                          onChanged: (v) =>
                              setDialogState(() {
                                inputType = v!;
                                if (inputType == 'yes_no') {
                                  optionsJson = {'Yes': 'yes', 'No': 'no'};
                                  optionsTextController.text = 'Yes, No';
                                } else if (inputType == 'slider') {
                                  optionsJson =
                                  {'min': 1, 'max': 10, 'divisions': 9};
                                  optionsTextController.text =
                                  'min:1, max:10, divisions:9';
                                } else {
                                  optionsJson = {};
                                  optionsTextController.clear();
                                }
                              }),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: targetColumn,
                          decoration: const InputDecoration(
                            labelText: 'Target Column *',
                            prefixIcon: Icon(Icons.storage),
                            hintText: 'Which database column this answer maps to',
                            border: OutlineInputBorder(),
                          ),
                          items: targetColumns
                              .map((col) =>
                              DropdownMenuItem(value: col, child: Text(col)))
                              .toList(),
                          onChanged: (v) =>
                              setDialogState(() => targetColumn = v!),
                        ),
                        const SizedBox(height: 16),
                        if (targetColumn == 'Custom')
                          TextField(
                            controller: targetCustomController,
                            decoration: const InputDecoration(
                              labelText: 'Custom Column Name *',
                              hintText: 'e.g., Custom_Exercise_Minutes',
                              prefixIcon: Icon(Icons.edit),
                              border: OutlineInputBorder(),
                            ),
                          ),
                        if (targetColumn == 'Custom') const SizedBox(
                            height: 16),
                        if (inputType == 'dropdown' || inputType == 'radio' ||
                            inputType == 'checkbox')
                          TextField(
                            controller: optionsTextController,
                            decoration: const InputDecoration(
                              labelText: 'Options (comma separated) *',
                              hintText: 'e.g., Good, Fair, Poor, Terrible',
                              prefixIcon: Icon(Icons.list),
                              border: OutlineInputBorder(),
                              helperText: 'Each option will be stored as key:value pair',
                            ),
                            onChanged: (v) {
                              final items = v
                                  .split(',')
                                  .map((e) => e.trim())
                                  .where((e) => e.isNotEmpty)
                                  .toList();
                              optionsJson = {for (var item in items) item: item
                                  .toLowerCase().replaceAll(' ', '_')};
                            },
                          ),
                        if (inputType == 'dropdown' || inputType == 'radio' ||
                            inputType == 'checkbox') const SizedBox(height: 16),
                        TextField(
                          decoration: InputDecoration(
                            labelText: 'Display Order',
                            prefixIcon: const Icon(Icons.format_list_numbered),
                            border: const OutlineInputBorder(),
                            helperText: 'Order in which question appears to students',
                          ),
                          keyboardType: TextInputType.number,
                          controller: TextEditingController(
                              text: '$displayOrder'),
                          onChanged: (v) =>
                          displayOrder = int.tryParse(v) ?? displayOrder,
                        ),
                        const SizedBox(height: 16),
                        if (parentQuestions.isNotEmpty) ...[
                          DropdownButtonFormField<int?>(
                            value: parentQuestionId,
                            decoration: const InputDecoration(
                              labelText: 'Parent Question (Optional)',
                              prefixIcon: Icon(Icons.account_tree),
                              hintText: 'Show this question only when parent is answered',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                  value: null, child: Text(
                                  'None - Always Show')),
                              ...parentQuestions.map<DropdownMenuItem<int?>>((
                                  q) {
                                final text = q['Question_Text']?.toString() ??
                                    'Question #${q['D_Question_ID']}';
                                final displayText = text.length > 40 ? '${text
                                    .substring(0, 40)}...' : text;
                                return DropdownMenuItem<int?>(
                                  value: q['D_Question_ID'] as int,
                                  child: Text(
                                      '#${q['D_Question_ID']}: $displayText'),
                                );
                              }).toList(),
                            ],
                            onChanged: (v) =>
                                setDialogState(() => parentQuestionId = v),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (parentQuestionId != null)
                          TextField(
                            controller: showWhenController,
                            decoration: const InputDecoration(
                              labelText: 'Show When Value (Optional)',
                              hintText: 'e.g., yes, stressed, 5',
                              prefixIcon: Icon(Icons.visibility),
                              border: OutlineInputBorder(),
                              helperText: 'Show this question only when parent answer equals this value',
                            ),
                          ),
                        if (parentQuestionId != null) const SizedBox(
                            height: 16),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.indigo),
                      onPressed: questionController.text
                          .trim()
                          .isNotEmpty &&
                          (targetColumn != 'Custom' ||
                              targetCustomController.text
                                  .trim()
                                  .isNotEmpty)
                          ? () async {
                        Navigator.pop(context);
                        await _submitDailyQuestion(
                          questionText: questionController.text.trim(),
                          inputType: inputType,
                          targetColumn: targetColumn == 'Custom'
                              ? targetCustomController.text.trim()
                              : targetColumn,
                          optionsJson: optionsJson,
                          displayOrder: displayOrder,
                          parentQuestionId: parentQuestionId,
                          showWhenValue: showWhenController.text
                              .trim()
                              .isNotEmpty
                              ? showWhenController.text.trim()
                              : null,
                        );
                      }
                          : null,
                      icon: const Icon(Icons.save, color: Colors.white),
                      label: const Text('Save Question',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
          ),
    );
  }

  Future<void> _showEditDailyQuestionDialog(dynamic question) async {
    final questionController = TextEditingController(
        text: question['Question_Text'] ?? '');
    final showWhenController = TextEditingController(
        text: question['Show_When_Value'] ?? '');
    final optionsTextController = TextEditingController();

    String inputType = question['Input_Type'] ?? 'slider';
    String targetColumn = question['Target_Column'] ?? 'Mood_Score';
    int displayOrder = question['Display_Order'] ?? 0;
    bool isActive = question['Is_Active'] ?? true;
    int? parentQuestionId = question['Parent_Question_ID'];
    Map<String, dynamic> optionsJson = question['Options_JSON'] ?? {};

    final List<String> inputTypes = [
      'slider',
      'dropdown',
      'text',
      'number',
      'date',
      'checkbox',
      'radio',
      'yes_no'
    ];
    final List<String> targetColumns = [
      'Mood_Score', 'Sleep_Hours', 'Stress_Level', 'Quiz_Subject',
      'Assignment_Due_Date', 'Note', 'Family_Status_Update',
      'Family_Loss_Relation', 'Remedies_Completed_Count', 'Custom'
    ];

    if (optionsJson.isNotEmpty) {
      if (inputType == 'slider') {
        optionsTextController.text =
        'min:${optionsJson['min']}, max:${optionsJson['max']}, divisions:${optionsJson['divisions']}';
      } else if (inputType == 'yes_no') {
        optionsTextController.text = 'Yes, No';
      } else {
        optionsTextController.text = (optionsJson as Map).keys.join(', ');
      }
    }

    await showDialog(
      context: context,
      builder: (context) =>
          StatefulBuilder(
            builder: (context, setDialogState) =>
                AlertDialog(
                  title: const Row(
                    children: [
                      Icon(Icons.edit, color: Colors.orange),
                      SizedBox(width: 8),
                      Text('Edit Daily Question'),
                    ],
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: questionController,
                          decoration: const InputDecoration(
                            labelText: 'Question Text *',
                            prefixIcon: Icon(Icons.help_outline),
                            border: OutlineInputBorder(),
                          ),
                          maxLines: 2,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: inputType,
                          decoration: const InputDecoration(
                            labelText: 'Input Type *',
                            prefixIcon: Icon(Icons.input),
                            border: OutlineInputBorder(),
                          ),
                          items: inputTypes.map((type) =>
                              DropdownMenuItem(value: type, child: Text(
                                  type.toUpperCase()))).toList(),
                          onChanged: (v) =>
                              setDialogState(() => inputType = v!),
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<String>(
                          value: targetColumn,
                          decoration: const InputDecoration(
                            labelText: 'Target Column *',
                            prefixIcon: Icon(Icons.storage),
                            border: OutlineInputBorder(),
                          ),
                          items: targetColumns
                              .map((col) =>
                              DropdownMenuItem(value: col, child: Text(col)))
                              .toList(),
                          onChanged: (v) =>
                              setDialogState(() => targetColumn = v!),
                        ),
                        const SizedBox(height: 16),
                        if (inputType == 'dropdown' || inputType == 'radio' ||
                            inputType == 'checkbox')
                          TextField(
                            controller: optionsTextController,
                            decoration: const InputDecoration(
                              labelText: 'Options (comma separated)',
                              prefixIcon: Icon(Icons.list),
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (v) {
                              final items = v
                                  .split(',')
                                  .map((e) => e.trim())
                                  .where((e) => e.isNotEmpty)
                                  .toList();
                              optionsJson = {for (var item in items) item: item
                                  .toLowerCase().replaceAll(' ', '_')};
                            },
                          ),
                        if (inputType == 'dropdown' || inputType == 'radio' ||
                            inputType == 'checkbox') const SizedBox(height: 16),
                        TextField(
                          decoration: const InputDecoration(
                            labelText: 'Display Order',
                            prefixIcon: Icon(Icons.format_list_numbered),
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                          controller: TextEditingController(
                              text: '$displayOrder'),
                          onChanged: (v) =>
                          displayOrder = int.tryParse(v) ?? displayOrder,
                        ),
                        const SizedBox(height: 16),
                        if (parentQuestions.isNotEmpty) ...[
                          DropdownButtonFormField<int?>(
                            value: parentQuestionId,
                            decoration: const InputDecoration(
                              labelText: 'Parent Question (Optional)',
                              prefixIcon: Icon(Icons.account_tree),
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem<int?>(
                                  value: null, child: Text(
                                  'None - Always Show')),
                              ...parentQuestions
                                  .where((q) =>
                              q['D_Question_ID'] != question['D_Question_ID'])
                                  .map<
                                  DropdownMenuItem<int?>>((q) {
                                final text = q['Question_Text']?.toString() ??
                                    'Question #${q['D_Question_ID']}';
                                final displayText = text.length > 40 ? '${text
                                    .substring(0, 40)}...' : text;
                                return DropdownMenuItem<int?>(
                                  value: q['D_Question_ID'] as int,
                                  child: Text(
                                      '#${q['D_Question_ID']}: $displayText'),
                                );
                              }).toList(),
                            ],
                            onChanged: (v) =>
                                setDialogState(() => parentQuestionId = v),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (parentQuestionId != null)
                          TextField(
                            controller: showWhenController,
                            decoration: const InputDecoration(
                              labelText: 'Show When Value',
                              prefixIcon: Icon(Icons.visibility),
                              border: OutlineInputBorder(),
                            ),
                          ),
                        if (parentQuestionId != null) const SizedBox(
                            height: 16),
                        SwitchListTile(
                          title: const Text('Active'),
                          subtitle: const Text(
                              'Show this question to students during daily check-in'),
                          value: isActive,
                          activeColor: Colors.indigo,
                          onChanged: (v) => setDialogState(() => isActive = v),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel')),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange),
                      onPressed: questionController.text
                          .trim()
                          .isNotEmpty
                          ? () async {
                        Navigator.pop(context);
                        await _updateDailyQuestion(
                          questionId: question['D_Question_ID'],
                          questionText: questionController.text.trim(),
                          inputType: inputType,
                          targetColumn: targetColumn,
                          optionsJson: optionsJson,
                          displayOrder: displayOrder,
                          parentQuestionId: parentQuestionId,
                          showWhenValue: showWhenController.text
                              .trim()
                              .isNotEmpty
                              ? showWhenController.text.trim()
                              : null,
                          isActive: isActive,
                        );
                      }
                          : null,
                      icon: const Icon(Icons.save, color: Colors.white),
                      label: const Text(
                          'Update', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
          ),
    );
  }

  // ============================================================================
  // DAILY QUESTION API CALLS
  // ============================================================================
  Future<void> _submitDailyQuestion({
    required String questionText,
    required String inputType,
    required String targetColumn,
    required Map<String, dynamic> optionsJson,
    required int displayOrder,
    int? parentQuestionId,
    String? showWhenValue,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/daily-questions/create'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'question_text': questionText,
          'input_type': inputType,
          'target_column': targetColumn,
          'options_json': optionsJson,
          'display_order': displayOrder,
          'parent_question_id': parentQuestionId,
          'show_when_value': showWhenValue,
          'created_by': 'advisor',
          'created_by_id': int.parse(widget.advisorId),
          'is_active': true,
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${data['message']}'),
              backgroundColor: Colors.indigo),
        );
        _loadDailyQuestions();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(data['message'] ?? 'Failed to create question')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _updateDailyQuestion({
    required int questionId,
    required String questionText,
    required String inputType,
    required String targetColumn,
    required Map<String, dynamic> optionsJson,
    required int displayOrder,
    int? parentQuestionId,
    String? showWhenValue,
    required bool isActive,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/daily-questions/$questionId'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'question_text': questionText,
          'input_type': inputType,
          'target_column': targetColumn,
          'options_json': optionsJson,
          'display_order': displayOrder,
          'parent_question_id': parentQuestionId,
          'show_when_value': showWhenValue,
          'is_active': isActive,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${data['message']}'),
              backgroundColor: Colors.orange),
        );
        _loadDailyQuestions();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to update')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _toggleDailyQuestionActive(int questionId, bool active) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/daily-questions/$questionId/toggle'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${data['message']}'),
              backgroundColor: active ? Colors.green : Colors.orange),
        );
        _loadDailyQuestions();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _deleteDailyQuestion(int questionId,
      String? questionText) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) =>
          AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.warning, color: Colors.red),
                SizedBox(width: 8),
                Text('Delete Question?'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Are you sure you want to delete this question?'),
                const SizedBox(height: 8),
                if (questionText != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('"$questionText"',
                        style: const TextStyle(fontStyle: FontStyle.italic)),
                  ),
                const SizedBox(height: 8),
                const Text(
                  'This will deactivate the question. Students will no longer see it in daily check-ins.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                    'Delete', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
    );

    if (confirm == true) {
      try {
        final response = await http.delete(
          Uri.parse('$baseUrl/api/daily-questions/$questionId'),
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('🗑️ ${data['message']}'),
                backgroundColor: Colors.red),
          );
          _loadDailyQuestions();
        } else {
          final data = json.decode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data['message'] ?? 'Failed to delete')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')));
      }
    }
  }

// ============================================================================
// DAILY REPORTS TAB (NEW - ADD ONLY)
// ============================================================================
  Widget _buildDailyReportsTab() {
    if (isLoadingReports) {
      return const Center(child: CircularProgressIndicator());
    }

    if (dailyReports.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assessment, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              _reportMode == 'critical'
                  ? 'No critical cases found'
                  : 'No daily reports available',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _loadDailyReports,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Mode indicator banner
        // Mode toggle banner with switch
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: _reportMode == 'critical' ? Colors.red.shade50 : Colors.blue.shade50,
          child: Row(
            children: [
              Icon(
                _reportMode == 'critical' ? Icons.warning : Icons.assessment,
                color: _reportMode == 'critical' ? Colors.red : Colors.blue,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _reportMode == 'critical'
                          ? '🔴 CRITICAL MODE'
                          : '📊 DAILY MODE',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: _reportMode == 'critical'
                            ? Colors.red.shade700
                            : Colors.blue.shade700,
                      ),
                    ),
                    Text(
                      _reportMode == 'critical'
                          ? 'Showing only high-risk students'
                          : 'Showing all students\' daily updates',
                      style: TextStyle(
                        fontSize: 12,
                        color: _reportMode == 'critical'
                            ? Colors.red.shade600
                            : Colors.blue.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              // TOGGLE SWITCH
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _reportMode == 'critical' ? Colors.red.shade200 : Colors.blue.shade200,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Daily',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _reportMode == 'daily' ? Colors.blue : Colors.grey,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Switch(
                      value: _reportMode == 'critical',
                      onChanged: (isCritical) async {
                        setState(() {
                          _reportMode = isCritical ? 'critical' : 'daily';
                        });
                        await _loadDailyReports();
                      },
                      activeColor: Colors.red,
                      inactiveThumbColor: Colors.blue,
                      inactiveTrackColor: Colors.blue.shade100,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Critical',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _reportMode == 'critical' ? Colors.red : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _reportMode == 'critical' ? Colors.red : Colors.blue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${dailyReports.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        // Critical count badge (always visible in daily mode too)
        if (_reportMode == 'daily' &&
            dailyReports.any((r) => r['is_critical_today'] == true))
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: Colors.orange.shade50,
            child: Row(
              children: [
                const Icon(Icons.warning_amber, color: Colors.orange, size: 16),
                const SizedBox(width: 8),
                Text(
                  '${dailyReports
                      .where((r) => r['is_critical_today'] == true)
                      .length} students need attention today',
                  style: TextStyle(color: Colors.orange.shade800,
                      fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),

        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: dailyReports.length,
            itemBuilder: (context, index) {
              final report = dailyReports[index];
              return _buildDailyReportCard(report);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDailyReportCard(dynamic report) {
    final bool isCritical = report['is_critical_today'] == true;
    final double severity = (report['daily_severity_score'] as num?)
        ?.toDouble() ?? 0;
    final String status = report['day_status'] ?? 'Same';
    final Color severityColor = _getDailySeverityColor(severity);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isCritical ? 4 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isCritical
            ? const BorderSide(color: Colors.red, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: () => _viewStudentDetails(report['arid_no']),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: isCritical ? Colors.red.shade100 : Colors
                        .blue.shade100,
                    child: Text(
                      report['student_name']?.substring(0, 1) ?? '?',
                      style: TextStyle(
                        color: isCritical ? Colors.red : Colors.blue,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              report['student_name'] ?? 'Unknown',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            if (isCritical) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'CRITICAL',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          '${report['department']} • ${_formatDate(
                              report['checkin_date'])}',
                          style: TextStyle(fontSize: 12, color: Colors.grey
                              .shade600),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: severityColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: severityColor),
                    ),
                    child: Text(
                      '${severity.toStringAsFixed(1)}%',
                      style: TextStyle(
                        color: severityColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildDailyMetric('Mood',
                      '${report['mood_score']?.toStringAsFixed(0) ?? 0}/10',
                      Icons.sentiment_satisfied,
                      _getMoodColor(report['mood_score'])),
                  _buildDailyMetric('Sleep',
                      '${report['sleep_hours']?.toStringAsFixed(1) ?? 0}h',
                      Icons.bedtime, Colors.indigo),
                  _buildDailyMetric('Stress',
                      '${report['stress_level']?.toStringAsFixed(0) ?? 0}',
                      Icons.psychology, Colors.orange),
                ],
              ),
              if (isCritical) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning, color: Colors.red.shade700, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'High severity detected. Consider scheduling a meeting or external referral.',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDailyMetric(String label, String value, IconData icon,
      Color color) {
    return Column(
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(height: 4),
        Text(value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        Text(
            label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      ],
    );
  }

  Color _getDailySeverityColor(double severity) {
    if (severity < 30) return Colors.green;
    if (severity < 60) return Colors.orange;
    return Colors.red;
  }

  Color _getMoodColor(dynamic mood) {
    final double m = (mood as num?)?.toDouble() ?? 5;
    if (m >= 7) return Colors.green;
    if (m >= 4) return Colors.orange;
    return Colors.red;
  }

  String _formatDate(String? isoDate) {
    if (isoDate == null) return 'Unknown';
    try {
      final date = DateTime.parse(isoDate);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return isoDate;
    }
  }
}