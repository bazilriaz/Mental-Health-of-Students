import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'weekly_question_screen.dart' as weeklyScreen;
import 'general_category_question_screen.dart';
import 'student_remedies_screen.dart';
import 'login_screen.dart';
import '../widgets/recovery_chart_widget.dart';
import '../widgets/calendar_widget.dart';
import 'StudentDailyCheckInScreen.dart';
import 'session_comparison_screen.dart';
import 'daily_report_comparison_screen.dart';

class StudentDashboardScreen extends StatefulWidget {
  final String? aridNo;
  final String? studentName;

  const StudentDashboardScreen({
    super.key,
    this.aridNo,
    this.studentName,
  });

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  final GlobalKey<State<RecoveryChartWidget>> _recoveryChartKey = GlobalKey();

  Map<String, dynamic>? currentHealthStatus;
  List<dynamic> weeklyCheckins = [];
  List<dynamic> dailyCheckins = [];
  List<dynamic> sessionHistory = [];
  int? nextSessionNumber;
  int? selectedSession;
  bool isLoading = true;
  String? errorMessage;

  // Remedies variables
  List<dynamic> activeRemedies = [];
  int completedRemediesCount = 0;
  bool hasAdvisorReferral = false;

  int? _currentDisplaySession;

  bool _isLoadingData = false;
  bool _isDisposed = false;
  bool _isLoadingRemedies = false;

  // 🆕 NOTIFICATION & MEETINGS VARIABLES
  List<dynamic> notifications = [];
  int unreadNotifications = 0;
  List<dynamic> advisorAppointments = [];
  bool _isLoadingNotifications = false;
  bool _isLoadingAppointments = false;

  String get safeAridNo {
    final arid = widget.aridNo;
    if (arid == null || arid.isEmpty || arid == 'null') {
      print('⚠️ WARNING: ARID is null/empty!');
      return 'Unknown';
    }
    return arid;
  }

  String get safeStudentName {
    final name = widget.studentName;
    if (name == null || name.isEmpty || name == 'null') {
      return 'Student';
    }
    return name;
  }

  @override
  void initState() {
    super.initState();
    print('========================================');
    print('Dashboard initState called');
    print('Widget ARID: ${widget.aridNo}');
    print('Safe ARID: $safeAridNo');
    print('========================================');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadDashboardData();
        _loadNotifications(); // 🆕 Load notifications
        _loadAdvisorAppointments(); // 🆕 Load appointments
      }
    });
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _safeSetState(VoidCallback fn) {
    if (mounted && !_isDisposed) {
      setState(fn);
    }
  }

  double _parseDouble(dynamic value, {double defaultValue = 0.0}) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? defaultValue;
    }
    return defaultValue;
  }

  Future<void> _loadDashboardData({bool force = false}) async {
    if (_isLoadingData && !force) {
      print('⚠️ Already loading data, skipping duplicate call');
      return;
    }

    if (!mounted || _isDisposed) {
      print('⚠️ Widget not mounted, aborting');
      return;
    }

    _isLoadingData = true;

    _safeSetState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      print('🚀 Starting dashboard data load...');

      await _fetchFinalResults();

      if (!mounted || _isDisposed) {
        print('⚠️ Widget disposed after _fetchFinalResults');
        return;
      }

      final latestSession = currentHealthStatus?['session_number'];

      // ✅ Fetch session history FIRST (needs currentHealthStatus for max session)
      await _fetchSessionHistory();

      // ✅ Then fetch checkins in parallel
      await Future.wait([
        _fetchWeeklyCheckins(),
        _fetchDailyCheckins(),
      ]);

      if (!mounted || _isDisposed) return;

      if (latestSession != null) {
        print('📌 Using session number from final results: $latestSession');
        _currentDisplaySession = latestSession;
        await _fetchStudentRemedies(specificSessionNumber: latestSession);
      } else {
        print('⚠️ No session number found, skipping remedies fetch');
      }

      print('✅ Dashboard data load completed successfully');
    } catch (e, stackTrace) {
      print('❌ Error in _loadDashboardData: $e');
      print('Stack trace: $stackTrace');
      _safeSetState(() => errorMessage = e.toString());
    } finally {
      _isLoadingData = false;
      _safeSetState(() => isLoading = false);
    }
  }

  // 🆕 LOAD NOTIFICATIONS
  Future<void> _loadNotifications() async {
    if (_isLoadingNotifications) return;
    _isLoadingNotifications = true;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/notifications/$safeAridNo'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          _safeSetState(() {
            notifications = data['notifications'] ?? [];
            unreadNotifications = data['unread_count'] ?? 0;
          });
          print('✅ Loaded ${notifications.length} notifications, $unreadNotifications unread');
        }
      }
    } catch (e) {
      print('Notifications error: $e');
    } finally {
      _isLoadingNotifications = false;
    }
  }

  // 🆕 LOAD ADVISOR APPOINTMENTS
  Future<void> _loadAdvisorAppointments() async {
    if (_isLoadingAppointments) return;
    _isLoadingAppointments = true;

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/student/appointments/$safeAridNo'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          _safeSetState(() {
            advisorAppointments = data['appointments'] ?? [];
          });
          print('✅ Loaded ${advisorAppointments.length} advisor appointments');
        }
      }
    } catch (e) {
      print('Appointments error: $e');
    } finally {
      _isLoadingAppointments = false;
    }
  }

  // 🆕 MARK NOTIFICATION AS READ
  Future<void> _markNotificationRead(int notificationId) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/api/notifications/$notificationId/read'),
      );
      _loadNotifications(); // Refresh
    } catch (e) {
      print('Mark read error: $e');
    }
  }

  // 🆕 MARK ALL NOTIFICATIONS AS READ
  Future<void> _markAllNotificationsRead() async {
    try {
      await http.post(
        Uri.parse('$baseUrl/api/notifications/$safeAridNo/mark-all-read'),
      );
      _loadNotifications();
    } catch (e) {
      print('Mark all read error: $e');
    }
  }

  // ============================================
  // 🆕 NEW APPOINTMENT ACTION METHODS - START
  // Paste these methods after _markAllNotificationsRead
  // ============================================

  // 🆕 CONFIRM APPOINTMENT
  Future<void> _confirmAppointment(int externalRefId) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final response = await http.post(
        Uri.parse('$baseUrl/api/notifications/appointments/$externalRefId/confirm'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'student_arid_no': safeAridNo}),
      ).timeout(const Duration(seconds: 10));

      if (mounted) Navigator.pop(context);

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Appointment confirmed with ${data['professional_name']}'),
            backgroundColor: Colors.green,
          ),
        );
        _loadNotifications();
        _loadAdvisorAppointments();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to confirm appointment'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // 🆕 REQUEST RESCHEDULE
  Future<void> _requestReschedule(int externalRefId) async {
    final dateController = TextEditingController();
    final timeController = TextEditingController();
    final reasonController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Request Reschedule'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: dateController,
                decoration: const InputDecoration(
                  labelText: 'Preferred Date (YYYY-MM-DD)',
                  hintText: '2026-03-05',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: timeController,
                decoration: const InputDecoration(
                  labelText: 'Preferred Time (HH:MM)',
                  hintText: '14:30',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  hintText: 'Have an exam on that day',
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (dateController.text.isEmpty || timeController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter date and time')),
                );
                return;
              }

              Navigator.pop(context);

              try {
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) => const Center(child: CircularProgressIndicator()),
                );

                final response = await http.post(
                  Uri.parse('$baseUrl/api/notifications/appointments/$externalRefId/reschedule'),
                  headers: {'Content-Type': 'application/json'},
                  body: json.encode({
                    'student_arid_no': safeAridNo,
                    'preferred_date': dateController.text,
                    'preferred_time': timeController.text,
                    'reason': reasonController.text,
                  }),
                ).timeout(const Duration(seconds: 10));

                if (mounted) Navigator.pop(context);

                final data = json.decode(response.body);

                if (response.statusCode == 200 && data['success'] == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Reschedule request sent successfully'),
                      backgroundColor: Colors.green,
                    ),
                  );
                  _loadNotifications();
                  _loadAdvisorAppointments();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(data['message'] ?? 'Failed to request reschedule'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
            },
            child: const Text('Send Request'),
          ),
        ],
      ),
    );
  }

  // 🆕 CANCEL APPOINTMENT
  Future<void> _cancelAppointment(int externalRefId) async {
    final reasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Appointment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Are you sure you want to cancel this appointment?'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'Personal emergency',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No, Keep It'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final response = await http.post(
        Uri.parse('$baseUrl/api/notifications/appointments/$externalRefId/cancel'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'student_arid_no': safeAridNo,
          'reason': reasonController.text,
        }),
      ).timeout(const Duration(seconds: 10));

      if (mounted) Navigator.pop(context);

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Appointment cancelled successfully'),
            backgroundColor: Colors.orange,
          ),
        );
        _loadNotifications();
        _loadAdvisorAppointments();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to cancel appointment'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  // 🆕 GET APPOINTMENT DETAILS
  Future<Map<String, dynamic>?> _getAppointmentDetails(int externalRefId) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/notifications/appointments/$externalRefId/details?student_arid_no=$safeAridNo'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data['appointment'];
        }
      }
      return null;
    } catch (e) {
      print('Get appointment details error: $e');
      return null;
    }
  }

  // 🆕 SHOW APPOINTMENT ACTION DIALOG
  void _showAppointmentActionDialog(int externalRefId) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    final details = await _getAppointmentDetails(externalRefId);

    if (mounted) Navigator.pop(context);

    if (details == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load appointment details')),
      );
      return;
    }

    final appointment = details['appointment'];
    final professional = details['professional'];
    final actions = details['actions_available'] as Map<String, dynamic>? ?? {};

    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.event_available, color: Colors.teal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Appointment with ${professional['name']}',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Professional Info
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        professional['name'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(professional['specialization'] ?? 'Mental Health Professional'),
                      if (professional['professional_email'] != null)
                        Text('Email: ${professional['professional_email']}', style: const TextStyle(fontSize: 12)),
                      if (professional['professional_phone'] != null)
                        Text('Phone: ${professional['professional_phone']}', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Appointment Details
                Text(
                  'Proposed Date & Time:',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                ),
                Text(
                  appointment['proposed_datetime'] != null
                      ? _formatDateTime(appointment['proposed_datetime'])
                      : 'Not scheduled yet',
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 8),

                // Status
                Row(
                  children: [
                    Text(
                      'Status: ',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: _getAppointmentStatusColor(appointment['status']).withAlpha(26),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: _getAppointmentStatusColor(appointment['status'])),
                      ),
                      child: Text(
                        appointment['status'],
                        style: TextStyle(
                          color: _getAppointmentStatusColor(appointment['status']),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),

                // Referral Details
                if (details['referral_details'] != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Referral Reason:',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                  ),
                  Text(details['referral_details']['referral_reason'] ?? 'Not specified'),
                  const SizedBox(height: 4),
                  Text(
                    'Urgency: ${details['referral_details']['urgency_level'] ?? 'Normal'}',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            // Action Buttons based on available actions
            if (actions['can_confirm'] == true)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _confirmAppointment(externalRefId);
                },
                icon: const Icon(Icons.check_circle),
                label: const Text('Confirm'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              ),

            if (actions['can_reschedule'] == true)
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _requestReschedule(externalRefId);
                },
                icon: const Icon(Icons.schedule),
                label: const Text('Reschedule'),
              ),

            if (actions['can_cancel'] == true)
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _cancelAppointment(externalRefId);
                },
                icon: const Icon(Icons.cancel, color: Colors.red),
                label: const Text('Cancel', style: TextStyle(color: Colors.red)),
              ),

            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    }
  }

  // 🆕 FORMAT DATE TIME
  String _formatDateTime(String? dateTimeStr) {
    if (dateTimeStr == null) return 'Not specified';
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      final months = ['January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December'];

      final dayName = days[dateTime.weekday - 1];
      final monthName = months[dateTime.month - 1];
      final hour = dateTime.hour > 12 ? dateTime.hour - 12 : dateTime.hour;
      final ampm = dateTime.hour >= 12 ? 'PM' : 'AM';
      final minute = dateTime.minute.toString().padLeft(2, '0');

      return '$dayName, $monthName ${dateTime.day}, ${dateTime.year} at $hour:$minute $ampm';
    } catch (e) {
      return dateTimeStr;
    }
  }

  // 🆕 GET APPOINTMENT STATUS COLOR
  Color _getAppointmentStatusColor(String status) {
    switch (status) {
      case 'Confirmed':
        return Colors.green;
      case 'Proposed':
        return Colors.orange;
      case 'Reschedule_Requested':
        return Colors.blue;
      case 'Cancelled':
        return Colors.red;
      case 'Completed':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }

  // ============================================
  // 🆕 NEW APPOINTMENT ACTION METHODS - END
  // ============================================

  Future<void> _fetchFinalResults() async {
    final url = '$baseUrl/api/results/final/$safeAridNo';
    print('🚀 FETCHING FINAL RESULTS: $url');

    try {
      final response = await http.get(
        Uri.parse(url),
      ).timeout(const Duration(seconds: 10));

      print('📡 Response Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true) {
          _safeSetState(() {
            currentHealthStatus = data;
            _currentDisplaySession = data['session_number'];
          });

          // ✅ REMOVED: Don't build session history here — let _fetchSessionHistory handle it
          // _fetchSessionHistory() runs AFTER this in _loadDashboardData() and will populate properly

          print('✅ SUCCESS: Results loaded for Session ${data['session_number']}!');
        } else {
          print('❌ API returned success=false: ${data['message']}');
          throw Exception(data['message'] ?? 'Failed to load results');
        }
      } else {
        print('❌ HTTP Error: ${response.statusCode}');
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ EXCEPTION in _fetchFinalResults: $e');
      throw e;
    }
  }

  // ✅ TRUE FALLBACK: Only used when ALL session history APIs fail
  void _buildSessionHistoryFromFinalResults(Map<String, dynamic> data) {
    // Only add if sessionHistory is still empty after all API attempts
    if (sessionHistory.isNotEmpty) {
      print('⚠️ sessionHistory already populated, skipping fallback');
      return;
    }

    final sessionNum = data['session_number'] as int? ?? 1;
    final percentages = data['percentages'] as Map<String, dynamic>? ?? {};
    final overallLevel = data['overall_level']?.toString() ?? 'Low';
    final completedAt = data['completed_at']?.toString() ?? DateTime.now().toIso8601String();

    final sessionEntry = {
      'session_number': sessionNum,
      'date': completedAt,
      'severity': overallLevel,
      'stress_percent': (percentages['Stress'] as num?)?.toDouble() ?? 0.0,
      'anxiety_percent': (percentages['Anxiety'] as num?)?.toDouble() ?? 0.0,
      'depression_percent': (percentages['Depression'] as num?)?.toDouble() ?? 0.0,
    };

    _safeSetState(() {
      sessionHistory = [sessionEntry];
    });

    print('✅ Built session history from final results: Session $sessionNum');
  }
  Future<void> _fetchSessionHistory() async {
    if (!mounted || _isDisposed) return;

    // ✅ STRATEGY: Since /api/student/sessions/ returns 401 and /history/ returns 404,
    // we fetch individual session details for sessions 1 through maxSession.
    // We determine maxSession from /api/results/final/ which DOES work.

    final List<Map<String, dynamic>> discoveredSessions = [];
    int maxSessionToTry = 1;

    // First, get the latest session number from currentHealthStatus (already loaded)
    if (currentHealthStatus != null && currentHealthStatus!['success'] == true) {
      maxSessionToTry = (currentHealthStatus!['session_number'] as num?)?.toInt() ?? 1;
    }

    print('========================================');
    print('📡 _fetchSessionHistory START');
    print('📡 maxSessionToTry: $maxSessionToTry');
    print('📡 currentHealthStatus session_number: ${currentHealthStatus?['session_number']}');
    print('========================================');

    // Try to fetch each session individually from /api/student/session-details/
    final futures = <Future<Map<String, dynamic>?>>[];
    for (int s = 1; s <= maxSessionToTry; s++) {
      futures.add(_fetchSingleSessionDetails(s));
    }

    final results = await Future.wait(futures);

    print('📡 All ${results.length} session detail requests completed');

    for (int i = 0; i < results.length; i++) {
      final data = results[i];
      print('📡 Session ${i+1}: data is null = ${data == null}');

      if (data != null) {
        final sessionNum = i + 1;
        final result = data['result'] as Map<String, dynamic>? ?? {};
        final percentages = result['deepdive_percentages'] as Map<String, dynamic>? ??
            result['percentages'] as Map<String, dynamic>? ?? {};
        final severity = result['severity']?.toString() ?? 'Low';
        final completedAt = result['completed_at']?.toString() ??
            result['created_at']?.toString() ?? DateTime.now().toIso8601String();

        print('📡 Session $sessionNum: severity=$severity, stress=${percentages['Stress']}, anxiety=${percentages['Anxiety']}, depression=${percentages['Depression']}');

        discoveredSessions.add({
          'session_number': sessionNum,
          'date': completedAt,
          'severity': severity,
          'stress_percent': (percentages['Stress'] as num?)?.toDouble() ?? 0.0,
          'anxiety_percent': (percentages['Anxiety'] as num?)?.toDouble() ?? 0.0,
          'depression_percent': (percentages['Depression'] as num?)?.toDouble() ?? 0.0,
        });
      }
    }

    print('📡 discoveredSessions length: ${discoveredSessions.length}');

    if (discoveredSessions.isNotEmpty) {
      // Sort newest first
      discoveredSessions.sort((a, b) {
        final aNum = (a['session_number'] as num?)?.toInt() ?? 0;
        final bNum = (b['session_number'] as num?)?.toInt() ?? 0;
        return bNum.compareTo(aNum);
      });

      _safeSetState(() {
        sessionHistory = discoveredSessions;
        nextSessionNumber = maxSessionToTry + 1;
      });
      print('✅ SET sessionHistory to ${sessionHistory.length} sessions');
      for (final s in sessionHistory) {
        print('   - Session ${s['session_number']}: ${s['severity']}');
      }
    } else {
      print('❌ Could not discover any sessions from individual details API');
    }

    print('========================================');
    print('📡 _fetchSessionHistory END');
    print('========================================');
  }

  // ✅ NEW: Fetch a single session's details
  Future<Map<String, dynamic>?> _fetchSingleSessionDetails(int sessionNumber) async {
    try {
      final url = '$baseUrl/api/student/session-details/$safeAridNo/$sessionNumber';
      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          return data;
        }
      }
    } catch (e) {
      // Session might not exist, that's ok
    }
    return null;
  }

  Future<void> _fetchWeeklyCheckins() async {
    if (!mounted || _isDisposed) return;

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/weekly-checkins/$safeAridNo'))
          .timeout(const Duration(seconds: 10));

      if (!mounted || _isDisposed) return;

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _safeSetState(() => weeklyCheckins = data is List ? data : []);
        print('✅ Loaded ${weeklyCheckins.length} weekly checkins');
      }
    } catch (e) {
      print('Weekly checkins error: $e');
    }
  }

  Future<void> _fetchDailyCheckins() async {
    if (!mounted || _isDisposed) return;

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/daily-checkins/$safeAridNo'))
          .timeout(const Duration(seconds: 10));

      if (!mounted || _isDisposed) return;

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _safeSetState(() => dailyCheckins = data is List ? data : []);
        print('✅ Loaded ${dailyCheckins.length} daily checkins');
      }
    } catch (e) {
      print('Daily checkins error: $e');
    }
  }

  Future<void> _fetchStudentRemedies({int? specificSessionNumber}) async {
    if (!mounted || _isDisposed) return;

    if (_isLoadingRemedies) {
      print('⚠️ Already loading remedies, skipping duplicate');
      return;
    }

    _isLoadingRemedies = true;

    try {
      final sessionNumber = specificSessionNumber ?? currentHealthStatus?['session_number'] ?? 1;

      print('📡 Fetching remedies for Session: $sessionNumber');

      final url = '$baseUrl/api/get-student-remedies?arid_no=$safeAridNo&session_number=$sessionNumber';

      print('📡 Remedies URL: $url');

      final response = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (!mounted || _isDisposed) {
        print('⚠️ Widget disposed after remedies API call');
        return;
      }

      print('📡 Remedies Response Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final rawRemedies = data['remedies'] ?? [];
          final uniqueRemedies = _removeDuplicateRemedies(rawRemedies);

          _safeSetState(() {
            activeRemedies = uniqueRemedies;
            completedRemediesCount = data['completed_count'] ?? 0;
            hasAdvisorReferral = data['has_advisor'] ?? false;
          });
          print('✅ Loaded ${uniqueRemedies.length} unique remedies for Session $sessionNumber');
        } else {
          print('❌ Remedies API returned success=false: ${data['message']}');
        }
      } else {
        print('❌ Remedies HTTP Error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Remedies fetch error: $e');
    } finally {
      _isLoadingRemedies = false;
    }
  }

  List<dynamic> _removeDuplicateRemedies(List<dynamic> remedies) {
    final seenIds = <dynamic>{};
    final unique = <dynamic>[];

    for (final remedy in remedies) {
      final id = remedy['Remedy_ID'];
      if (id != null && !seenIds.contains(id)) {
        seenIds.add(id);
        unique.add(remedy);
      }
    }

    if (remedies.length != unique.length) {
      print('Removed duplicates: ${remedies.length} -> ${unique.length} remedies');
    }
    return unique;
  }

  void _goToWeeklyQuestions() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => weeklyScreen.WeeklyQuestionScreen(
          aridNo: safeAridNo,
          onSubmit: () {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                _isLoadingData = false;
                _loadDashboardData(force: true);
              }
            });
          },
        ),
      ),
    );
  }

  void _goToDailyQuestions() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StudentDailyCheckInScreen(
          aridNo: safeAridNo,
          studentName: safeStudentName,
        ),
      ),
    ).then((result) {
      if (result == true && mounted) {
        _loadDashboardData(force: true);

        // ✅ ADD THIS — force recovery chart to refresh
        (_recoveryChartKey.currentState as dynamic)?.refresh();
      }
    });
  }
  void _goToDailyReportComparison() {   // ← Line 311: START PASTING HERE
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DailyReportComparisonScreen(
          aridNo: safeAridNo,
          studentName: safeStudentName,
          baseUrl: baseUrl.trim(),
        ),
      ),
    ).then((result) {
      if (result == true && mounted) {
        _loadDashboardData(force: true);
      }
    });
  }   // ← Line 327: END of new method



  void _goToGeneralCategory() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GeneralCategoryQuestionScreen(
          studentData: {
            'arid_no': safeAridNo,
            'aridNo': safeAridNo,
            'student_name': safeStudentName,
            'studentName': safeStudentName,
          },
        ),
      ),
    ).then((result) {
      print('Returned from GeneralCategoryQuestionScreen with result: $result');
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          _isLoadingData = false;
          _loadDashboardData(force: true);
        }
      });
    });
  }

  void _goToRemediesScreen() {
    final currentSession = currentHealthStatus?['session_number'] ?? 1;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StudentRemediesScreen(
          aridNo: safeAridNo,
          remedies: activeRemedies,
          completedCount: completedRemediesCount,
          hasAdvisorReferral: hasAdvisorReferral,
          sessionNumber: currentSession,
          onRemedyUpdated: () {
            _fetchStudentRemedies(specificSessionNumber: currentSession);
          },
        ),
      ),
    ).then((_) {
      _fetchStudentRemedies(specificSessionNumber: currentSession);
    });
  }

  void _viewSessionDetails(int sessionNumber) async {
    print('========================================');
    print('🚀 VIEW SESSION DETAILS CLICKED');
    print('Session Number: $sessionNumber');
    print('ARID: $safeAridNo');
    print('========================================');

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final url = '$baseUrl/api/student/session-details/$safeAridNo/$sessionNumber';
      print('📡 Calling URL: $url');

      final response = await http.get(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 15));

      print('📡 Response Status: ${response.statusCode}');

      if (mounted) Navigator.pop(context);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('✅ Parsed JSON success: ${data['success']}');

        if (data['success'] == true) {
          print('✅ Showing session details dialog');
          _showSessionDetailsDialog(data, sessionNumber);
        } else {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error: ${data['message']}')),
            );
          }
        }
      } else {
        print('❌ HTTP Error: ${response.statusCode}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Server error: ${response.statusCode}')),
          );
        }
      }
    } catch (e, stackTrace) {
      print('❌ EXCEPTION: $e');
      print('Stack trace: $stackTrace');
      if (mounted) Navigator.pop(context);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading session details: $e')),
        );
      }
    }
  }
  void _showSessionDetailsDialog(Map<String, dynamic> data, int sessionNumber) {
    print('=== FLUTTER RECEIVED FULL DATA ===');
    print(json.encode(data));
    print('===================================');

    final result = data['result'] as Map<String, dynamic>? ?? {};
    final allResponses = data['deepdive']['responses'] as List<dynamic>? ?? [];

    print('=== PROCESSING ${allResponses.length} RESPONSES ===');

    final percentages = result['deepdive_percentages'] as Map<String, dynamic>? ??
        result['percentages'] as Map<String, dynamic>? ?? {};

    final severity = result['severity']?.toString() ?? 'Low';
    final issues = result['dominant_issues'] as List<dynamic>? ?? [];
    final isCompleted = result['is_completed'] as bool? ?? false;

    Color severityColor;
    switch (severity.toLowerCase()) {
      case 'high':
        severityColor = Colors.red;
        break;
      case 'moderate':
        severityColor = Colors.orange;
        break;
      default:
        severityColor = Colors.green;
    }

    // ✅ FIXED: Map 0-4 scale to text labels
    String getAnswerLabel(int value) {
      switch (value) {
        case 4: return 'Always';
        case 3: return 'Often';
        case 2: return 'Sometimes';
        case 1: return 'Rarely';
        case 0:
        default: return 'Never';
      }
    }

    // ✅ FIXED: Color based on 0-4 scale
    Color getAnswerColor(int value) {
      switch (value) {
        case 4: return Colors.red;      // Always = High risk
        case 3: return Colors.orange;   // Often = Medium-High
        case 2: return Colors.amber;    // Sometimes = Medium
        case 1: return Colors.lightGreen; // Rarely = Low-Medium
        case 0:
        default: return Colors.green;   // Never = Low risk
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.95,
        maxChildSize: 0.95,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                // Header Section
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Session $sessionNumber Results',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isCompleted ? 'Completed Assessment' : 'Screening Only',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isCompleted ? Colors.green.shade700 : Colors.orange.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: severityColor.withAlpha(77)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Overall Severity:',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: severityColor.withAlpha(26),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: severityColor),
                                  ),
                                  child: Text(
                                    severity,
                                    style: TextStyle(
                                      color: severityColor,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _buildDetailProgressBar('Stress', percentages['Stress'] ?? 0, Colors.orange),
                            _buildDetailProgressBar('Anxiety', percentages['Anxiety'] ?? 0, Colors.blue),
                            _buildDetailProgressBar('Depression', percentages['Depression'] ?? 0, Colors.purple),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Issues Section
                if (issues.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Issues Identified:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: issues.map((issue) => Chip(
                            label: Text(issue.toString()),
                            backgroundColor: Colors.orange.shade50,
                            side: BorderSide(color: Colors.orange.shade200),
                          )).toList(),
                        ),
                      ],
                    ),
                  ),
                ],

                // All Questions Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: Colors.grey.shade100,
                  child: Row(
                    children: [
                      const Icon(Icons.question_answer, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        'All Questions & Answers (${allResponses.length})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),

                // All Questions List
                Expanded(
                  child: allResponses.isEmpty
                      ? const Center(
                    child: Text(
                      'No questions attempted',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                      : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: allResponses.length,
                    itemBuilder: (context, index) {
                      final item = allResponses[index];

                      // ✅ CRITICAL FIX: Use correct field names from backend
                      // Backend sends: answer_value, answer_label, category, category_name, sub_category
                      final dynamic rawAnswer = item['answer_value'];  // Changed from 'answer'
                      final int answerValue = rawAnswer is int ? rawAnswer : (int.tryParse(rawAnswer.toString()) ?? 0);

                      // Debug print for first 10 items
                      if (index < 10) {
                        print('Q$index: answer_value=$rawAnswer -> parsed=$answerValue');
                      }

                      final category = item['category']?.toString() ?? 'General';
                      final subCategory = item['category_name']?.toString() ?? item['sub_category']?.toString() ?? '';

                      // Determine question type based on sub_category or category_name
                      final bool isGeneralScreening = subCategory.isEmpty || subCategory == 'null';
                      final String questionType = isGeneralScreening ? 'General' : 'DeepDive';

                      // Get text label and color
                      final answerLabel = getAnswerLabel(answerValue);
                      final answerColor = getAnswerColor(answerValue);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  // Question Type Chip
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isGeneralScreening
                                          ? Colors.blue.shade100
                                          : Colors.indigo.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      questionType,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isGeneralScreening
                                            ? Colors.blue.shade900
                                            : Colors.indigo.shade900,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  // Category chip
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.teal.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      category,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.teal.shade900,
                                      ),
                                    ),
                                  ),
                                  if (subCategory.isNotEmpty && subCategory != 'null') ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        subCategory,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const Spacer(),
                                  // Answer Label
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: answerColor.withAlpha(26),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: answerColor),
                                    ),
                                    child: Text(
                                      'Answer: $answerLabel',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: answerColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                item['question']?.toString() ?? 'Question not available',
                                style: const TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailProgressBar(String label, dynamic percentage, Color color) {
    final pct = (percentage as num).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(label, style: const TextStyle(fontSize: 12)),
          ),
          Expanded(
            child: LinearProgressIndicator(
              value: pct / 100,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${pct.toStringAsFixed(1)}%',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  void _viewDailyReport() {
    if (dailyCheckins.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No daily check-ins yet')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Daily Check-in History',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),

                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Daily Severity Score',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Calculated from Mood, Sleep, and Stress vs your Session Baseline',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: dailyCheckins.length,
                    itemBuilder: (context, index) {
                      final checkin = dailyCheckins[index];

                      final mood = _parseDouble(checkin['Mood_Score'], defaultValue: 5);
                      final sleep = _parseDouble(checkin['Sleep_Hours'], defaultValue: 7);
                      final stress = _parseDouble(checkin['Stress_Level'], defaultValue: 5);

                      final moodSev = ((10 - mood) / 9 * 100);
                      final stressSev = ((stress - 1) / 9 * 100);
                      final sleepSev = (sleep >= 7 && sleep <= 9) ? 0.0 : (8 - sleep).abs() * 12.0;
                      final dailySeverity = (moodSev + stressSev + sleepSev) / 3.0;

                      final storedSeverity = checkin['Daily_Severity_Score'];
                      final severity = storedSeverity != null
                          ? _parseDouble(storedSeverity)
                          : dailySeverity;

                      final baseline = _parseDouble(checkin['Baseline_Overall'], defaultValue: 46.0);
                      final improvementRaw = checkin['Improvement_From_Baseline'];
                      final improvement = improvementRaw != null
                          ? _parseDouble(improvementRaw)
                          : ((baseline - severity) / baseline * 100);

                      final status = checkin['Day_Status']?.toString() ?? 'Same';
                      final color = checkin['Calendar_Color']?.toString() ?? 'yellow';

                      final statusColor = _getStatusColor(color);

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        elevation: 2,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 16,
                                        backgroundColor: statusColor,
                                        child: const Icon(
                                          Icons.calendar_today,
                                          color: Colors.white,
                                          size: 14,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Text(
                                        _formatDate(checkin['Checkin_Date']?.toString()),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withAlpha(26),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: statusColor),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        color: statusColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 12),

                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Daily Severity',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${severity.toStringAsFixed(1)}%',
                                          style: TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: _getDailySeverityColor(severity),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'vs Baseline',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${improvement >= 0 ? '+' : ''}${improvement.toStringAsFixed(1)}%',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: improvement >= 0
                                              ? Colors.green
                                              : Colors.red,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              const Divider(height: 16),

                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceAround,
                                children: [
                                  _buildMetric('Mood', '${mood.toStringAsFixed(0)}/10', Icons.sentiment_satisfied),
                                  _buildMetric('Sleep', '${sleep.toStringAsFixed(1)}h', Icons.bedtime),
                                  _buildMetric('Stress', '${stress.toStringAsFixed(0)}', Icons.psychology),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetric(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Color _getStatusColor(String color) {
    switch (color) {
      case 'green': return Colors.green;
      case 'lightgreen': return Colors.lightGreen;
      case 'yellow': return Colors.amber;
      case 'orange': return Colors.orange;
      case 'red': return Colors.red;
      default: return Colors.grey;
    }
  }

  Color _getDailySeverityColor(double severity) {
    if (severity < 30) return Colors.green;
    if (severity < 60) return Colors.orange;
    return Colors.red;
  }

  void _viewWeeklyReport() {
    if (weeklyCheckins.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No weekly check-ins yet')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Weekly Check-in History',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    controller: scrollController,
                    itemCount: weeklyCheckins.length,
                    itemBuilder: (context, index) {
                      final checkin = weeklyCheckins[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        elevation: 2,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.purple.shade100,
                            child: const Icon(Icons.calendar_view_week, color: Colors.purple, size: 16),
                          ),
                          title: Text('Week of ${_formatDate(checkin['Week_Start_Date']?.toString())}'),
                          subtitle: Text(
                            'Mood: ${checkin['Avg_Mood_Score'] ?? 'N/A'}/10 • Productivity: ${checkin['Productivity_Score'] ?? 'N/A'}/10',
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
  void _showSessionComparisonScreen() {
    if (sessionHistory.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Need at least 2 sessions to compare'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SessionComparisonScreen(
          sessionHistory: sessionHistory,
          studentName: safeStudentName,
        ),
      ),
    );
  }
  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning!';
    if (hour < 17) return 'Good afternoon!';
    return 'Good evening!';
  }

  // 🔴 LOGOUT FUNCTION - Updated to use direct navigation
  void _logout() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text('Are you sure you want to logout?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                // Navigate to login screen and clear all previous routes
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                      (Route<dynamic> route) => false,
                );
              },
              child: const Text('Logout', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text('Dashboard', style: TextStyle(color: Colors.black)),
        actions: [
          // 🆕 NOTIFICATION BELL WITH BADGE
          Stack(
            children: [
              IconButton(
                icon: const Icon(Icons.notifications, color: Colors.indigo),
                onPressed: () => _showNotificationsDialog(),
              ),
              if (unreadNotifications > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      '$unreadNotifications',
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.indigo),
            onPressed: () {
              print('Manual refresh clicked');
              _isLoadingData = false;
              _loadDashboardData(force: true);
              _loadNotifications();
              _loadAdvisorAppointments();
            },
          ),
          // 🔴 LOGOUT BUTTON - Added to AppBar actions
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : RefreshIndicator(
        onRefresh: () async {
          _isLoadingData = false;
          await _loadDashboardData(force: true);
          await _loadNotifications();
          await _loadAdvisorAppointments();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: _buildDashboardContent(),
        ),
      ),
    );
  }

  // 🆕 SHOW NOTIFICATIONS DIALOG - FIXED
  void _showNotificationsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Text('Notifications'),
            if (unreadNotifications > 0)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unreadNotifications new',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: notifications.isEmpty
              ? const Center(child: Text('No notifications yet'))
              : ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notif = notifications[index];

              // ✅ FIXED: Handle is_read as int (0/1), bool, or null
              final dynamic rawIsRead = notif['is_read'];
              final bool isRead = rawIsRead == true || rawIsRead == 1 || rawIsRead == 'true';

              final relatedId = notif['related_id'];
              final type = notif['type']?.toString() ?? '';

              // ✅ DEBUG: Print what we received
              print('🔔 NOTIFICATION #$index: type="$type", relatedId=$relatedId, isRead=$isRead (raw=$rawIsRead)');

              // ✅ FIXED: Include all actual backend notification types
              final isAppointmentNotification =
                  type == 'Therapy_Session_Available' ||
                      type == 'External_Session_Available' ||
                      type == 'External_Support_Referral' ||
                      type == 'External_Referral_Initiated' ||
                      type == 'Appointment_Request_Submitted' ||
                      type == 'Proposed' ||
                      type == 'Appointment_Proposed' ||
                      type == 'Reschedule_Proposed' ||
                      type == 'Meeting_Scheduled' ||
                      (type.contains('Appointment') && !type.contains('Confirmed') && !type.contains('Cancelled')) ||
                      (type.contains('Proposed') && !type.contains('Confirmed')) ||
                      (type.contains('Meeting') && !type.contains('Completed'));

              // ✅ DEBUG: Print if button will show
              print('   → isAppointmentNotification=$isAppointmentNotification, relatedId=${relatedId != null ? 'EXISTS' : 'NULL'}');

              return ListTile(
                leading: Icon(
                  _getNotificationIcon(type),
                  color: isRead ? Colors.grey : Colors.indigo,
                ),
                title: Text(
                  notif['title'] ?? 'No Title',
                  style: TextStyle(
                    fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notif['message'] ?? ''),
                    Text(
                      _formatDate(notif['created_at']?.toString()),
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                  ],
                ),
                tileColor: isRead ? null : Colors.indigo.shade50,
                trailing: isAppointmentNotification
                    ? (relatedId != null
                    ? ElevatedButton(
                  onPressed: () {
                    if (!isRead) {
                      _markNotificationRead(notif['notification_id']);
                    }
                    Navigator.pop(context);
                    _showAppointmentActionDialog(relatedId);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('Action', style: TextStyle(fontSize: 12)),
                )
                    : ElevatedButton(
                  onPressed: () {
                    if (!isRead) {
                      _markNotificationRead(notif['notification_id']);
                    }
                    Navigator.pop(context);
                    _showAdvisorMeetingsDialog();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const Text('View', style: TextStyle(fontSize: 12)),
                ))
                    : null,
                onTap: () {
                  if (!isRead) {
                    _markNotificationRead(notif['notification_id']);
                  }
                  Navigator.pop(context);
                  if (type.contains('Meeting')) {
                    _showAdvisorMeetingsDialog();
                  }
                },
              );
            },
          ),
        ),
        actions: [
          if (unreadNotifications > 0)
            TextButton(
              onPressed: () {
                _markAllNotificationsRead();
                Navigator.pop(context);
              },
              child: const Text('Mark All Read'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'Meeting_Scheduled':
        return Icons.event_available;
      case 'Meeting_Cancelled':
        return Icons.event_busy;
      case 'Meeting_Rescheduled':
        return Icons.update;
      case 'Meeting_Completed':
        return Icons.check_circle;
      case 'Referral_Created':
        return Icons.assignment_ind;
      case 'Referral_Resolved':
        return Icons.done_all;
      case 'Feedback_Available':
        return Icons.feedback;
      case 'Appointment_Request_Submitted':
        return Icons.send;
      case 'Therapy_Session_Available':
      case 'External_Session_Available':
        return Icons.medical_services;
      case 'External_Support_Referral':
      case 'External_Referral_Initiated':
        return Icons.person_add;
      case 'Appointment_Confirmed':
        return Icons.check_circle;
      case 'Appointment_Cancelled':
        return Icons.cancel;
      case 'Proposed':
      case 'Appointment_Proposed':
      case 'Reschedule_Proposed':
        return Icons.event_available;
      default:
        return Icons.notifications;
    }
  }

  // 🆕 SHOW ADVISOR MEETINGS DIALOG - UPDATED WITH ACTION BUTTONS
  void _showAdvisorMeetingsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('My Advisor Meetings'),
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: advisorAppointments.isEmpty
              ? const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.calendar_today, size: 64, color: Colors.grey),
                SizedBox(height: 16),
                Text('No meetings scheduled'),
                Text('Your advisor will schedule meetings with you'),
              ],
            ),
          )
              : ListView.builder(
            itemCount: advisorAppointments.length,
            itemBuilder: (context, index) {
              final appt = advisorAppointments[index];
              final date = DateTime.parse(appt['appointment_date']);
              final isUpcoming = date.isAfter(DateTime.now());
              final externalRefId = appt['external_ref_id'];

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                color: isUpcoming ? Colors.teal.shade50 : Colors.grey.shade100,
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        isUpcoming ? Icons.event_available : Icons.event_busy,
                        color: isUpcoming ? Colors.teal : Colors.grey,
                      ),
                      title: Text('Meeting with ${appt['advisor_name']}'),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${date.day}/${date.month}/${date.year} at ${date.hour}:${date.minute.toString().padLeft(2, '0')}'),
                          Text('Status: ${appt['status']}'),
                          if (appt['office_location'] != null)
                            Text('Location: ${appt['office_location']}'),
                        ],
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _getAppointmentStatusColor(appt['status']),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          appt['status'],
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                    ),
                    // 🆕 ADD ACTION BUTTONS FOR APPOINTMENTS
                    if (isUpcoming && externalRefId != null &&
                        (appt['status'] == 'Proposed' || appt['status'] == 'Confirmed'))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Row(
                          children: [
                            if (appt['status'] == 'Proposed')
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(context);
                                    _confirmAppointment(externalRefId).then((_) => _loadAdvisorAppointments());
                                  },
                                  icon: const Icon(Icons.check, size: 16),
                                  label: const Text('Confirm', style: TextStyle(fontSize: 12)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                  ),
                                ),
                              ),
                            if (appt['status'] == 'Proposed') const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _requestReschedule(externalRefId).then((_) => _loadAdvisorAppointments());
                                },
                                icon: const Icon(Icons.schedule, size: 16),
                                label: const Text('Reschedule', style: TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _cancelAppointment(externalRefId).then((_) => _loadAdvisorAppointments());
                                },
                                icon: const Icon(Icons.cancel, size: 16, color: Colors.red),
                                label: const Text('Cancel', style: TextStyle(fontSize: 12, color: Colors.red)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red,
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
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
          Text(
            'Failed to load dashboard',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {
              _isLoadingData = false;
              _loadDashboardData(force: true);
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardContent() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🆕 UPCOMING ADVISOR MEETINGS ALERT
          if (advisorAppointments.any((a) {
            final date = DateTime.parse(a['appointment_date']);
            return (a['status'] == 'Scheduled' || a['status'] == 'Pending')
                && date.isAfter(DateTime.now());
          })) ...[
            _buildUpcomingMeetingAlert(),
            const SizedBox(height: 16),
          ],

          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(4, 20, 4, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _greeting,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  safeStudentName,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'ARID: $safeAridNo',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ✅ Always show Assessment History (even when empty)
          _buildSessionHistorySection(),
          const SizedBox(height: 16),

          _buildMainActionButtons(),

          const SizedBox(height: 16),

          _buildRemediesSection(),

          const SizedBox(height: 16),

          _buildViewReports(),

          const SizedBox(height: 16),

          _buildHealthStatusWithProgress(),

          const SizedBox(height: 12),

          RecoveryChartWidget(
            key: _recoveryChartKey,     // ✅ ADD THIS
            aridNo: safeAridNo,
            baseUrl: baseUrl.trim(),
          ),

          const SizedBox(height: 12),

          SizedBox(
            height: 180,
            child: CalendarWidget(
              key: UniqueKey(),
              aridNo: safeAridNo,
              baseUrl: baseUrl.trim(),
            ),
          ),
        ],
      ),
    );
  }

  // 🆕 BUILD UPCOMING MEETING ALERT - UPDATED WITH ACTION BUTTONS
  Widget _buildUpcomingMeetingAlert() {
    final upcoming = advisorAppointments.firstWhere((a) {
      final date = DateTime.parse(a['appointment_date']);
      return (a['status'] == 'Confirmed' || a['status'] == 'Proposed' || a['status'] == 'Reschedule_Requested')
          && date.isAfter(DateTime.now());
    }, orElse: () => null);

    if (upcoming == null) return const SizedBox.shrink();

    final date = DateTime.parse(upcoming['appointment_date']);
    final daysUntil = date.difference(DateTime.now()).inDays;
    final externalRefId = upcoming['external_ref_id'];
    final status = upcoming['status'];

    return InkWell(
      onTap: () => _showAdvisorMeetingsDialog(),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.teal.shade400, Colors.teal.shade600],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.teal.shade200,
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.event_available, color: Colors.white, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Upcoming Meeting with Advisor',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${upcoming['advisor_name']}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${date.day}/${date.month}/${date.year} at ${date.hour}:${date.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 14,
                        ),
                      ),
                      if (daysUntil == 0)
                        const Text(
                          'TODAY!',
                          style: TextStyle(
                            color: Colors.yellow,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        )
                      else if (daysUntil == 1)
                        const Text(
                          'Tomorrow',
                          style: TextStyle(
                            color: Colors.yellow,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        )
                      else
                        Text(
                          'In $daysUntil days',
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.8),
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios, color: Colors.white),
              ],
            ),
            // 🆕 ADD ACTION BUTTONS IF STATUS IS PROPOSED
            if (status == 'Proposed' && externalRefId != null) ...[
              const SizedBox(height: 12),
              const Divider(color: Colors.white30),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _confirmAppointment(externalRefId),
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Confirm'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _requestReschedule(externalRefId),
                      icon: const Icon(Icons.schedule, size: 18, color: Colors.white),
                      label: const Text('Reschedule', style: TextStyle(color: Colors.white)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _cancelAppointment(externalRefId),
                      icon: const Icon(Icons.cancel, size: 18, color: Colors.white),
                      label: const Text('Cancel', style: TextStyle(color: Colors.white)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white70),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMainActionButtons() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildActionButton(
                'Daily Check-in',
                Icons.calendar_today,
                Colors.teal,
                _goToDailyQuestions,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildActionButton(
                'Weekly Check-in',
                Icons.calendar_view_week,
                Colors.purple,
                _goToWeeklyQuestions,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildActionButton(
          sessionHistory.isEmpty ? 'Start Assessment' : 'Retake Assessment',
          Icons.assignment,
          Colors.indigo,
          _goToGeneralCategory,
          isFullWidth: true,
        ),
      ],
    );
  }

  Widget _buildActionButton(String label, IconData icon, Color color, VoidCallback onTap, {bool isFullWidth = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: isFullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: color.withAlpha(26),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(77)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemediesSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.healing, color: Colors.teal.shade700),
                    const SizedBox(width: 8),
                    const Text(
                      'My Remedies',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${activeRemedies.length} Active',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.teal.shade900,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            if (hasAdvisorReferral) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.person_pin, color: Colors.orange.shade700),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Advisor Referral Recommended',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade900,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Some of your concerns require professional guidance',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.orange.shade800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (activeRemedies.isNotEmpty) ...[
              ...activeRemedies.take(2).map((remedy) => _buildRemedyPreviewItem(remedy)),
              if (activeRemedies.length > 2) ...[
                const SizedBox(height: 8),
                Text(
                  '+ ${activeRemedies.length - 2} more remedies',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ] else if (!hasAdvisorReferral) ...[
              Text(
                'No active remedies. Complete an assessment to get personalized recommendations.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                ),
              ),
            ],

            const SizedBox(height: 12),

            InkWell(
              onTap: _goToRemediesScreen,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.teal.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.teal.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.open_in_new, size: 16, color: Colors.teal.shade700),
                    const SizedBox(width: 8),
                    Text(
                      'View All Remedies',
                      style: TextStyle(
                        color: Colors.teal.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemedyPreviewItem(dynamic remedy) {
    final status = remedy['Status']?.toString() ?? 'Pending';
    final title = remedy['Title']?.toString() ?? 'Unknown Remedy';
    final type = remedy['Remedy_Type']?.toString() ?? 'General';

    Color statusColor;
    IconData statusIcon;
    switch (status) {
      case 'Completed':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'In Progress':
        statusColor = Colors.blue;
        statusIcon = Icons.play_circle;
        break;
      default:
        statusColor = Colors.orange;
        statusIcon = Icons.pending;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _getRemedyTypeColor(type).withAlpha(26),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              _getRemedyTypeIcon(type),
              size: 20,
              color: _getRemedyTypeColor(type),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '$type • $status',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          Icon(statusIcon, color: statusColor, size: 20),
        ],
      ),
    );
  }

  Color _getRemedyTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'cognitive':
        return Colors.blue;
      case 'physical':
        return Colors.green;
      case 'social':
        return Colors.orange;
      case 'spiritual':
        return Colors.purple;
      default:
        return Colors.teal;
    }
  }

  IconData _getRemedyTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'cognitive':
        return Icons.psychology;
      case 'physical':
        return Icons.fitness_center;
      case 'social':
        return Icons.people;
      case 'spiritual':
        return Icons.self_improvement;
      default:
        return Icons.healing;
    }
  }
  Widget _buildSessionHistorySection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Assessment History',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${sessionHistory.length} Sessions',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.indigo.shade900,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // ✅ Show session dropdown if data exists, otherwise show empty state
            if (sessionHistory.isEmpty)
              _buildEmptySessionState()
            else
              _buildSessionDropdown(),
          ],
        ),
      ),
    );
  }

  // ✅ NEW: Empty state widget
  Widget _buildEmptySessionState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          Icon(
            Icons.assignment_outlined,
            size: 40,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 12),
          Text(
            'No assessment sessions yet',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Complete an assessment to track your progress',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.info_outline, size: 16, color: Colors.grey.shade500),
              const SizedBox(width: 6),
              Text(
                'Use the Start Assessment button below',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade500,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSessionDropdown() {
    if (sessionHistory.isEmpty) return const SizedBox.shrink();

    final dropdownItems = sessionHistory.map((session) {
      final sessionNum = session['session_number'] as int? ?? 0;
      final severity = session['severity']?.toString() ?? 'Low';
      return DropdownMenuItem<int>(
        value: sessionNum,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Session $sessionNum'),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _getSessionSeverityColor(severity).withAlpha(26),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: _getSessionSeverityColor(severity)),
              ),
              child: Text(
                severity,
                style: TextStyle(
                  fontSize: 10,
                  color: _getSessionSeverityColor(severity),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              isExpanded: true,
              hint: const Text('Select a session to view details'),
              value: selectedSession,
              items: dropdownItems,
              onChanged: (int? sessionNum) {
                if (sessionNum != null) {
                  setState(() {
                    selectedSession = sessionNum;
                  });
                  _viewSessionDetails(sessionNum);
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildLatestSessionPreview(),
      ],
    );
  }

  Widget _buildLatestSessionPreview() {
    if (sessionHistory.isEmpty) return const SizedBox.shrink();

    final latest = sessionHistory.first;
    final sessionNum = latest['session_number'] as int? ?? 0;
    final date = latest['date']?.toString() ?? '';
    final severity = latest['severity']?.toString() ?? 'Low';
    final stress = (latest['stress_percent'] as num?)?.toDouble() ?? 0.0;
    final anxiety = (latest['anxiety_percent'] as num?)?.toDouble() ?? 0.0;
    final depression = (latest['depression_percent'] as num?)?.toDouble() ?? 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.indigo.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Latest: Session $sessionNum',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: _getSessionSeverityColor(severity).withAlpha(26),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _getSessionSeverityColor(severity)),
                ),
                child: Text(
                  severity,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _getSessionSeverityColor(severity),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            date,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildMiniIndicator('S', stress, Colors.orange),
              const SizedBox(width: 8),
              _buildMiniIndicator('A', anxiety, Colors.blue),
              const SizedBox(width: 8),
              _buildMiniIndicator('D', depression, Colors.purple),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _viewSessionDetails(sessionNum),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.visibility, size: 16, color: Colors.indigo.shade600),
                  const SizedBox(width: 4),
                  Text(
                    'View Latest Details',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.indigo.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getSessionSeverityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'moderate':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  Widget _buildMiniIndicator(String label, double value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$label: ${value.toStringAsFixed(0)}%',
            style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          LinearProgressIndicator(
            value: value / 100,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 4,
          ),
        ],
      ),
    );
  }

  Widget _buildViewReports() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildReportButton('View Daily Report', Icons.calendar_today, _viewDailyReport),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildReportButton('View Weekly Report', Icons.calendar_view_week, _viewWeeklyReport),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildReportButton(
                'Compare Daily Reports',
                Icons.compare_arrows,
                _goToDailyReportComparison,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildReportButton(
                'Compare All Sessions',
                Icons.stacked_bar_chart,
                _showSessionComparisonScreen,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReportButton(String label, IconData icon, VoidCallback onTap, {bool isFullWidth = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: isFullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: Colors.indigo),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildHealthStatusWithProgress() {
    print('');
    print('🔍 BUILDING HEALTH STATUS WIDGET');
    print('currentHealthStatus is null: ${currentHealthStatus == null}');
    if (currentHealthStatus != null) {
      print('Has success: ${currentHealthStatus!['success']}');
    }
    print('');

    if (currentHealthStatus != null && currentHealthStatus!['success'] == true) {
      final data = currentHealthStatus!;
      final percentages = data['percentages'] as Map<String, dynamic>? ?? {};
      final overallLevel = data['overall_level'] ?? 'Unknown';
      final isCombined = data['is_final_diagnosis'] ?? false;
      final sessionNum = data['session_number'] as int? ?? 1;

      final dailyHealth = data['daily_health'] as Map<String, dynamic>? ?? {};
      final currentDailyHealth = dailyHealth['current_percent'] as double?;
      final lastCheckin = dailyHealth['last_checkin']?.toString();

      final stressValue = (percentages['Stress'] as num?)?.toDouble() ?? 0.0;
      final anxietyValue = (percentages['Anxiety'] as num?)?.toDouble() ?? 0.0;
      final depressionValue = (percentages['Depression'] as num?)?.toDouble() ?? 0.0;

      print('✅ DISPLAYING RESULTS:');
      print('   Session: $sessionNum');
      print('   Stress: $stressValue%');
      print('   Anxiety: $anxietyValue%');
      print('   Depression: $depressionValue%');
      print('   Overall: $overallLevel');

      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Current Health Status',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'Session $sessionNum',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getOverallColor(overallLevel).withAlpha(51),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      overallLevel,
                      style: TextStyle(
                        color: _getOverallColor(overallLevel),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              if (currentDailyHealth != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _getDailyHealthColor(currentDailyHealth).withAlpha(26),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _getDailyHealthColor(currentDailyHealth).withAlpha(77)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.trending_up,
                                size: 16,
                                color: _getDailyHealthColor(currentDailyHealth),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Today\'s Wellness Score',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '${currentDailyHealth.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: _getDailyHealthColor(currentDailyHealth),
                            ),
                          ),
                        ],
                      ),
                      if (lastCheckin != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Last check-in: $lastCheckin',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              _buildProgressBar('Stress', stressValue, Colors.orange),
              _buildProgressBar('Anxiety', anxietyValue, Colors.blue),
              _buildProgressBar('Depression', depressionValue, Colors.purple),

              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.indigo.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.indigo.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.psychology, size: 16, color: Colors.indigo.shade700),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isCombined ? 'Deep Dive Assessment' : 'Screening Assessment',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.indigo.shade900,
                            ),
                          ),
                          Text(
                            isCombined
                                ? 'Based on comprehensive evaluation of your specific concerns'
                                : 'Initial screening to identify areas of concern',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.indigo.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    print('❌ Showing "No assessment completed yet"');
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Current Health Status',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text('No assessment completed yet'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: _goToGeneralCategory,
              child: const Text('Take Screening Test'),
            ),
          ],
        ),
      ),
    );
  }

  Color _getDailyHealthColor(double percent) {
    if (percent >= 70) return Colors.green;
    if (percent >= 40) return Colors.orange;
    return Colors.red;
  }

  Color _getOverallColor(String level) {
    switch (level.toString().toLowerCase()) {
      case 'low':
        return Colors.green;
      case 'moderate':
        return Colors.orange;
      case 'high':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildProgressBar(String label, double percentage, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 14)),
              Text('${percentage.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percentage / 100,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Unknown';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return dateStr;
    }
  }
}