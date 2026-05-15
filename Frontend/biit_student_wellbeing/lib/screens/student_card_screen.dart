import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class StudentCardScreen extends StatefulWidget {
  final String studentAridNo;
  final String? studentName;
  final String userRole;

  const StudentCardScreen({
    super.key,
    required this.studentAridNo,
    this.studentName,
    required this.userRole,
  });

  @override
  State<StudentCardScreen> createState() => _StudentCardScreenState();
}

class _StudentCardScreenState extends State<StudentCardScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';
  Map<String, dynamic>? studentData;
  bool isLoading = true;
  String? errorMessage;
  int _selectedTab = 0;

  final List<String> _tabs = [
    'Overview',
    'Daily',
    'Weekly',
    'Remedies',
    'Assessments',
    'Questions',
    'Referrals',
  ];

  @override
  void initState() {
    super.initState();
    _loadStudentCard();
  }

  // ✅ NEW: Helper to safely convert any value to double
  double _toDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  Future<void> _loadStudentCard() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/student-card/${widget.studentAridNo}'),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            studentData = data['data'];
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = data['message'] ?? 'Failed to load';
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Server error: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.studentName ?? 'Student Card'),
        backgroundColor: Colors.indigo[900],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadStudentCard,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : _buildBody(),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 64),
          const SizedBox(height: 16),
          Text(errorMessage!, style: const TextStyle(color: Colors.red)),
          ElevatedButton(
            onPressed: _loadStudentCard,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Column(
      children: [
        _buildStudentHeader(),
        Container(
          height: 50,
          color: Colors.grey[100],
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _tabs.length,
            itemBuilder: (context, index) {
              final isSelected = _selectedTab == index;
              return GestureDetector(
                onTap: () => setState(() => _selectedTab = index),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.indigo[700] : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.indigo[200]!),
                  ),
                  child: Center(
                    child: Text(
                      _tabs[index],
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.indigo[700],
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: _buildTabContent(),
        ),
      ],
    );
  }

  Widget _buildStudentHeader() {
    final info = studentData!['student_info'] ?? {};
    final mental = studentData!['mental_health_status'] ?? {};

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.indigo[700]!, Colors.indigo[900]!],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: Colors.white,
                child: Text(
                  '${info['First_Name']?[0] ?? '?'}${info['Last_Name']?[0] ?? ''}',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.indigo[900],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${info['First_Name'] ?? ''} ${info['Last_Name'] ?? ''}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '${info['Student_Arid_No'] ?? ''} • ${info['Department'] ?? ''}',
                      style: TextStyle(color: Colors.indigo[100], fontSize: 14),
                    ),
                    Text(
                      'Advisor: ${info['Advisor_Name'] ?? 'Not Assigned'}',
                      style: TextStyle(color: Colors.indigo[200], fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (mental != null) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildMentalMetric('Stress', mental['Final_Stress_Percent'], Colors.orange),
                _buildMentalMetric('Anxiety', mental['Final_Anxiety_Percent'], Colors.blue),
                _buildMentalMetric('Depression', mental['Final_Depression_Percent'], Colors.purple),
                _buildMentalMetric('Severity', mental['Severity_Label'], Colors.red),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMentalMetric(String label, dynamic value, Color color) {
    String display = 'N/A';
    if (value != null) {
      display = value is num ? '${value.toStringAsFixed(1)}%' : value.toString();
    }
    return Column(
      children: [
        Text(display, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
        Text(label, style: TextStyle(color: Colors.indigo[100], fontSize: 11)),
      ],
    );
  }

  Widget _buildTabContent() {
    switch (_selectedTab) {
      case 0:
        return _buildOverviewTab();
      case 1:
        return _buildDailyTab();
      case 2:
        return _buildWeeklyTab();
      case 3:
        return _buildRemediesTab();
      case 4:
        return _buildAssessmentsTab();
      case 5:
        return _buildQuestionsTab();
      case 6:
        return _buildReferralsTab();
      default:
        return _buildOverviewTab();
    }
  }

  // ==================== OVERVIEW TAB ====================
  Widget _buildOverviewTab() {
    final info = studentData!['student_info'] ?? {};
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Personal Information'),
          _buildInfoCard([
            _buildInfoRow('Full Name', '${info['First_Name']} ${info['Last_Name']}'),
            _buildInfoRow('ARID No', info['Student_Arid_No']),
            _buildInfoRow('Email', info['Email']),
            _buildInfoRow('Department', info['Department']),
            _buildInfoRow('Semester', info['Current_Semester']?.toString()),
            _buildInfoRow('CGPA', info['CGPA']?.toString()),
            _buildInfoRow('Gender', info['Gender']),
            _buildInfoRow('Date of Birth', info['DOB']),
            _buildInfoRow('Living Arrangement', info['Living_Arrangement']),
          ]),
          _buildSectionTitle('Family Information'),
          _buildInfoCard([
            _buildInfoRow('Family Income', info['Family_Income']),
            _buildInfoRow('Mother Status', info['Mother_Status']),
            _buildInfoRow('Father Status', info['Father_Status']),
            _buildInfoRow('Brothers', info['Brother_Count']?.toString()),
            _buildInfoRow('Sisters', info['Sister_Count']?.toString()),
            _buildInfoRow('Birth Order', info['Birth_Order']),
          ]),
          _buildSectionTitle('Recent Activity Summary'),
          _buildInfoCard([
            _buildInfoRow('Daily Check-ins', '${(studentData!['daily_checkins'] as List?)?.length ?? 0}'),
            _buildInfoRow('Weekly Check-ins', '${(studentData!['weekly_checkins'] as List?)?.length ?? 0}'),
            _buildInfoRow('Remedies Assigned', '${(studentData!['assigned_remedies'] as List?)?.length ?? 0}'),
            _buildInfoRow('Assessments Taken', '${(studentData!['diagnosis_results'] as List?)?.length ?? 0}'),
            _buildInfoRow('Question Attempts', '${(studentData!['question_attempts'] as List?)?.length ?? 0}'),
          ]),
        ],
      ),
    );
  }

  // ==================== DAILY TAB (FIXED) ====================
  Widget _buildDailyTab() {
    final checkins = studentData!['daily_checkins'] as List? ?? [];
    final answers = studentData!['daily_answers'] as List? ?? [];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('Daily Check-ins (${checkins.length})'),
          if (checkins.isEmpty)
            const Text('No daily check-ins found')
          else
            ...checkins.map((c) => _buildDailyCheckinCard(c)),
          const SizedBox(height: 24),
          _buildSectionTitle('Daily Question Answers (${answers.length})'),
          if (answers.isEmpty)
            const Text('No daily answers found')
          else
            ...answers.map((a) => _buildDailyAnswerCard(a)),
        ],
      ),
    );
  }

  Widget _buildDailyCheckinCard(dynamic c) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        title: Text('${c['Checkin_Date']?.toString().split('T')[0] ?? 'Unknown Date'}'),
        subtitle: Text('Status: ${c['Day_Status'] ?? 'N/A'}'),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildMetricRow('Mood Score', '${_toDouble(c['Mood_Score']).toStringAsFixed(0)}/10', Colors.green),
                _buildMetricRow('Sleep Hours', '${_toDouble(c['Sleep_Hours']).toStringAsFixed(1)}h', Colors.blue),
                _buildMetricRow('Stress Level', '${_toDouble(c['Stress_Level']).toStringAsFixed(0)}', Colors.orange),
                // ✅ FIXED: Wrapped with _toDouble()
                _buildMetricRow('Severity Score', '${_toDouble(c['Daily_Severity_Score']).toStringAsFixed(1)}%', Colors.red),
                if (c['Note'] != null && c['Note'].toString().isNotEmpty)
                  _buildInfoRow('Note', c['Note']),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyAnswerCard(dynamic a) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(a['Question_Text'] ?? 'Unknown Question'),
        subtitle: Text('Answered: ${a['Answered_At']?.toString().split('T')[0] ?? ''}'),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.indigo[50],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            a['Answer_Value'] ?? a['Text_Answer'] ?? 'N/A',
            style: TextStyle(color: Colors.indigo[700], fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  // ==================== WEEKLY TAB (FIXED) ====================
  Widget _buildWeeklyTab() {
    final weekly = studentData!['weekly_checkins'] as List? ?? [];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: weekly.length,
      itemBuilder: (context, index) {
        final w = weekly[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ExpansionTile(
            title: Text('Week of ${w['Week_Start_Date']?.toString().split('T')[0] ?? ''}'),
            subtitle: Text('Recovery: ${w['Recovery_Status'] ?? 'N/A'}'),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // ✅ FIXED: All wrapped with _toDouble()
                    _buildMetricRow('Avg Mood', '${_toDouble(w['Avg_Mood_Score']).toStringAsFixed(1)}', Colors.green),
                    _buildMetricRow('Productivity', '${_toDouble(w['Productivity_Score']).toStringAsFixed(0)}%', Colors.blue),
                    _buildMetricRow('Stress Improvement', '${_toDouble(w['Stress_Improvement']).toStringAsFixed(1)}%', Colors.orange),
                    _buildMetricRow('Overall Improvement', '${_toDouble(w['Overall_Improvement']).toStringAsFixed(1)}%', Colors.teal),
                    if (w['Primary_Stressor_Note'] != null)
                      _buildInfoRow('Stressor Note', w['Primary_Stressor_Note']),
                    if (w['Recommended_Action'] != null)
                      _buildInfoRow('Recommended Action', w['Recommended_Action']),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================== REMEDIES TAB ====================
  Widget _buildRemediesTab() {
    final remedies = studentData!['assigned_remedies'] as List? ?? [];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: remedies.length,
      itemBuilder: (context, index) {
        final r = remedies[index];
        final status = r['Status'] ?? 'Assigned';
        final isCompleted = status.toString().toLowerCase() == 'completed';

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isCompleted ? Colors.green[100] : Colors.orange[100],
              child: Icon(
                isCompleted ? Icons.check_circle : Icons.healing,
                color: isCompleted ? Colors.green : Colors.orange,
              ),
            ),
            title: Text(r['Remedy_Title'] ?? 'Unknown Remedy'),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${r['Remedy_Type']} • ${r['Target_Disease']}'),
                Text('Assigned: ${r['Date_Assigned']?.toString().split('T')[0] ?? ''}'),
                if (r['Completion_Date'] != null)
                  Text('Completed: ${r['Completion_Date']?.toString().split('T')[0] ?? ''}'),
              ],
            ),
            trailing: Chip(
              label: Text(status),
              backgroundColor: isCompleted ? Colors.green[100] : Colors.orange[100],
            ),
          ),
        );
      },
    );
  }

  // ==================== ASSESSMENTS TAB (FIXED) ====================
  Widget _buildAssessmentsTab() {
    final results = studentData!['diagnosis_results'] as List? ?? [];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final r = results[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          color: _getSeverityColor(r['Severity_Label']).withOpacity(0.05),
          child: ExpansionTile(
            title: Text('Session ${r['Session_Number'] ?? 'N/A'}'),
            subtitle: Text('${r['Date_Taken']?.toString().split('T')[0] ?? ''} • ${r['Severity_Label'] ?? 'Unknown'}'),
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSectionTitle('Screening Results'),
                    // ✅ FIXED: All wrapped with _toDouble()
                    _buildMetricRow('Stress', '${_toDouble(r['Screening_Stress_Percent']).toStringAsFixed(1)}%', Colors.orange),
                    _buildMetricRow('Anxiety', '${_toDouble(r['Screening_Anxiety_Percent']).toStringAsFixed(1)}%', Colors.blue),
                    _buildMetricRow('Depression', '${_toDouble(r['Screening_Depression_Percent']).toStringAsFixed(1)}%', Colors.purple),
                    const Divider(),
                    _buildSectionTitle('Deep Dive Results'),
                    _buildMetricRow('Stress', '${_toDouble(r['DeepDive_Stress_Percent']).toStringAsFixed(1)}%', Colors.orange),
                    _buildMetricRow('Anxiety', '${_toDouble(r['DeepDive_Anxiety_Percent']).toStringAsFixed(1)}%', Colors.blue),
                    _buildMetricRow('Depression', '${_toDouble(r['DeepDive_Depression_Percent']).toStringAsFixed(1)}%', Colors.purple),
                    const Divider(),
                    _buildSectionTitle('Final Results'),
                    _buildMetricRow('Stress', '${_toDouble(r['Final_Stress_Percent']).toStringAsFixed(1)}%', Colors.orange),
                    _buildMetricRow('Anxiety', '${_toDouble(r['Final_Anxiety_Percent']).toStringAsFixed(1)}%', Colors.blue),
                    _buildMetricRow('Depression', '${_toDouble(r['Final_Depression_Percent']).toStringAsFixed(1)}%', Colors.purple),
                    _buildMetricRow('Dominant Issue', r['Dominant_Issue_Category'] ?? 'N/A', Colors.red),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================== QUESTIONS TAB ====================
  Widget _buildQuestionsTab() {
    final attempts = studentData!['question_attempts'] as List? ?? [];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: attempts.length,
      itemBuilder: (context, index) {
        final a = attempts[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(a['Question_Text'] ?? 'Unknown Question'),
            subtitle: Text('${a['Question_Type']} • ${a['Target_Disease']}'),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Score: ${a['Score_Generated'] ?? 0}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  a['Selected_Option'] ?? '',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================== REFERRALS TAB ====================
  Widget _buildReferralsTab() {
    final external = studentData!['external_referrals'] as List? ?? [];
    final advisorRefs = studentData!['advisor_referrals'] as List? ?? [];
    final appointments = studentData!['advisor_appointments'] as List? ?? [];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('External Referrals (${external.length})'),
          if (external.isEmpty)
            const Text('No external referrals')
          else
            ...external.map((e) => _buildExternalReferralCard(e)),
          const SizedBox(height: 24),
          _buildSectionTitle('Advisor Referrals (${advisorRefs.length})'),
          if (advisorRefs.isEmpty)
            const Text('No advisor referrals')
          else
            ...advisorRefs.map((r) => _buildAdvisorReferralCard(r)),
          const SizedBox(height: 24),
          _buildSectionTitle('Appointments (${appointments.length})'),
          if (appointments.isEmpty)
            const Text('No appointments')
          else
            ...appointments.map((a) => _buildAppointmentCard(a)),
        ],
      ),
    );
  }

  Widget _buildExternalReferralCard(dynamic e) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.purple[50],
      child: ListTile(
        title: Text(e['Professional_Name'] ?? 'Unknown Professional'),
        subtitle: Text('${e['Issue_Category']} • ${e['Status']}'),
        trailing: Text(e['Urgency_Level'] ?? 'Normal'),
      ),
    );
  }

  Widget _buildAdvisorReferralCard(dynamic r) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.orange[50],
      child: ListTile(
        title: Text(r['Issue_Category'] ?? 'Unknown'),
        subtitle: Text('By: ${r['Advisor_Name'] ?? ''}'),
        trailing: Chip(label: Text(r['Status'] ?? 'Pending')),
      ),
    );
  }

  Widget _buildAppointmentCard(dynamic a) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('${a['Appointment_Date']?.toString().split('T')[0] ?? ''}'),
        subtitle: Text('With: ${a['Advisor_Name'] ?? ''}'),
        trailing: Chip(
          label: Text(a['Status'] ?? 'Scheduled'),
          backgroundColor: a['Status'] == 'Completed' ? Colors.green[100] : Colors.blue[100],
        ),
      ),
    );
  }

  // ==================== HELPER WIDGETS ====================
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.indigo[900],
        ),
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildInfoRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label:',
              style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey[700]),
            ),
          ),
          Expanded(
            child: Text(value ?? 'N/A', style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Color _getSeverityColor(String? severity) {
    switch (severity?.toLowerCase()) {
      case 'critical':
        return Colors.red;
      case 'high':
        return Colors.orange;
      case 'moderate':
        return Colors.yellow;
      case 'low':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}