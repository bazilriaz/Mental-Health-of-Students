import 'package:flutter/material.dart';
import 'DeepDiveQuestionScreen.dart';
import 'student_dashboard_screen.dart';

class ResultsScreen extends StatelessWidget {
  final Map<String, dynamic> studentData;
  final Map<String, dynamic> diagnosisData;

  const ResultsScreen({
    super.key,
    required this.studentData,
    required this.diagnosisData,
  });

  // Safe getters for student data - handle both camelCase and snake_case
  String get safeAridNo {
    final arid = studentData['aridNo'] ?? studentData['arid_no'];
    if (arid == null || arid.toString().isEmpty || arid.toString() == 'null') {
      return 'Unknown';
    }
    return arid.toString();
  }

  String get safeStudentName {
    final name = studentData['studentName'] ?? studentData['student_name'];
    if (name != null && name.toString().isNotEmpty && name.toString() != 'null') {
      return name.toString();
    }
    final firstName = studentData['first_name']?.toString() ?? '';
    final lastName = studentData['last_name']?.toString() ?? '';
    final fullName = '$firstName $lastName'.trim();
    return fullName.isNotEmpty ? fullName : 'Student';
  }

  @override
  Widget build(BuildContext context) {
    final percentages = diagnosisData['percentages'] as Map<String, dynamic>? ?? {};
    final severity = diagnosisData['severity'] as Map<String, dynamic>? ?? {};
    final reasons = diagnosisData['reasons'] as List<dynamic>? ?? [];
    final overallLevel = diagnosisData['overall_level'] ?? 'Unknown';
    final overallScore = diagnosisData['overall_score'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assessment Results'),
        backgroundColor: Colors.indigo,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header text only (no overall risk card)
            const Text(
              'General Screening Results',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.indigo),
            ),
            const SizedBox(height: 8),
            Text(
              'Initial assessment based on 13 screening questions',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),

            // Detailed Analysis
            const Text('Detailed Analysis', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            _buildMetricCard('Stress Level', percentages['Stress'] ?? 0, severity['Stress'] ?? 'Low', Colors.orange),
            _buildMetricCard('Anxiety Level', percentages['Anxiety'] ?? 0, severity['Anxiety'] ?? 'Low', Colors.blue),
            _buildMetricCard('Depression Level', percentages['Depression'] ?? 0, severity['Depression'] ?? 'Low', Colors.purple),

            const SizedBox(height: 24),

            // Identified Causes
            if (reasons.isNotEmpty) ...[
              const Text('Identified Causes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: reasons.map((reason) => Chip(
                  label: Text(reason.toString()),
                  backgroundColor: Colors.red.shade100,
                  avatar: const Icon(Icons.flag, color: Colors.red),
                )).toList(),
              ),
            ],

            const SizedBox(height: 32),

            // BUTTONS: Deep Dive + Dashboard
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  // Structure the screening result properly for DeepDive
                  final screeningResult = {
                    'percentages': {
                      'Stress': (percentages['Stress'] as num?)?.toDouble() ?? 0.0,
                      'Anxiety': (percentages['Anxiety'] as num?)?.toDouble() ?? 0.0,
                      'Depression': (percentages['Depression'] as num?)?.toDouble() ?? 0.0,
                    },
                    'overall_score': overallScore,
                    'overall_level': overallLevel,
                    'severity': severity,
                    'reasons': reasons,
                  };

                  print('Passing to DeepDive: $screeningResult');

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => DeepDiveQuestionScreen(
                        studentData: studentData,
                        screeningResult: screeningResult,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.arrow_forward),
                label: const Text(
                  'CONTINUE TO DEEP DIVE',
                  style: TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                ),
              ),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (context) => StudentDashboardScreen(
                        aridNo: safeAridNo,
                        studentName: safeStudentName,
                      ),
                    ),
                        (route) => false,
                  );
                },
                icon: const Icon(Icons.dashboard),
                label: const Text(
                  'GO TO DASHBOARD',
                  style: TextStyle(fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo.shade800,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(String title, dynamic percentage, String severity, Color color) {
    final double percentValue = (percentage as num?)?.toDouble() ?? 0.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    severity,
                    style: TextStyle(color: color, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: percentValue / 100,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8,
            ),
            const SizedBox(height: 4),
            Text('${percentValue.toStringAsFixed(1)}%'),
          ],
        ),
      ),
    );
  }
}