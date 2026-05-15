import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'login_screen.dart';
import 'professional_calendar_screen.dart';
import 'session_feedback_screen.dart';
import 'student_feedback_history_screen.dart';
import 'question_weight_screen.dart'; // <-- ADD THIS IMPORT
import 'professional_add_question_screen.dart';
import 'professional_daily_questions_screen.dart';  // <-- ADD THIS LINE
import 'student_card_screen.dart';

class ProfessionalDashboardScreen extends StatefulWidget {
  final int professionalId;
  final String professionalName;
  final String designation;
  final String email;

  const ProfessionalDashboardScreen({
    super.key,
    required this.professionalId,
    required this.professionalName,
    required this.designation,
    required this.email,
  });

  @override
  State<ProfessionalDashboardScreen> createState() => _ProfessionalDashboardScreenState();
}

class _ProfessionalDashboardScreenState extends State<ProfessionalDashboardScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  // Data lists
  List<dynamic> pendingReferrals = [];
  List<dynamic> awaitingConfirmation = [];
  List<dynamic> confirmedSessions = [];
  List<dynamic> allReferrals = [];

  // Dashboard stats
  Map<String, dynamic> dashboardStats = {};

  // NEW: Remedy-related state variables
  List<dynamic> remedies = [];
  List<dynamic> subCategories = [];

  bool isLoading = true;
  String? errorMessage;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  Future<void> _loadAllData() async {
    setState(() => isLoading = true);
    try {
      await Future.wait([
        _loadDashboardStats(),
        _loadAllReferrals(),
        _loadRemedies(),        // NEW
        _loadSubCategories(), // NEW
        _loadDailyQuestions(),
      ]);
    } catch (e) {
      setState(() => errorMessage = e.toString());
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _loadDashboardStats() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/professional/dashboard/${widget.professionalId}'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          setState(() => dashboardStats = data['dashboard'] ?? {});
        }
      }
    } catch (e) {
      print('Error loading dashboard stats: $e');
    }
  }

  // ============================================================================
  // FIXED: Check Appointment_Status field, not just Status
  // ============================================================================
  Future<void> _loadAllReferrals() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/external-referrals/professional/${widget.professionalId}'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          final referrals = data['pending_referrals'] ?? [];

          setState(() {
            allReferrals = referrals;

            // FIXED: Filter by Appointment_Status primarily, fallback to Status
            pendingReferrals = referrals.where((r) {
              final apptStatus = r['appointment_status'];
              final status = r['status'];
              // New referrals: Appointment_Status is null or 'Pending', or Status is 'Advisor_Initiated'
              return apptStatus == 'Pending' || apptStatus == null ||
                  status == 'Advisor_Initiated' || status == 'Pending_Professional_Confirmation';
            }).toList();

            // FIXED: Awaiting confirmation = Proposed or Reschedule_Requested (but NOT Confirmed)
            awaitingConfirmation = referrals.where((r) {
              final apptStatus = r['appointment_status'];
              final status = r['status'];
              return (apptStatus == 'Proposed' || apptStatus == 'Reschedule_Requested') &&
                  apptStatus != 'Confirmed' && status != 'Confirmed';
            }).toList();

            // FIXED: Confirmed sessions check Appointment_Status = 'Confirmed'
            confirmedSessions = referrals.where((r) {
              final apptStatus = r['appointment_status'];
              final status = r['status'];
              return apptStatus == 'Confirmed' ||
                  apptStatus == 'Completed' ||
                  status == 'Confirmed' ||
                  status == 'Completed';
            }).toList();
          });
        }
      }
    } catch (e) {
      print('Error loading referrals: $e');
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
            // You can store in a variable if needed, or just refresh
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
      builder: (context) => AlertDialog(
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
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                    (Route<dynamic> route) => false,
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Professional Dashboard'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
        actions: [
          // Notification badge for pending referrals
          if (pendingReferrals.isNotEmpty)
            Badge(
              label: Text('${pendingReferrals.length}'),
              child: IconButton(
                icon: const Icon(Icons.notifications_active),
                onPressed: () => setState(() => _selectedIndex = 1),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllData,
          ),
          IconButton(                                          // <-- ADD THIS
            icon: const Icon(Icons.question_answer, color: Colors.white),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfessionalDailyQuestionsScreen(
                    professionalId: widget.professionalId,
                    baseUrl: baseUrl,
                  ),
                ),
              );
            },
            tooltip: 'Daily Questions',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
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
        selectedItemColor: Colors.purple,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
          BottomNavigationBarItem(icon: Icon(Icons.notifications_active), label: 'New Referrals'),
          BottomNavigationBarItem(icon: Icon(Icons.pending), label: 'Pending'),
          BottomNavigationBarItem(icon: Icon(Icons.event_available), label: 'Sessions'),
          BottomNavigationBarItem(icon: Icon(Icons.healing), label: 'Remedies'), // NEW
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
          BottomNavigationBarItem(icon: Icon(Icons.question_answer), label: 'Daily Qs'),  // <-- ADD THIS
          BottomNavigationBarItem(icon: Icon(Icons.add_circle), label: 'Add Question'),  // <-- ADD THIS
          BottomNavigationBarItem(icon: Icon(Icons.calendar_month), label: 'Calendar'),
        ],
      ),
      floatingActionButton: _getFloatingActionButton(), // NEW
    );
  }

  // NEW: Floating action button
  Widget? _getFloatingActionButton() {
    if (_selectedIndex == 4) { // Remedies tab
      return FloatingActionButton.extended(
        onPressed: () => _showCreateRemedyDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Remedy'),
        backgroundColor: Colors.purple,
      );
    }
    return null;
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return _buildDashboardTab();
      case 1:
        return _buildNewReferralsTab();
      case 2:
        return _buildPendingTab();
      case 3:
        return _buildSessionsTab();
      case 4:
        return _buildRemediesTab();        // Remedies
      case 5:
        return _buildProfileTab();         // Profile
      case 6:
        return ProfessionalDailyQuestionsScreen(
          professionalId: widget.professionalId,
          baseUrl: baseUrl,
        );                                 // Daily Qs
      case 7:
        return const ProfessionalAddQuestionScreen();  // Add Question
      case 8:
        return ProfessionalCalendarScreen(
          professionalId: widget.professionalId,
          professionalName: widget.professionalName,
        );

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
            Text('No remedies in library yet', style: TextStyle(color: Colors.grey.shade600)),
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

                if (remedy['Resource_Link'] != null && remedy['Resource_Link'].toString().isNotEmpty)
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
                      icon: const Icon(Icons.person_add, size: 16, color: Colors.teal),
                      label: const Text('Assign to Student', style: TextStyle(fontSize: 12, color: Colors.teal)),
                    ),
                    TextButton.icon(
                      onPressed: () => _showEditRemedyDialog(remedy),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Edit', style: TextStyle(fontSize: 12)),
                    ),
                    TextButton.icon(
                      onPressed: () => _deleteRemedy(remedy['Remedy_ID']),
                      icon: const Icon(Icons.delete, size: 16, color: Colors.red),
                      label: const Text('Delete', style: TextStyle(fontSize: 12, color: Colors.red)),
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
          Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Color _getRemedyTypeColor(String? type) {
    switch (type?.toLowerCase()) {
      case 'physical': return Colors.green;
      case 'cognitive': return Colors.blue;
      case 'spiritual': return Colors.purple;
      case 'social': return Colors.pink;
      default: return Colors.grey;
    }
  }

  // ============================================================================
  // DASHBOARD TAB
  // ============================================================================
  Widget _buildDashboardTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome Card
          _buildWelcomeCard(),
          const SizedBox(height: 20),

          // Quick Stats Grid
          Row(
            children: [
              _buildStatCard(
                'New Referrals',
                '${dashboardStats['pending_referrals'] ?? pendingReferrals.length}',
                Icons.notifications_active,
                Colors.red,
              ),
              const SizedBox(width: 12),
              _buildStatCard(
                'Awaiting Student',
                '${dashboardStats['awaiting_confirmation'] ?? awaitingConfirmation.length}',
                Icons.pending,
                Colors.orange,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatCard(
                'Upcoming',
                '${dashboardStats['confirmed_upcoming'] ?? confirmedSessions.where((s) => !_isPast(s['final_session_date'])).length}',
                Icons.event_available,
                Colors.green,
              ),
              const SizedBox(width: 12),
              _buildStatCard(
                'Today',
                '${dashboardStats['today_sessions'] ?? _countTodaySessions()}',
                Icons.today,
                Colors.purple,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Urgent Action Required Banner
          if (pendingReferrals.isNotEmpty) ...[
            Card(
              color: Colors.red.shade50,
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.priority_high, color: Colors.red.shade700),
                        const SizedBox(width: 8),
                        Text(
                          'Action Required',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.red.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'You have ${pendingReferrals.length} new referral(s) waiting for your response. Please review and propose available time slots.',
                      style: TextStyle(color: Colors.red.shade700),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => setState(() => _selectedIndex = 1),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        icon: const Icon(Icons.visibility),
                        label: const Text('Review Now'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Today's Sessions Preview
          if (_getTodaySessions().isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Today's Sessions",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedIndex = 3),
                  child: const Text('View All'),
                ),
              ],
            ),
            ..._getTodaySessions().take(3).map((session) => _buildSessionPreviewCard(session)),
          ],
        ],
      ),
    );
  }

  // ============================================================================
  // NEW REFERRALS TAB (Action Required)
  // ============================================================================
  Widget _buildNewReferralsTab() {
    if (pendingReferrals.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, size: 80, color: Colors.green.shade300),
            const SizedBox(height: 16),
            const Text(
              'No new referrals',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              'You\'re all caught up!',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: pendingReferrals.length,
      itemBuilder: (context, index) {
        final referral = pendingReferrals[index];
        return _buildPendingReferralCard(referral);
      },
    );
  }

  // ============================================================================
  // PENDING TAB (Awaiting Student Confirmation)
  // ============================================================================
  Widget _buildPendingTab() {
    if (awaitingConfirmation.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.hourglass_empty, size: 80, color: Colors.orange.shade300),
            const SizedBox(height: 16),
            const Text(
              'No pending confirmations',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            const Text(
              'Waiting for students to respond',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: awaitingConfirmation.length,
      itemBuilder: (context, index) {
        final referral = awaitingConfirmation[index];
        return _buildAwaitingConfirmationCard(referral);
      },
    );
  }

  // ============================================================================
  // SESSIONS TAB
  // ============================================================================
  Widget _buildSessionsTab() {
    final upcoming = confirmedSessions.where((s) =>
    s['appointment_status'] == 'Confirmed' && !_isPast(s['final_session_date'])).toList();
    final past = confirmedSessions.where((s) =>
    s['appointment_status'] == 'Completed' || _isPast(s['final_session_date'])).toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Upcoming'),
              Tab(text: 'Completed'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildSessionsList(upcoming, 'No upcoming sessions'),
                _buildSessionsList(past, 'No completed sessions'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionsList(List<dynamic> sessions, String emptyMessage) {
    if (sessions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(emptyMessage, style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sessions.length,
      itemBuilder: (context, index) => _buildSessionDetailCard(sessions[index]),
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
            radius: 60,
            backgroundColor: Colors.purple,
            child: const Icon(Icons.psychology, size: 60, color: Colors.white),
          ),
          const SizedBox(height: 16),
          Text(
            widget.professionalName,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          Text(
            widget.designation,
            style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Text(
            widget.email,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),
          const SizedBox(height: 24),

          // Statistics Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text(
                    'Session Statistics',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildProfileStat('Total', '${allReferrals.length}'),
                      _buildProfileStat('Completed', '${confirmedSessions.where((s) => s['appointment_status'] == 'Completed').length}'),
                      _buildProfileStat('Pending', '${pendingReferrals.length}'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Availability Settings
          Card(
            child: ListTile(
              leading: const Icon(Icons.schedule, color: Colors.purple),
              title: const Text('Update Availability'),
              subtitle: const Text('Set your working hours'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _showUpdateAvailabilityDialog,
            ),
          ),
          const SizedBox(height: 12),

          // Notification Settings
          Card(
            child: ListTile(
              leading: const Icon(Icons.notifications, color: Colors.purple),
              title: const Text('Notification Preferences'),
              subtitle: const Text('Email and SMS settings'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Notification settings coming soon')),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // // ============================================
          // NEW: w Manager Button
          // ============================================
          Card(
            child: ListTile(
              leading: const Icon(Icons.scale, color: Colors.purple),
              title: const Text('Question Weights'),
              subtitle: const Text('Update question scoring weights'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const QuestionWeightScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),

          // Logout Button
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
      color: Colors.purple.shade50,
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: Colors.purple,
              child: const Icon(Icons.psychology, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Welcome back,',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                  ),
                  Text(
                    widget.professionalName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    widget.designation,
                    style: TextStyle(fontSize: 14, color: Colors.purple.shade700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        elevation: 3,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(icon, color: color, size: 32),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileStat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.purple,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  // NEW: Pending referral card (needs action)
  Widget _buildPendingReferralCard(dynamic referral) {
    final mentalHealth = referral['mental_health_context'] ?? {};
    final urgencyColor = _getUrgencyColor(referral['urgency_level']);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 4,
      color: Colors.red.shade50,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with urgency badge
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: urgencyColor.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(4),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.priority_high, color: urgencyColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        referral['student_name'] ?? 'Unknown',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        '${referral['student_arid_no']} • ${referral['department']}',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                // STUDENT CARD BUTTON
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => StudentCardScreen(
                        studentAridNo: referral['student_arid_no'] ?? '',
                        studentName: referral['student_name'] ?? 'Unknown',
                        userRole: 'professional',
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.credit_card, color: Colors.deepPurple),
                  tooltip: 'Student Card',
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: urgencyColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    referral['urgency_level'] ?? 'Normal',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Mental Health Summary
          if (mentalHealth.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _getSeverityColor(mentalHealth['severity']).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _getSeverityColor(mentalHealth['severity']).withOpacity(0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Mental Health Status',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: _getSeverityColor(mentalHealth['severity']),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: _getSeverityColor(mentalHealth['severity']).withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            mentalHealth['severity'] ?? 'Unknown',
                            style: TextStyle(
                              color: _getSeverityColor(mentalHealth['severity']),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildHealthMetric('Stress', mentalHealth['stress_percent'] ?? 0, Colors.orange),
                        _buildHealthMetric('Anxiety', mentalHealth['anxiety_percent'] ?? 0, Colors.blue),
                        _buildHealthMetric('Depression', mentalHealth['depression_percent'] ?? 0, Colors.purple),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          // Referral Details
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Issue: ${referral['issue_category'] ?? 'Mental Health'}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  referral['referral_reason'] ?? 'No reason provided',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 8),
                Text(
                  'Preferred dates: ${referral['preferred_date_start']?.toString().split('T')[0] ?? 'Not specified'} to ${referral['preferred_date_end']?.toString().split('T')[0] ?? 'Not specified'}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Referred by: ${referral['advisor_name'] ?? 'Unknown Advisor'}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),

          // Action Buttons
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _showProposeTimeDialog(referral),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.check),
                    label: const Text(
                      'ACCEPT & PROPOSE TIME',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showDeclineDialog(referral),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.close),
                    label: const Text('DECLINE'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHealthMetric(String label, dynamic value, Color color) {
    final percentage = (value is num) ? value.toDouble() : 0.0;

    return Column(
      children: [
        SizedBox(
          width: 50,
          height: 50,
          child: CircularProgressIndicator(
            value: percentage / 100,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            strokeWidth: 6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${percentage.toStringAsFixed(0)}%',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 12,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
        ),
      ],
    );
  }

  // ============================================================================
  // FIXED: Show appointment_status in the card and handle reschedule requests
  // ============================================================================
  Widget _buildAwaitingConfirmationCard(dynamic referral) {
    final proposedDate = referral['professional_proposed_date'] != null
        ? DateTime.parse(referral['professional_proposed_date'])
        : null;

    // FIXED: Check if this is a reschedule request from student
    final isRescheduleRequest = referral['appointment_status'] == 'Reschedule_Requested';
    final rescheduleInfo = referral['reschedule_request'];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: isRescheduleRequest ? Colors.amber.shade50 : Colors.orange.shade50,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: isRescheduleRequest ? Colors.amber.shade200 : Colors.orange.shade200,
          child: Icon(
            isRescheduleRequest ? Icons.schedule : Icons.hourglass_empty,
            color: isRescheduleRequest ? Colors.amber.shade800 : Colors.orange,
          ),
        ),
        title: Text(
          referral['student_name'] ?? 'Unknown',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('${referral['student_arid_no']} • ${referral['department']}'),
            const SizedBox(height: 8),

            // Show reschedule request info if present
            if (isRescheduleRequest && rescheduleInfo != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reschedule Requested!',
                      style: TextStyle(
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      'Student prefers: ${rescheduleInfo['preferred_date']?.toString().split('T')[0] ?? 'N/A'} at ${rescheduleInfo['preferred_time'] ?? 'N/A'}',
                      style: TextStyle(
                        color: Colors.amber.shade800,
                        fontSize: 11,
                      ),
                    ),
                    if (rescheduleInfo['reason'] != null)
                      Text(
                        'Reason: ${rescheduleInfo['reason']}',
                        style: TextStyle(
                          color: Colors.amber.shade800,
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
            ]
            else if (proposedDate != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Proposed: ${_formatDateTime(proposedDate)}',
                  style: TextStyle(
                    color: Colors.orange.shade800,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),

            const SizedBox(height: 4),
            Text(
              isRescheduleRequest
                  ? 'Student requested reschedule - action needed'
                  : 'Waiting for student confirmation...',
              style: TextStyle(
                fontStyle: FontStyle.italic,
                color: isRescheduleRequest ? Colors.amber.shade800 : Colors.grey.shade600,
                fontSize: 12,
                fontWeight: isRescheduleRequest ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
        trailing: ElevatedButton(
          onPressed: () => _showProposeTimeDialog(referral, isReschedule: true),
          style: ElevatedButton.styleFrom(
            backgroundColor: isRescheduleRequest ? Colors.amber : Colors.orange,
            foregroundColor: Colors.white,
          ),
          child: Text(isRescheduleRequest ? 'Respond' : 'Reschedule'),
        ),
      ),
    );
  }

  Widget _buildSessionPreviewCard(dynamic session) {
    final date = session['final_session_date'] != null
        ? DateTime.parse(session['final_session_date'])
        : null;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.purple.shade100,
          child: const Icon(Icons.event, color: Colors.purple),
        ),
        title: Text(session['student_name'] ?? 'Unknown'),
        subtitle: Text(date != null ? _formatTime(date) : 'Time not set'),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.purple.shade100,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Today',
            style: TextStyle(color: Colors.purple, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildSessionDetailCard(dynamic session) {
    final date = session['final_session_date'] != null
        ? DateTime.parse(session['final_session_date'])
        : null;
    final isPast = date != null && date.isBefore(DateTime.now());
    final isCompleted = session['appointment_status'] == 'Completed';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: isCompleted
              ? Colors.grey.shade300
              : Colors.purple.shade100,
          child: Icon(
            isCompleted ? Icons.check_circle : Icons.event,
            color: isCompleted ? Colors.grey : Colors.purple,
          ),
        ),
        title: Text(session['student_name'] ?? 'Unknown'),
        subtitle: Text(
          date != null
              ? '${_formatDate(date)} at ${_formatTime(date)}'
              : 'Date not set',
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Issue: ${session['issue_category'] ?? 'Mental Health'}'),
                Text('Urgency: ${session['urgency_level'] ?? 'Normal'}'),
                Text('Status: ${session['appointment_status'] ?? session['status'] ?? 'Unknown'}'),
                const SizedBox(height: 12),
                if (!isCompleted && !isPast)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _markSessionCompleted(session),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                      icon: const Icon(Icons.check),
                      label: const Text('Mark as Completed'),
                    ),
                  ),
                if (isCompleted)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade700),
                        const SizedBox(width: 8),
                        Text(
                          'Session completed',
                          style: TextStyle(color: Colors.green.shade700),
                        ),
                      ],
                    ),
                  ),

                // ↓↓↓ ADDED: View Feedback History button ↓↓↓
                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => StudentFeedbackHistoryScreen(
                          studentAridNo: session['student_arid_no'] ?? session['Student_ARID_No'] ?? '',
                          studentName: session['student_name'] ?? 'Unknown',
                          userRole: 'professional',
                          userId: widget.professionalId,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.history, color: Colors.purple),
                  label: const Text('View Feedback History', style: TextStyle(color: Colors.purple)),
                ),
                // ↑↑↑ END ADDED ↑↑↑

              ],
            ),
          ),
        ],
      ),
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
          const SizedBox(height: 16),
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

    // NEW:
    String remedyType = 'Physical';
    String targetDisease = 'Stress';
    String targetSeverity = 'All';
    String? selectedSubCategory;

    // NEW:
    final remedyTypes = ['Physical', 'Cognitive', 'Spiritual', 'Social'];
    final diseases = ['Stress', 'Anxiety', 'Depression', 'General','All'];
    final severities = ['All', 'Severe'];

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.healing, color: Colors.purple),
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
                  onChanged: (v) => setDialogState(() => remedyType = v!),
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
                  onChanged: (v) => setDialogState(() => targetDisease = v!),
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
                  onChanged: (v) => setDialogState(() => targetSeverity = v!),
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
                      const DropdownMenuItem<String?>(value: null, child: Text('None')),
                      ...subCategories.map<DropdownMenuItem<String?>>((sc) => DropdownMenuItem<String?>(
                        value: sc['Sub_Category_Code'] as String,
                        child: Text('${sc['Sub_Category_Code']} - ${sc['Sub_Category_Name']}'),
                      )).toList(),
                    ],
                    onChanged: (v) => setDialogState(() => selectedSubCategory = v),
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
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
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
                  durationMinutes: int.tryParse(durationController.text) ?? 15,
                  linkedSubCategory: selectedSubCategory,
                  resourceLink: resourceController.text,
                  imagePath: imageController.text,
                );
              }
                  : null,
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text('Save Remedy', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditRemedyDialog(dynamic remedy) async {
    final titleController = TextEditingController(text: remedy['Title'] ?? '');
    final descriptionController = TextEditingController(text: remedy['Description'] ?? '');
    final durationController = TextEditingController(text: '${remedy['Duration_Minutes'] ?? 15}');
    final resourceController = TextEditingController(text: remedy['Resource_Link'] ?? '');
    final imageController = TextEditingController(text: remedy['Image_Path'] ?? '');

    String remedyType = remedy['Remedy_Type'] ?? 'Exercise';
    String targetDisease = remedy['Target_Disease'] ?? 'Stress';
    String targetSeverity = remedy['Target_Severity'] ?? 'All';
    String? selectedSubCategory = remedy['Linked_Sub_Category_ID'];
    bool isActive = remedy['Is_Active'] == 1 || remedy['Is_Active'] == true;

    // NEW:
    final remedyTypes = ['Physical', 'Cognitive', 'Spiritual', 'Social'];
    final diseases = ['Stress', 'Anxiety', 'Depression', 'General', 'All'];
    final severities = ['All', 'Severe'];

    // Fallback checks for ALL dropdown values
    if (!remedyTypes.contains(remedyType)) remedyType = 'Physical';
    if (!diseases.contains(targetDisease)) targetDisease = 'General';
    if (!severities.contains(targetSeverity)) targetSeverity = 'All';

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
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
                  onChanged: (v) => setDialogState(() => remedyType = v!),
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
                  onChanged: (v) => setDialogState(() => targetDisease = v!),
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
                  onChanged: (v) => setDialogState(() => targetSeverity = v!),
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
                      const DropdownMenuItem<String?>(value: null, child: Text('None')),
                      ...subCategories.map<DropdownMenuItem<String?>>((sc) => DropdownMenuItem<String?>(
                        value: sc['Sub_Category_Code'] as String,
                        child: Text('${sc['Sub_Category_Code']} - ${sc['Sub_Category_Name']}'),
                      )).toList(),
                    ],
                    onChanged: (v) => setDialogState(() => selectedSubCategory = v),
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
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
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
                  durationMinutes: int.tryParse(durationController.text) ?? 15,
                  linkedSubCategory: selectedSubCategory,
                  resourceLink: resourceController.text,
                  imagePath: imageController.text,
                  isActive: isActive,
                );
              }
                  : null,
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text('Update Remedy', style: TextStyle(color: Colors.white)),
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
            backgroundColor: Colors.purple,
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
      builder: (context) => AlertDialog(
        title: const Text('Delete Remedy?'),
        content: const Text('This action cannot be undone. The remedy will be permanently removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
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
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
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
                      ? '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}'
                      : 'Tap to select'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 90)),
                    );
                    if (date != null) setDialogState(() => dueDate = date);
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
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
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
              label: const Text('Assign', style: TextStyle(color: Colors.white)),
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
          'advisor_id': widget.professionalId, // Using professionalId as advisor_id
          'due_date': dueDate?.toIso8601String(),
          'notes': notes,
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ ${data['message']}'),
            backgroundColor: Colors.purple,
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
  // ACTION DIALOGS
  // ============================================================================
  Future<void> _showProposeTimeDialog(dynamic referral, {bool isReschedule = false}) async {
    DateTime? selectedDate;
    TimeOfDay? selectedTime;
    final notesController = TextEditingController();
    int durationMinutes = 45;

    // Pre-fill with student's preferred date if reschedule
    if (isReschedule && referral['reschedule_request'] != null) {
      final prefDate = referral['reschedule_request']['preferred_date'];
      final prefTime = referral['reschedule_request']['preferred_time'];
      if (prefDate != null) {
        selectedDate = DateTime.tryParse(prefDate);
      }
      if (prefTime != null && prefTime.toString().contains(':')) {
        final parts = prefTime.toString().split(':');
        selectedTime = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 9,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    }

    // Fetch full referral details
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/professional/referral-details/${referral['external_ref_id']}'),
      );
      Navigator.pop(context); // Remove loading

      if (response.statusCode != 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load referral details')),
        );
        return;
      }

      final data = json.decode(response.body);
      if (!data['success']) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Error')),
        );
        return;
      }

      final fullReferral = data['referral'];

      await showDialog(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(isReschedule ? 'Reschedule Session' : 'Propose Session Time'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Student Info
                  Card(
                    color: Colors.purple.shade50,
                    child: ListTile(
                      dense: true,
                      title: Text(fullReferral['student']['name']),
                      subtitle: Text('${fullReferral['student']['arid_no']} • ${fullReferral['student']['department']}'),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Mental Health Context
                  if (fullReferral['mental_health'] != null) ...[
                    const Text('Mental Health Assessment:', style: TextStyle(fontWeight: FontWeight.bold)),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _getSeverityColor(fullReferral['mental_health']['severity']).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Severity: ${fullReferral['mental_health']['severity']}'),
                          Text('Stress: ${fullReferral['mental_health']['stress_percent']?.toStringAsFixed(1)}%'),
                          Text('Anxiety: ${fullReferral['mental_health']['anxiety_percent']?.toStringAsFixed(1)}%'),
                          Text('Depression: ${fullReferral['mental_health']['depression_percent']?.toStringAsFixed(1)}%'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Show previous proposal if reschedule
                  if (isReschedule && fullReferral['professional_proposed_date'] != null) ...[
                    const Text('Previous Proposal:', style: TextStyle(fontWeight: FontWeight.bold)),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'You proposed: ${fullReferral['professional_proposed_date']}',
                        style: TextStyle(color: Colors.orange.shade800),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Show student reschedule request if present
                  if (fullReferral['reschedule_request'] != null) ...[
                    const Text('Student Request:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Preferred: ${fullReferral['reschedule_request']['preferred_date']} at ${fullReferral['reschedule_request']['preferred_time']}'),
                          if (fullReferral['reschedule_request']['reason'] != null)
                            Text('Reason: ${fullReferral['reschedule_request']['reason']}',
                                style: const TextStyle(fontStyle: FontStyle.italic)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Advisor Notes
                  if (fullReferral['advisor_notes'] != null) ...[
                    const Text('Advisor Notes:', style: TextStyle(fontWeight: FontWeight.bold)),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(fullReferral['advisor_notes']),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const Divider(),
                  const Text('Propose Date & Time:', style: TextStyle(fontWeight: FontWeight.bold)),

                  ListTile(
                    title: const Text('Date'),
                    subtitle: Text(selectedDate != null
                        ? _formatDate(selectedDate!)
                        : 'Tap to select'),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: selectedDate ?? DateTime.now().add(const Duration(days: 1)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 30)),
                      );
                      if (date != null) setDialogState(() => selectedDate = date);
                    },
                  ),
                  ListTile(
                    title: const Text('Time'),
                    subtitle: Text(selectedTime != null
                        ? _formatTime(DateTime(
                      selectedDate?.year ?? DateTime.now().year,
                      selectedDate?.month ?? DateTime.now().month,
                      selectedDate?.day ?? DateTime.now().day,
                      selectedTime!.hour,
                      selectedTime!.minute,
                    ))
                        : 'Tap to select'),
                    trailing: const Icon(Icons.access_time),
                    onTap: () async {
                      final time = await showTimePicker(
                        context: context,
                        initialTime: selectedTime ?? TimeOfDay.now(),
                      );
                      if (time != null) setDialogState(() => selectedTime = time);
                    },
                  ),

                  DropdownButtonFormField<int>(
                    value: durationMinutes,
                    decoration: const InputDecoration(labelText: 'Duration'),
                    items: const [
                      DropdownMenuItem(value: 30, child: Text('30 minutes')),
                      DropdownMenuItem(value: 45, child: Text('45 minutes')),
                      DropdownMenuItem(value: 60, child: Text('60 minutes')),
                      DropdownMenuItem(value: 90, child: Text('90 minutes')),
                    ],
                    onChanged: (v) => setDialogState(() => durationMinutes = v!),
                  ),

                  const SizedBox(height: 12),
                  TextField(
                    controller: notesController,
                    decoration: InputDecoration(
                      labelText: isReschedule ? 'Response to Student' : 'Notes for Student',
                      hintText: isReschedule
                          ? 'e.g., I can accommodate your request, or here is an alternative...'
                          : 'Any preparation needed, documents to bring, etc.',
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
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

                  Navigator.pop(context);
                  await _submitProposedTime(
                    referralId: referral['external_ref_id'],
                    proposedDate: dateTime,
                    notes: notesController.text,
                    duration: durationMinutes,
                  );
                }
                    : null,
                child: Text(isReschedule ? 'Send Response' : 'Propose Time'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      Navigator.pop(context); // Remove loading if still showing
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  Future<void> _submitProposedTime({
    required int referralId,
    required DateTime proposedDate,
    required String notes,
    required int duration,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/external-referrals/$referralId/propose'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'proposed_date': proposedDate.toIso8601String(),
          'professional_notes': notes,
          'duration_minutes': duration,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text('✅ ${data['message']}'),
                backgroundColor: Colors.green          ),
        );
        _loadAllData();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to propose time'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showDeclineDialog(dynamic referral) async {
    final reasonController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Decline Referral'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Please provide a reason for declining. This helps the advisor find a better match.'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'e.g., Schedule conflict, not my specialty, etc.',
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(context);
              await _declineReferral(referral['external_ref_id'], reasonController.text);
            },
            child: const Text('Decline'),
          ),
        ],
      ),
    );
  }

  Future<void> _declineReferral(int referralId, String reason) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/professional/decline-referral/$referralId'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'decline_reason': reason}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'])),
        );
        _loadAllData();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to decline'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showUpdateAvailabilityDialog() async {
    final hoursController = TextEditingController(text: 'Mon-Fri 9AM-5PM');

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Availability'),
        content: TextField(
          controller: hoursController,
          decoration: const InputDecoration(
            labelText: 'Available Hours',
            hintText: 'e.g., Mon-Fri 9AM-5PM, Sat 10AM-2PM',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                final response = await http.post(
                  Uri.parse('$baseUrl/api/professional/update-availability/${widget.professionalId}'),
                  headers: {'Content-Type': 'application/json'},
                  body: json.encode({'available_hours': hoursController.text}),
                );

                if (response.statusCode == 200) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Availability updated')),
                  );
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
              Navigator.pop(context);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  Future<void> _markSessionCompleted(dynamic session) async {
    final notesController = TextEditingController();
    bool followUpRecommended = false;
    bool writeFeedback = false;  // ← ADD THIS LINE

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Complete Session'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: notesController,
              decoration: const InputDecoration(
                labelText: 'Session Notes',
                hintText: 'Outcome, recommendations, etc.',
              ),
              maxLines: 4,
            ),
            CheckboxListTile(
              title: const Text('Recommend follow-up session?'),
              value: followUpRecommended,
              onChanged: (v) => setState(() => followUpRecommended = v ?? false),
            ),
            CheckboxListTile(
              title: const Text('Write detailed feedback now?'),
              subtitle: const Text('Opens full feedback form with clinical observations'),
              value: writeFeedback,
              onChanged: (v) => setState(() => writeFeedback = v ?? false),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                final response = await http.post(
                  Uri.parse('$baseUrl/api/external-referrals/${session['external_ref_id']}/complete'),
                  headers: {'Content-Type': 'application/json'},
                  body: json.encode({
                    'outcome_notes': notesController.text,
                    'follow_up_recommended': followUpRecommended,
                  }),
                );

                if (response.statusCode == 200) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Session marked as completed')),
                  );
                  Navigator.pop(context);
                  _loadAllData();

                  // ✅ MOVED INSIDE — only navigate if user checked "Write feedback"
                  if (writeFeedback) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => SessionFeedbackScreen(
                          externalRefId: session['external_ref_id'],
                          professionalId: widget.professionalId,
                          studentAridNo: session['student_arid_no'] ?? session['Student_ARID_No'] ?? '',
                          studentName: session['student_name'] ?? 'Unknown',
                          sessionDate: session['final_session_date'] != null
                              ? DateTime.tryParse(session['final_session_date'])
                              : null,
                        ),
                      ),
                    );
                  }
                } else {
                  // API returned non-200 but didn't throw
                  final data = json.decode(response.body);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(data['message'] ?? 'Failed to complete session'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            child: const Text('Complete'),
          ),
        ],
      ),
    );
  }
  // ============================================================================
  // HELPER METHODS
  // ============================================================================
  Color _getUrgencyColor(String? urgency) {
    switch (urgency?.toLowerCase()) {
      case 'crisis':
        return Colors.red;
      case 'urgent':
        return Colors.orange;
      case 'normal':
      default:
        return Colors.blue;
    }
  }

  Color _getSeverityColor(String? severity) {
    switch (severity?.toLowerCase()) {
      case 'all':
        return Colors.blue;
      case 'severe':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatTime(DateTime date) {
    final hour = date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  String _formatDateTime(DateTime date) {
    return '${_formatDate(date)} at ${_formatTime(date)}';
  }

  bool _isPast(String? dateString) {
    if (dateString == null) return false;
    final date = DateTime.parse(dateString);
    return date.isBefore(DateTime.now());
  }

  bool _isToday(String? dateString) {
    if (dateString == null) return false;
    final date = DateTime.parse(dateString);
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  int _countTodaySessions() {
    return confirmedSessions.where((s) => _isToday(s['final_session_date'])).length;
  }

  List<dynamic> _getTodaySessions() {
    return confirmedSessions.where((s) => _isToday(s['final_session_date'])).toList();
  }

  // NEW: Student selector for remedy assignment
  Future<dynamic> _showStudentSelector() async {
    dynamic selectedStudent;

    // For professional, we need to fetch students from referrals or use a different endpoint
    // Using all students from confirmed/pending referrals as the pool
    final studentPool = allReferrals.map((r) => {
      'student_name': r['student_name'],
      'arid_no': r['student_arid_no'],
      'department': r['department'],
    }).toList();

    if (studentPool.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No students available. Students appear after referrals.')),
      );
      return null;
    }

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Select Student'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            itemCount: studentPool.length,
            itemBuilder: (context, index) {
              final s = studentPool[index];
              return ListTile(
                title: Text(s['student_name'] ?? 'Unknown'),
                subtitle: Text(s['arid_no'] ?? ''),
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
}