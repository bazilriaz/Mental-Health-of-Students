import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'general_category_question_screen.dart';
import 'student_dashboard_screen.dart';
import 'student_remedies_screen.dart';

class FinalResultsScreen extends StatefulWidget {
  final Map<String, dynamic> studentData;
  final Map<String, dynamic> diagnosisData;

  const FinalResultsScreen({
    super.key,
    required this.studentData,
    required this.diagnosisData,
  });

  @override
  State<FinalResultsScreen> createState() => _FinalResultsScreenState();
}

class _FinalResultsScreenState extends State<FinalResultsScreen> {
  bool _isLoading = false;
  List<dynamic> _remedies = [];
  int _completedCount = 0;
  bool _hasAdvisorReferral = false;

  // NEW: Track category completion info from adaptive mode
  int? _completedCategoriesCount;
  int? _totalCategories;
  List<String>? _completedSubCategories;

  // CRITICAL FIX: Match dashboard base URL
  final String baseUrl = 'http://192.168.0.101:5000';

  String get safeAridNo {
    final arid = widget.studentData['arid_no'] ?? widget.studentData['aridNo'];
    if (arid == null || arid.toString().isEmpty || arid.toString() == 'null') {
      return 'Unknown';
    }
    return arid.toString();
  }

  String get safeStudentName {
    final name = widget.studentData['student_name'] ?? widget.studentData['studentName'];
    if (name != null && name.toString().isNotEmpty && name.toString() != 'null') {
      return name.toString();
    }
    final firstName = widget.studentData['first_name']?.toString() ?? '';
    final lastName = widget.studentData['last_name']?.toString() ?? '';
    final fullName = '$firstName $lastName'.trim();
    return fullName.isNotEmpty ? fullName : 'Student';
  }

  @override
  void initState() {
    super.initState();
    _extractAdaptiveData();
    _logRemedyAssignmentInfo();
    // REMEDIES FETCH HIDDEN - uncomment if needed later
    // _fetchRemediesData();
  }

  // NEW: Extract category completion data if available
  void _extractAdaptiveData() {
    final isAdaptive = widget.diagnosisData['adaptive_mode'] ?? false;
    if (isAdaptive) {
      _completedCategoriesCount = widget.diagnosisData['completed_categories_count'];
      _totalCategories = widget.diagnosisData['total_categories'];
      _completedSubCategories = (widget.diagnosisData['completed_sub_categories'] as List<dynamic>?)?.cast<String>();
    }
  }

  void _logRemedyAssignmentInfo() {
    final remediesAssigned = widget.diagnosisData['remedies_assigned'] ?? 0;
    final sessionNumber = widget.diagnosisData['session_number'];
    final isAdaptive = widget.diagnosisData['adaptive_mode'] ?? false;
    final questionsAnswered = widget.diagnosisData['questions_answered'] ??
        widget.diagnosisData['total_questions_analyzed'] ?? 0;

    print('========================================');
    print('FinalResultsScreen initialized');
    print('Session: $sessionNumber');
    print('Adaptive Mode: $isAdaptive');
    print('Questions Answered: $questionsAnswered');
    print('Remedies auto-assigned: $remediesAssigned');
    print('Student: $safeAridNo');
    print('========================================');
  }

  // CRITICAL FIX: Fixed URL construction - removed space before arid_no and use baseUrl
  Future<void> _fetchRemediesData() async {
    try {
      final sessionNumber = widget.diagnosisData['session_number'];

      // CRITICAL FIX: Correct URL without space before arid_no and use consistent baseUrl
      final url = '$baseUrl/api/get-student-remedies?arid_no=$safeAridNo&session_number=$sessionNumber';
      print('Fetching remedies from: $url');

      final response = await http.get(
        Uri.parse(url),
      ).timeout(const Duration(seconds: 10));

      print('Remedies API Status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final rawRemedies = data['remedies'] ?? [];
          _remedies = rawRemedies.map((r) => {
            'Assignment_ID': r['Assignment_ID'] ?? r['assignment_id'],
            'Title': r['Title'] ?? r['title'] ?? 'Unknown',
            'Description': r['Description'] ?? r['description'] ?? '',
            'Remedy_Type': r['Remedy_Type'] ?? r['remedy_type'] ?? 'General',
            'Duration_Minutes': r['Duration_Minutes'] ?? r['duration_minutes'],
            'Status': r['Status'] ?? r['status'] ?? 'Pending',
            'Resource_Link': r['Resource_Link'] ?? r['resource_link'],
            'Notes': r['Notes'] ?? r['notes'],
            'Target_Disease': r['Target_Disease'] ?? r['target_disease'],
            'Date_Assigned': r['Date_Assigned'] ?? r['date_assigned'],
          }).toList();

          _completedCount = data['completed_count'] ?? _remedies.where((r) =>
          (r['Status'] ?? '').toString().toLowerCase() == 'completed'
          ).length;

          _hasAdvisorReferral = widget.diagnosisData['overall_level'] == 'High' ||
              widget.diagnosisData['overall_level'] == 'Moderate';

          if (mounted) {
            setState(() {});
          }
        } else {
          print('API returned success: false - ${data['message']}');
        }
      } else {
        print('Error: Server returned ${response.statusCode}');
        print('Response body: ${response.body}');
      }
    } catch (e, stackTrace) {
      print('Error fetching remedies: $e');
      print('Stack trace: $stackTrace');
    }
  }

  // REMEDIES NAVIGATION HIDDEN - uncomment if needed later
  /*
  void _openRemediesScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StudentRemediesScreen(
          aridNo: safeAridNo,
          remedies: _remedies,
          completedCount: _completedCount,
          hasAdvisorReferral: _hasAdvisorReferral,
          onRemedyUpdated: () async {
            await _fetchRemediesData();
            if (mounted) {
              setState(() {});
            }
          },
        ),
      ),
    ).then((_) async {
      await _fetchRemediesData();
      if (mounted) {
        setState(() {});
      }
    });
  }
  */

  @override
  Widget build(BuildContext context) {
    final finalPercentages = widget.diagnosisData['final_percentages'] as Map<String, dynamic>? ??
        widget.diagnosisData['percentages'] as Map<String, dynamic>? ??
        {};

    final overallLevel = widget.diagnosisData['overall_level'] ?? 'Unknown';
    final overallScore = widget.diagnosisData['overall_score'] ?? 0;
    final severity = widget.diagnosisData['severity'] as Map<String, dynamic>? ?? {};
    final specificIssues = widget.diagnosisData['specific_issues_identified'] as List<dynamic>? ?? [];

    final isAdaptive = widget.diagnosisData['adaptive_mode'] ?? false;
    final questionsAnswered = widget.diagnosisData['questions_answered'] ??
        widget.diagnosisData['total_questions_analyzed'] ?? 0;

    final stressPercent = (finalPercentages['Stress'] as num?)?.toDouble() ?? 0.0;
    final anxietyPercent = (finalPercentages['Anxiety'] as num?)?.toDouble() ?? 0.0;
    final depressionPercent = (finalPercentages['Depression'] as num?)?.toDouble() ?? 0.0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Final Assessment'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        // CRITICAL FIX: Add back button that goes to dashboard
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            _goToDashboard();
          },
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeaderCard(overallLevel, overallScore),
            const SizedBox(height: 20),

            // ENHANCED: Better adaptive badge with category info
            if (isAdaptive) ...[
              _buildEnhancedAdaptiveBadge(questionsAnswered),
              const SizedBox(height: 20),
            ] else ...[
              _buildMethodologyBadge(),
              const SizedBox(height: 20),
            ],

            Text(
              'Category Breakdown',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _buildCategoryCard('Stress', stressPercent, severity['Stress'] ?? 'Low', Colors.orange, Icons.fitness_center),
            _buildCategoryCard('Anxiety', anxietyPercent, severity['Anxiety'] ?? 'Low', Colors.blue, Icons.psychology),
            _buildCategoryCard('Depression', depressionPercent, severity['Depression'] ?? 'Low', Colors.purple, Icons.mood_bad),

            const SizedBox(height: 24),

            // ENHANCED: Better assessment summary with category details
            _buildAssessmentSummaryCard(isAdaptive, questionsAnswered),

            const SizedBox(height: 24),

            if (specificIssues.isNotEmpty) ...[
              Text('Specific Issues Identified', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: specificIssues
                    .map((issue) => Chip(
                  avatar: Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 18),
                  label: Text(issue.toString(), style: const TextStyle(fontWeight: FontWeight.w500)),
                  backgroundColor: Colors.orange.shade50,
                  side: BorderSide(color: Colors.orange.shade200),
                ))
                    .toList(),
              ),
              const SizedBox(height: 24),
            ],

            // ✅ HIDDEN: Personalized Remedies Ready section
            // This section is commented out to hide remedies from the final assessment screen
            /*
            if (widget.diagnosisData['remedies_assigned'] != null && widget.diagnosisData['remedies_assigned'] > 0) ...[
              InkWell(
                onTap: _openRemediesScreen,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade200),
                    boxShadow: [BoxShadow(color: Colors.green.shade100, blurRadius: 4, offset: const Offset(0, 2))],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: Colors.green.shade100, shape: BoxShape.circle),
                        child: Icon(Icons.healing, color: Colors.green.shade700, size: 28),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text('Personalized Remedies Ready',
                                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade900, fontSize: 16)),
                                ),
                                Icon(Icons.arrow_forward_ios, color: Colors.green.shade700, size: 16),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text('${widget.diagnosisData['remedies_assigned']} remedies assigned',
                                style: TextStyle(fontSize: 13, color: Colors.green.shade700)),
                            if (_completedCount > 0) ...[
                              const SizedBox(height: 4),
                              Text('$_completedCount done • ${_remedies.length - _completedCount} remaining',
                                  style: TextStyle(fontSize: 12, color: Colors.green.shade600, fontWeight: FontWeight.w500)),
                            ] else ...[
                              const SizedBox(height: 4),
                              Text('Tap to view your remedies →',
                                  style: TextStyle(fontSize: 12, color: Colors.green.shade600, fontWeight: FontWeight.w500)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
            */

            const SizedBox(height: 32),

            // RETAKE ASSESSMENT BUTTON
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () {
                  print('========================================');
                  print('RETAKE ASSESSMENT clicked');
                  print('ARID: $safeAridNo');
                  print('========================================');

                  // CRITICAL FIX: Use pushReplacement to keep navigation stack clean
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => GeneralCategoryQuestionScreen(
                        studentData: {
                          ...widget.studentData,
                          'arid_no': safeAridNo,
                          'aridNo': safeAridNo,
                          'student_name': safeStudentName,
                          'studentName': safeStudentName,
                        },
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.refresh),
                label: const Text('RETAKE ASSESSMENT'),
              ),
            ),

            const SizedBox(height: 12),

            // GO TO DASHBOARD BUTTON - CRITICAL FIX
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  _goToDashboard();
                },
                icon: const Icon(Icons.dashboard),
                label: const Text('GO TO DASHBOARD', style: TextStyle(fontSize: 16)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo.shade800,
                  foregroundColor: Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // CRITICAL FIX: Use pushReplacement to avoid stacking dashboards
  void _goToDashboard() {
    print('========================================');
    print('GO TO DASHBOARD clicked from FinalResultsScreen');
    print('ARID: $safeAridNo');
    print('========================================');

    // CRITICAL FIX: Use pushReplacement to avoid stacking dashboards
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => StudentDashboardScreen(
          aridNo: safeAridNo,
          studentName: safeStudentName,
        ),
      ),
    );
  }

  // ENHANCED: Better adaptive badge with category completion info
  Widget _buildEnhancedAdaptiveBadge(int questionsAnswered) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.teal.shade50, Colors.blue.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.teal.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.teal.shade100.withOpacity(0.5),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.teal.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome,
                  color: Colors.teal.shade700,
                  size: 28,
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
                          'Category-Based Assessment',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.teal.shade900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.teal.shade700,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'SMART',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$questionsAnswered targeted questions • All subcategories per category completed',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.teal.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_completedCategoriesCount != null && _totalCategories != null) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.check_circle_outline, size: 18, color: Colors.teal.shade600),
                const SizedBox(width: 8),
                Text(
                  'Categories thoroughly assessed: $_completedCategoriesCount/$_totalCategories',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.teal.shade800,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
          if (_completedSubCategories != null && _completedSubCategories!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _completedSubCategories!.take(6).map((sub) => Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.teal.shade200),
                ),
                child: Text(
                  sub,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.teal.shade800,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              )).toList(),
            ),
            if (_completedSubCategories!.length > 6) ...[
              const SizedBox(height: 4),
              Text(
                '+ ${_completedSubCategories!.length - 6} more topics',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.teal.shade600,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  // ENHANCED: Better assessment summary
  Widget _buildAssessmentSummaryCard(bool isAdaptive, int questionsAnswered) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Assessment Summary',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          if (isAdaptive) ...[
            Row(
              children: [
                Icon(Icons.check_circle, size: 18, color: Colors.green.shade600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Thorough evaluation: All subcategories within each identified category were assessed',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade800,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.speed, size: 18, color: Colors.blue.shade600),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Efficient: Only $questionsAnswered targeted questions asked (skipping irrelevant topics)',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade800,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ] else ...[
            Text(
              'This assessment was tailored to your specific concerns identified during screening.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade700,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 8),
          Text(
            'Methodology: ${widget.diagnosisData['methodology'] ?? 'Comprehensive Evaluation'}',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(String level, dynamic score) {
    final double scoreValue = (score as num?)?.toDouble() ?? 0.0;
    final Color color = _getLevelColor(level);

    return Card(
      elevation: 4,
      color: color.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(level == 'High' ? Icons.warning_rounded : level == 'Moderate' ? Icons.info_outline : Icons.check_circle_outline,
                size: 64, color: color),
            const SizedBox(height: 16),
            Text('$level Risk Level', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 8),
            Text('Overall Score: ${scoreValue.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 20, color: Colors.black87)),
            const SizedBox(height: 8),
            Text('Based on comprehensive evaluation', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodologyBadge() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.indigo.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.indigo.shade200)),
      child: Row(
        children: [
          Icon(Icons.psychology, color: Colors.indigo.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Deep Dive Assessment', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo.shade900)),
                Text('Tailored to your identified causes', style: TextStyle(fontSize: 12, color: Colors.indigo.shade700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(String category, double percentage, String severity, Color color, IconData icon) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Text(category, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: _getSeverityColor(severity).withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                  child: Text(severity, style: TextStyle(color: _getSeverityColor(severity), fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(value: percentage / 100, backgroundColor: Colors.grey.shade200, valueColor: AlwaysStoppedAnimation<Color>(color), minHeight: 10),
            const SizedBox(height: 8),
            Text('${percentage.toStringAsFixed(1)}%', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: color)),
          ],
        ),
      ),
    );
  }

  Color _getLevelColor(String level) {
    switch (level.toString().toLowerCase()) {
      case 'low': return Colors.green;
      case 'moderate': return Colors.orange;
      case 'high': return Colors.red;
      default: return Colors.grey;
    }
  }

  Color _getSeverityColor(String severity) {
    switch (severity.toString().toLowerCase()) {
      case 'low': return Colors.green;
      case 'moderate': return Colors.orange;
      case 'high': return Colors.red;
      default: return Colors.grey;
    }
  }
}