import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';

class StudentRemediesScreen extends StatefulWidget {
  final String aridNo;
  final List<dynamic> remedies;
  final int completedCount;
  final bool hasAdvisorReferral;
  final int? sessionNumber;
  final VoidCallback onRemedyUpdated;

  const StudentRemediesScreen({
    Key? key,
    required this.aridNo,
    required this.remedies,
    required this.completedCount,
    required this.hasAdvisorReferral,
    this.sessionNumber,
    required this.onRemedyUpdated,
  }) : super(key: key);

  @override
  State<StudentRemediesScreen> createState() => _StudentRemediesScreenState();
}

class _StudentRemediesScreenState extends State<StudentRemediesScreen> {
  // ✅ FIXED: Removed trailing space
  final String baseUrl = 'http://127.0.0.1:5000';
  bool isUpdating = false;

  late List<dynamic> _localRemedies;
  late int _localCompletedCount;
  final Set<int> _updatingRemedies = {};
  Map<String, dynamic>? advisorInfo;
  bool hasAdvisor = false;
  bool isLoadingAdvisor = true;

  @override
  void initState() {
    super.initState();
    _localRemedies = _removeDuplicatesByRemedyId(widget.remedies);
    _localCompletedCount = widget.completedCount;
    _fetchAdvisorInfo();
  }

  List<dynamic> _removeDuplicatesByRemedyId(List<dynamic> remedies) {
    final seenRemedyIds = <int>{};
    final uniqueRemedies = <dynamic>[];

    for (final remedy in remedies) {
      final remedyId = remedy['Remedy_ID'] as int? ?? remedy['remedy_id'] as int?;
      if (remedyId != null && !seenRemedyIds.contains(remedyId)) {
        seenRemedyIds.add(remedyId);
        uniqueRemedies.add(remedy);
      }
    }

    print('Removed duplicates: ${remedies.length} -> ${uniqueRemedies.length} remedies');
    return uniqueRemedies;
  }

  @override
  void didUpdateWidget(StudentRemediesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.remedies != widget.remedies) {
      setState(() {
        _localRemedies = _removeDuplicatesByRemedyId(widget.remedies);
        _localCompletedCount = widget.completedCount;
      });
    }
  }

  Future<void> _fetchAdvisorInfo() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/api/student/advisor/${widget.aridNo}'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            hasAdvisor = data['has_advisor'] ?? false;
            advisorInfo = data['advisor'];
            isLoadingAdvisor = false;
          });
        }
      }
    } catch (e) {
      print('Error fetching advisor: $e');
      setState(() => isLoadingAdvisor = false);
    }
  }

  Future<void> _requestAppointment() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _AppointmentRequestDialog(),
    );

    if (result != null) {
      try {
        final response = await http.post(
          Uri.parse('$baseUrl/api/student/request-advisor'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'arid_no': widget.aridNo,
            'preferred_date': result['date'],
            'concerns': result['concerns'],
            'issue_category': result['category'],
          }),
        ).timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Appointment request submitted!')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _updateRemedyStatus(int assignmentId, String newStatus) async {
    print('Updating remedy $assignmentId to $newStatus');

    setState(() {
      _updatingRemedies.add(assignmentId);
    });

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/update-remedy-status'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'assignment_id': assignmentId,
          'status': newStatus,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            final index = _localRemedies.indexWhere(
                    (r) => r['Assignment_ID'] == assignmentId || r['assignment_id'] == assignmentId
            );
            if (index != -1) {
              _localRemedies[index]['Status'] = newStatus;
              _localRemedies[index]['status'] = newStatus;
            }
            _localCompletedCount = _localRemedies.where(
                    (r) {
                  final status = (r['Status'] ?? r['status'] ?? 'Pending').toString().toLowerCase();
                  return status == 'completed';
                }
            ).length;
          });

          widget.onRemedyUpdated();

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Remedy marked as $newStatus')),
          );
        } else {
          throw Exception(data['error'] ?? 'Update failed');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      print('Error updating remedy: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() {
        _updatingRemedies.remove(assignmentId);
      });
    }
  }

  Future<void> _launchResource(String? url) async {
    if (url == null || url.isEmpty) return;

    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open link')),
      );
    }
  }

  Future<void> _contactAdvisor(String? email, String? phone) async {
    if (email != null && email.isNotEmpty) {
      final uri = Uri.parse('mailto:$email');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return;
      }
    }

    if (phone != null && phone.isNotEmpty) {
      final uri = Uri.parse('tel:$phone');
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
        return;
      }
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No contact information available')),
    );
  }

  void _showRemedyImage(String? imagePath, String title) {
    if (imagePath == null || imagePath.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No image available for this remedy')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: InteractiveViewer(
                  minScale: 0.5,
                  maxScale: 4.0,
                  child: Image.asset(
                    imagePath,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.broken_image, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 16),
                            Text(
                              'Image not found',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remedies = _localRemedies;
    final completedCount = _localCompletedCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Remedies'),
        backgroundColor: Colors.teal,
        foregroundColor: Colors.white,
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '$completedCount Done',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (!isLoadingAdvisor && hasAdvisor) _buildAdvisorCard(),
            if (!isLoadingAdvisor && !hasAdvisor && widget.hasAdvisorReferral)
              _buildNoAdvisorWarning(),
            const SizedBox(height: 16),
            if (widget.hasAdvisorReferral) _buildAdvisorReferralCard(),
            const SizedBox(height: 16),
            if (remedies.isEmpty)
              _buildEmptyState()
            else
              ...remedies.map((remedy) => _buildRemedyCard(remedy)),
          ],
        ),
      ),
    );
  }

  Widget _buildAdvisorCard() {
    if (advisorInfo == null) return const SizedBox.shrink();

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.teal.shade200, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.teal.shade100,
                  radius: 30,
                  child: Icon(Icons.person, size: 30, color: Colors.teal.shade700),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Assigned Advisor',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        advisorInfo!['full_name'] ?? 'Unknown',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        advisorInfo!['department'] ?? '',
                        style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (advisorInfo!['specialization'] != null)
              Text(
                'Specialization: ${advisorInfo!['specialization']}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _requestAppointment(),
                    icon: const Icon(Icons.calendar_today),
                    label: const Text('Book Appointment'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: () => _contactAdvisor(advisorInfo!['email'], advisorInfo!['phone']),
                  icon: const Icon(Icons.contact_mail),
                  tooltip: 'Contact Advisor',
                  color: Colors.teal,
                ),
              ],
            ),
            if (advisorInfo!['office_location'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.location_on, size: 16, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Text(advisorInfo!['office_location'], style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoAdvisorWarning() {
    return Card(
      color: Colors.orange.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.orange.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.warning, color: Colors.orange.shade700),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'You have been recommended to see an advisor, but none is currently assigned. Please contact administration.',
                style: TextStyle(color: Colors.orange.shade900, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdvisorReferralCard() {
    return Card(
      color: Colors.orange.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.orange.shade200)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.person_pin, color: Colors.orange.shade700, size: 40),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Advisor Consultation Recommended',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.orange.shade900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Some of your identified concerns require professional guidance beyond self-help remedies.',
                        style: TextStyle(fontSize: 13, color: Colors.orange.shade800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (hasAdvisor)
              ElevatedButton.icon(
                onPressed: () => _requestAppointment(),
                icon: const Icon(Icons.calendar_today),
                label: const Text('Schedule Appointment'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange.shade700, foregroundColor: Colors.white),
              )
            else
              Text(
                'An advisor will be assigned to you shortly.',
                style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontStyle: FontStyle.italic),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.healing, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text('No Active Remedies', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
          const SizedBox(height: 8),
          Text('Complete an assessment to get personalized recommendations', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade500)),
        ],
      ),
    );
  }

  Widget _buildRemedyCard(dynamic remedy) {
    final assignmentId = remedy['Assignment_ID'] ?? remedy['assignment_id'];
    final title = remedy['Title'] ?? remedy['title'] ?? 'Unknown';
    final description = remedy['Description'] ?? remedy['description'] ?? '';
    final type = remedy['Remedy_Type'] ?? remedy['remedy_type'] ?? 'General';
    final duration = remedy['Duration_Minutes'] ?? remedy['duration_minutes'];
    final status = remedy['Status'] ?? remedy['status'] ?? 'Pending';
    final resourceLink = remedy['Resource_Link'] ?? remedy['resource_link'];
    final imagePath = remedy['Image_Path'] ?? remedy['image_path'];

    final isThisRemedyUpdating = _updatingRemedies.contains(assignmentId);

    Color typeColor = _getTypeColor(type);
    IconData typeIcon = _getTypeIcon(type);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          if (imagePath != null && imagePath.toString().isNotEmpty)
            InkWell(
              onTap: () => _showRemedyImage(imagePath.toString(), title),
              child: Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  color: Colors.grey.shade200,
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                  child: Image.asset(
                    imagePath.toString(),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: typeColor.withOpacity(0.1),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(typeIcon, size: 48, color: typeColor),
                              const SizedBox(height: 8),
                              Text(
                                'Image not available',
                                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: typeColor.withOpacity(0.1),
              borderRadius: imagePath != null && imagePath.toString().isNotEmpty
                  ? BorderRadius.zero
                  : const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                  child: Icon(typeIcon, color: typeColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text('$type ${duration != null ? '• $duration min' : ''}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
                _buildStatusChip(status),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(description, style: TextStyle(fontSize: 14, color: Colors.grey.shade800, height: 1.5)),

                if (imagePath != null && imagePath.toString().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: () => _showRemedyImage(imagePath.toString(), title),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.purple.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.purple.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.image, size: 16, color: Colors.purple.shade700),
                          const SizedBox(width: 8),
                          Text(
                            'View Full Image',
                            style: TextStyle(color: Colors.purple.shade700, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                if (resourceLink != null && resourceLink.toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: () => _launchResource(resourceLink.toString()),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.blue.shade200)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.open_in_new, size: 16, color: Colors.blue.shade700),
                          const SizedBox(width: 8),
                          Text('Open Resource', style: TextStyle(color: Colors.blue.shade700, fontWeight: FontWeight.w500)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                if (status.toString().toLowerCase() == 'pending') ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isThisRemedyUpdating ? null : () => _updateRemedyStatus(assignmentId, 'In Progress'),
                      icon: isThisRemedyUpdating
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.play_arrow),
                      label: const Text('Start'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                    ),
                  ),
                ] else if (status.toString().toLowerCase() == 'in progress') ...[
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isThisRemedyUpdating ? null : () => _updateRemedyStatus(assignmentId, 'Completed'),
                      icon: isThisRemedyUpdating
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.check),
                      label: const Text('Mark Complete'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                    ),
                  ),
                ] else ...[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_circle, color: Colors.green.shade700),
                          const SizedBox(width: 8),
                          Text('Completed', style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color color;
    IconData icon;

    final statusLower = status.toString().toLowerCase();

    switch (statusLower) {
      case 'completed':
        color = Colors.green;
        icon = Icons.check_circle;
        break;
      case 'in progress':
        color = Colors.blue;
        icon = Icons.play_circle;
        break;
      default:
        color = Colors.orange;
        icon = Icons.pending;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20), border: Border.all(color: color)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(status.toString(), style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'cognitive': return Colors.blue;
      case 'physical': return Colors.green;
      case 'social': return Colors.orange;
      case 'spiritual': return Colors.purple;
      default: return Colors.teal;
    }
  }

  IconData _getTypeIcon(String type) {
    switch (type.toLowerCase()) {
      case 'cognitive': return Icons.psychology;
      case 'physical': return Icons.fitness_center;
      case 'social': return Icons.people;
      case 'spiritual': return Icons.self_improvement;
      default: return Icons.healing;
    }
  }
}

class _AppointmentRequestDialog extends StatefulWidget {
  @override
  State<_AppointmentRequestDialog> createState() => _AppointmentRequestDialogState();
}

class _AppointmentRequestDialogState extends State<_AppointmentRequestDialog> {
  final _concernsController = TextEditingController();
  DateTime? selectedDate;
  String selectedCategory = 'General';

  final List<String> categories = [
    'General',
    'Academic Stress',
    'Financial Issues',
    'Mental Health',
    'Career Guidance',
    'Personal Issues',
  ];

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Request Appointment'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('Preferred Date'),
              subtitle: Text(selectedDate != null ? '${selectedDate!.day}/${selectedDate!.month}/${selectedDate!.year}' : 'Tap to select'),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now().add(const Duration(days: 1)),
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 30)),
                );
                if (date != null) setState(() => selectedDate = date);
              },
            ),
            DropdownButtonFormField<String>(
              value: selectedCategory,
              decoration: const InputDecoration(labelText: 'Issue Category'),
              items: categories.map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
              onChanged: (val) => setState(() => selectedCategory = val!),
            ),
            TextField(
              controller: _concernsController,
              decoration: const InputDecoration(labelText: 'Brief Description of Concerns', hintText: 'Describe what you would like to discuss...'),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: selectedDate == null ? null : () {
            Navigator.pop(context, {
              'date': selectedDate!.toIso8601String(),
              'concerns': _concernsController.text,
              'category': selectedCategory,
            });
          },
          child: const Text('Submit Request'),
        ),
      ],
    );
  }
}