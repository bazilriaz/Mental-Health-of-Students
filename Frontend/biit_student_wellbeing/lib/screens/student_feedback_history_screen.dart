import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class StudentFeedbackHistoryScreen extends StatefulWidget {
  final String studentAridNo;
  final String studentName;
  final String userRole;
  final int? userId;

  const StudentFeedbackHistoryScreen({
    super.key,
    required this.studentAridNo,
    required this.studentName,
    required this.userRole,
    this.userId,
  });

  @override
  State<StudentFeedbackHistoryScreen> createState() => _StudentFeedbackHistoryScreenState();
}

class _StudentFeedbackHistoryScreenState extends State<StudentFeedbackHistoryScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';
  List<dynamic> feedbackHistory = [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _loadFeedbackHistory();
  }

  Future<void> _loadFeedbackHistory() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final uri = Uri.parse(
          '$baseUrl/api/session-feedback/student/${widget.studentAridNo}'
      ).replace(queryParameters: {
        'role': widget.userRole,
        if (widget.userId != null) 'user_id': widget.userId.toString(),
      });

      final response = await http.get(uri).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            feedbackHistory = data['feedback_history'] ?? [];
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = data['message'] ?? 'Failed to load feedback';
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
        title: Text('${widget.studentName} - Session History'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadFeedbackHistory,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : feedbackHistory.isEmpty
          ? _buildEmptyState()
          : _buildFeedbackList(),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text(errorMessage!),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadFeedbackHistory,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.folder_open, size: 80, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          const Text(
            'No Session Feedback Yet',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Text(
            'Session notes will appear here after psychologists complete meetings.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: feedbackHistory.length,
      itemBuilder: (context, index) {
        final feedback = feedbackHistory[index];
        return _buildFeedbackCard(feedback);
      },
    );
  }

  Widget _buildFeedbackCard(dynamic feedback) {
    final progress = feedback['Student_Progress'] ?? 'Stable';
    final progressColor = _getProgressColor(progress);
    final sessionDate = _formatDate(feedback['Session_Date']);
    final isFromCurrentUser = widget.userId != null &&
        widget.userId.toString() == feedback['Professional_ID'].toString();  // ← CHANGED LINE 156

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 3,
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: progressColor.withOpacity(0.15),
          child: Icon(
            _getProgressIcon(progress),
            color: progressColor,
            size: 20,
          ),
        ),
        title: Text(
          'Session with ${feedback['Psychologist_Name'] ?? 'Unknown'}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.calendar_today, size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(sessionDate, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: progressColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: progressColor.withOpacity(0.3)),
                  ),
                  child: Text(
                    progress,
                    style: TextStyle(
                      fontSize: 11,
                      color: progressColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                _buildInfoRow('Psychologist', '${feedback['Psychologist_Name']} (${feedback['Designation']})'),
                _buildInfoRow('Session Type', feedback['Session_Type'] ?? 'External'),
                if (feedback['Issue_Category'] != null)
                  _buildInfoRow('Issue Category', feedback['Issue_Category']),
                if (feedback['Urgency_Level'] != null)
                  _buildInfoRow('Urgency', feedback['Urgency_Level']),
                const SizedBox(height: 12),

                _buildSectionHeader('Session Notes'),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Text(
                    feedback['Feedback_Text'] ?? 'No notes provided',
                    style: const TextStyle(height: 1.5),
                  ),
                ),
                const SizedBox(height: 16),

                if (feedback['Diagnosis_Notes'] != null && feedback['Diagnosis_Notes'].toString().isNotEmpty) ...[
                  _buildSectionHeader('Clinical Observations'),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.purple.shade200),
                    ),
                    child: Text(
                      feedback['Diagnosis_Notes'],
                      style: TextStyle(color: Colors.purple.shade900, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (feedback['Recommendations'] != null && feedback['Recommendations'].toString().isNotEmpty) ...[
                  _buildSectionHeader('Recommendations'),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Text(
                      feedback['Recommendations'],
                      style: TextStyle(color: Colors.blue.shade900, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (feedback['Medication_Notes'] != null && feedback['Medication_Notes'].toString().isNotEmpty) ...[
                  _buildSectionHeader('Medication Notes'),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Text(
                      feedback['Medication_Notes'],
                      style: TextStyle(color: Colors.orange.shade900, height: 1.5),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (feedback['Follow_Up_Required'] == true) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.event_repeat, color: Colors.green.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Follow-up Required',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade700,
                                ),
                              ),
                              if (feedback['Follow_Up_Date'] != null)
                                Text(
                                  'Suggested date: ${_formatDate(feedback['Follow_Up_Date'])}',
                                  style: TextStyle(fontSize: 12, color: Colors.green.shade600),
                                ),
                              if (feedback['Follow_Up_Notes'] != null && feedback['Follow_Up_Notes'].toString().isNotEmpty)  // ← ADDED THESE 3 LINES
                                Text(
                                  'Notes: ${feedback['Follow_Up_Notes']}',
                                  style: TextStyle(fontSize: 12, color: Colors.green.shade600, fontStyle: FontStyle.italic),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                if (widget.userRole == 'professional') ...[
                  const Divider(),
                  Row(
                    children: [
                      Icon(Icons.share, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 8),
                      Text(
                        'Shared: ${feedback['Is_Shared_With_Advisor'] == true ? 'Advisor ✓ ' : ''}'
                            '${feedback['Is_Shared_With_Other_Pros'] == true ? 'Other Pros ✓' : ''}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ],

                if (isFromCurrentUser) ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton.icon(
                        onPressed: () => _editFeedback(feedback),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Edit'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Colors.purple.shade700,
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Color _getProgressColor(String progress) {
    switch (progress.toLowerCase()) {
      case 'improving':
        return Colors.green;
      case 'stable':
        return Colors.blue;
      case 'declining':
        return Colors.orange;
      case 'critical':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getProgressIcon(String progress) {
    switch (progress.toLowerCase()) {
      case 'improving':
        return Icons.trending_up;
      case 'stable':
        return Icons.trending_flat;
      case 'declining':
        return Icons.trending_down;
      case 'critical':
        return Icons.warning;
      default:
        return Icons.help;
    }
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

  void _editFeedback(dynamic feedback) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Edit functionality - integrate with SessionFeedbackScreen')),
    );
  }
}