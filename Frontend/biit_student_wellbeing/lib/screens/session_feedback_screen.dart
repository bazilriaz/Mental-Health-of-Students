import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class SessionFeedbackScreen extends StatefulWidget {
  final int externalRefId;
  final int professionalId;
  final String studentAridNo;
  final String studentName;
  final DateTime? sessionDate; // ← ADDED LINE 12

  const SessionFeedbackScreen({
    super.key,
    required this.externalRefId,
    required this.professionalId,
    required this.studentAridNo,
    required this.studentName,
    this.sessionDate, // ← ADDED LINE 20
  });

  @override
  State<SessionFeedbackScreen> createState() => _SessionFeedbackScreenState();
}

class _SessionFeedbackScreenState extends State<SessionFeedbackScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';
  final _formKey = GlobalKey<FormState>();

  final _feedbackController = TextEditingController();
  final _diagnosisController = TextEditingController();
  final _recommendationsController = TextEditingController();
  final _medicationController = TextEditingController();
  final _followUpNotesController = TextEditingController();

  String _studentProgress = 'Stable';
  bool _followUpRequired = false;
  DateTime? _followUpDate;
  bool _shareWithAdvisor = true;
  bool _shareWithOtherPros = true;
  bool _isLoading = false;

  final List<String> _progressOptions = ['Improving', 'Stable', 'Declining', 'Critical'];

  Future<void> _submitFeedback() async {
    if (!_formKey.currentState!.validate()) return;
    if (_feedbackController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter session feedback')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final payload = {
        'external_ref_id': widget.externalRefId,
        'professional_id': widget.professionalId,
        'student_arid_no': widget.studentAridNo,
        'session_date': (widget.sessionDate ?? DateTime.now()).toIso8601String(), // ← CHANGED LINE 66
        'session_type': 'External',
        'feedback_text': _feedbackController.text.trim(),
        'student_progress': _studentProgress,
        'diagnosis_notes': _diagnosisController.text.trim().isNotEmpty
            ? _diagnosisController.text.trim() : null,
        'recommendations': _recommendationsController.text.trim().isNotEmpty
            ? _recommendationsController.text.trim() : null,
        'medication_notes': _medicationController.text.trim().isNotEmpty
            ? _medicationController.text.trim() : null,
        'follow_up_required': _followUpRequired,
        'follow_up_date': _followUpDate != null // ← CHANGED LINE 79
            ? '${_followUpDate!.year}-${_followUpDate!.month.toString().padLeft(2, '0')}-${_followUpDate!.day.toString().padLeft(2, '0')}'
            : null,
        'is_shared_with_advisor': _shareWithAdvisor,
        'is_shared_with_other_pros': _shareWithOtherPros,
        'follow_up_notes': _followUpNotesController.text.trim().isNotEmpty // ← ADDED LINE 85
            ? _followUpNotesController.text.trim() : null,
      };

      final response = await http.post(
        Uri.parse('$baseUrl/api/session-feedback'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(payload),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ ${data['message']}'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['error'] ?? 'Failed to save feedback')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Feedback'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildStudentInfoCard(),
              const SizedBox(height: 20),
              _buildSectionTitle('Session Notes & Feedback *'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _feedbackController,
                decoration: const InputDecoration(
                  hintText: 'Detailed notes about the session...\n\n'
                      '• What did the student discuss?\n'
                      '• Key observations about their mental state\n'
                      '• Any concerning behaviors or statements\n'
                      '• Overall assessment of the session',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 8,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Please enter session feedback' : null,
              ),
              const SizedBox(height: 20),
              _buildSectionTitle('Student Progress Assessment'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _studentProgress,
                    isExpanded: true,
                    items: _progressOptions.map((option) {
                      Color color;
                      IconData icon;
                      switch (option) {
                        case 'Improving':
                          color = Colors.green;
                          icon = Icons.trending_up;
                          break;
                        case 'Stable':
                          color = Colors.blue;
                          icon = Icons.trending_flat;
                          break;
                        case 'Declining':
                          color = Colors.orange;
                          icon = Icons.trending_down;
                          break;
                        case 'Critical':
                          color = Colors.red;
                          icon = Icons.warning;
                          break;
                        default:
                          color = Colors.grey;
                          icon = Icons.help;
                      }
                      return DropdownMenuItem(
                        value: option,
                        child: Row(
                          children: [
                            Icon(icon, color: color, size: 20),
                            const SizedBox(width: 8),
                            Text(option, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _studentProgress = v!),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              _buildSectionTitle('Clinical Observations (Optional)'),
              const SizedBox(height: 8),
              TextField(
                controller: _diagnosisController,
                decoration: const InputDecoration(
                  hintText: 'Clinical observations, preliminary diagnosis, symptoms noted...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.medical_services),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 20),
              _buildSectionTitle('Recommendations & Next Steps'),
              const SizedBox(height: 8),
              TextField(
                controller: _recommendationsController,
                decoration: const InputDecoration(
                  hintText: 'Suggested exercises, coping strategies, resources, next session topics...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lightbulb),
                ),
                maxLines: 4,
              ),
              const SizedBox(height: 20),
              _buildSectionTitle('Medication Notes (Optional)'),
              const SizedBox(height: 8),
              TextField(
                controller: _medicationController,
                decoration: const InputDecoration(
                  hintText: 'Any medication-related observations or recommendations...',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.medication),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),
              _buildSectionTitle('Follow-up Required?'),
              SwitchListTile(
                title: const Text('Schedule follow-up session'),
                subtitle: const Text('Check if student needs another appointment'),
                value: _followUpRequired,
                activeColor: Colors.purple,
                onChanged: (v) => setState(() => _followUpRequired = v),
              ),
              if (_followUpRequired) ...[
                ListTile(
                  leading: const Icon(Icons.calendar_today, color: Colors.purple),
                  title: const Text('Follow-up Date'),
                  subtitle: Text(
                    _followUpDate != null
                        ? '${_followUpDate!.day}/${_followUpDate!.month}/${_followUpDate!.year}'
                        : 'Tap to select date',
                  ),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 90)),
                    );
                    if (date != null) setState(() => _followUpDate = date);
                  },
                ),
                TextField(
                  controller: _followUpNotesController,
                  decoration: const InputDecoration(
                    hintText: 'Notes for follow-up session...',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
              ],
              const SizedBox(height: 20),
              _buildSectionTitle('Sharing Permissions'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    CheckboxListTile(
                      title: const Text("Share with Student's Advisor"),
                      subtitle: const Text('Advisor can view this feedback'),
                      value: _shareWithAdvisor,
                      activeColor: Colors.purple,
                      onChanged: (v) => setState(() => _shareWithAdvisor = v ?? true),
                    ),
                    const Divider(height: 1),
                    CheckboxListTile(
                      title: const Text('Share with Other Psychologists'),
                      subtitle: const Text('Future psychologists can see this history'),
                      value: _shareWithOtherPros,
                      activeColor: Colors.purple,
                      onChanged: (v) => setState(() => _shareWithOtherPros = v ?? true),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _submitFeedback,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  icon: _isLoading
                      ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)
                  )
                      : const Icon(Icons.save),
                  label: const Text('Save Session Feedback'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudentInfoCard() {
    return Card(
      color: Colors.purple.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: Colors.purple,
              child: Text(
                widget.studentName.substring(0, 1),
                style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.studentName,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'ARID: ${widget.studentAridNo}',
                    style: TextStyle(color: Colors.grey.shade700),
                  ),
                  Text(
                    'Session #${widget.externalRefId}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: Colors.purple,
      ),
    );
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    _diagnosisController.dispose();
    _recommendationsController.dispose();
    _medicationController.dispose();
    _followUpNotesController.dispose();
    super.dispose();
  }
}