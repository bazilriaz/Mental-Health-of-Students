import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

// ==================== MANAGE ADVISORS SCREEN ====================
// Navigate to this screen from Admin Dashboard > Advisors tab > "Manage Advisors" button

class ManageAdvisorsScreen extends StatefulWidget {
  const ManageAdvisorsScreen({super.key});

  @override
  State<ManageAdvisorsScreen> createState() => _ManageAdvisorsScreenState();
}

class _ManageAdvisorsScreenState extends State<ManageAdvisorsScreen> {
  List<dynamic> _advisors = [];
  List<dynamic> _unassignedStudents = [];
  bool _isLoading = true;
  bool _isLoadingStudents = false;
  String? _token;
  String? _errorMessage;
  String? _studentErrorMessage;

  static const String baseUrl = 'http://127.0.0.1:5000';

  final _searchController = TextEditingController();
  List<dynamic> _filteredAdvisors = [];

  @override
  void initState() {
    super.initState();
    _loadToken();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    _filterAdvisors(_searchController.text);
  }

  void _filterAdvisors(String query) {
    if (query.isEmpty) {
      setState(() => _filteredAdvisors = List.from(_advisors));
      return;
    }
    final lowerQuery = query.toLowerCase();
    setState(() {
      _filteredAdvisors = _advisors.where((advisor) {
        final name = (advisor['Full_Name'] ?? '').toString().toLowerCase();
        final email = (advisor['Email'] ?? '').toString().toLowerCase();
        final dept = (advisor['Department'] ?? '').toString().toLowerCase();
        final spec = (advisor['Specialization'] ?? '').toString().toLowerCase();
        return name.contains(lowerQuery) ||
            email.contains(lowerQuery) ||
            dept.contains(lowerQuery) ||
            spec.contains(lowerQuery);
      }).toList();
    });
  }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _token = prefs.getString('token'));
    if (_token != null) {
      await _fetchAdvisors();
    }
  }

  Future<void> _fetchAdvisors() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/advisors'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _advisors = data['advisors'] ?? [];
          _filteredAdvisors = List.from(_advisors);
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Error: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Connection error: $e';
      });
    }
  }

  Future<void> _fetchUnassignedStudents() async {
    setState(() {
      _isLoadingStudents = true;
      _studentErrorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/students?unassigned=true'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _unassignedStudents = data['students'] ?? [];
          _isLoadingStudents = false;
        });
      } else {
        setState(() {
          _isLoadingStudents = false;
          _studentErrorMessage = 'Error loading students: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingStudents = false;
        _studentErrorMessage = 'Connection error: $e';
      });
    }
  }

  // ==================== ADD / EDIT ADVISOR ====================
  Future<void> _showAdvisorDialog({Map<String, dynamic>? existingAdvisor}) async {
    final isEdit = existingAdvisor != null;
    final formKey = GlobalKey<FormState>();

    final nameController = TextEditingController(text: existingAdvisor?['Full_Name'] ?? '');
    final emailController = TextEditingController(text: existingAdvisor?['Email'] ?? '');
    final phoneController = TextEditingController(text: existingAdvisor?['Phone'] ?? '');
    final deptController = TextEditingController(text: existingAdvisor?['Department'] ?? '');
    final specController = TextEditingController(text: existingAdvisor?['Specialization'] ?? '');
    final officeController = TextEditingController(text: existingAdvisor?['Office_Location'] ?? '');
    final hoursController = TextEditingController(text: existingAdvisor?['Available_Hours'] ?? '');
    final passwordController = TextEditingController();

    bool isActive = existingAdvisor?['Is_Active'] ?? true;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(isEdit ? Icons.edit : Icons.person_add, color: Colors.indigo),
              const SizedBox(width: 8),
              Text(isEdit ? 'Edit Advisor' : 'Add New Advisor'),
            ],
          ),
          content: SizedBox(
            width: 500,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Full Name *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.person),
                      ),
                      validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.email),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: (value) {
                        if (value?.isEmpty ?? true) return 'Required';
                        if (!value!.contains('@')) return 'Invalid email';
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneController,
                      decoration: const InputDecoration(
                        labelText: 'Phone',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.phone),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: deptController,
                            decoration: const InputDecoration(
                              labelText: 'Department',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.business),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: specController,
                            decoration: const InputDecoration(
                              labelText: 'Specialization',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.psychology),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: officeController,
                      decoration: const InputDecoration(
                        labelText: 'Office Location',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_on),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: hoursController,
                      decoration: const InputDecoration(
                        labelText: 'Available Hours',
                        hintText: 'e.g., Mon-Fri 9AM-5PM',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.access_time),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (!isEdit) ...[
                      TextFormField(
                        controller: passwordController,
                        decoration: const InputDecoration(
                          labelText: 'Password *',
                          hintText: 'Min 6 characters',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.lock),
                        ),
                        obscureText: true,
                        validator: (value) => (value?.length ?? 0) < 6 ? 'Min 6 characters' : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    SwitchListTile(
                      title: const Text('Active', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Advisor can be assigned students'),
                      value: isActive,
                      onChanged: (value) => setDialogState(() => isActive = value),
                      activeColor: Colors.indigo,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final body = {
                  'Full_Name': nameController.text,
                  'Email': emailController.text,
                  'Phone': phoneController.text,
                  'Department': deptController.text,
                  'Specialization': specController.text,
                  'Office_Location': officeController.text,
                  'Available_Hours': hoursController.text,
                  'Is_Active': isActive,
                };

                if (!isEdit) {
                  body['Password'] = passwordController.text;
                }

                Navigator.pop(context);

                if (isEdit) {
                  await _updateAdvisor(existingAdvisor!['Advisor_ID'], body);
                } else {
                  await _addAdvisor(body);
                }
              },
              icon: Icon(isEdit ? Icons.save : Icons.add),
              label: Text(isEdit ? 'Update Advisor' : 'Add Advisor'),
              style: ElevatedButton.styleFrom(
                backgroundColor: isEdit ? Colors.orange[700] : Colors.indigo[700],
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addAdvisor(Map<String, dynamic> advisorData) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/advisors'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(advisorData),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Advisor added: ${data['advisor_name']}'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchAdvisors();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed: ${data['message']}'),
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

  Future<void> _updateAdvisor(int advisorId, Map<String, dynamic> advisorData) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/admin/advisors/$advisorId'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(advisorData),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Advisor updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchAdvisors();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed: ${data['message']}'),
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

  // ==================== DELETE ADVISOR ====================
  Future<void> _showDeleteConfirmation(Map<String, dynamic> advisor) async {
    final students = advisor['assigned_students'] as List<dynamic>? ?? [];

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Advisor?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Are you sure you want to delete ${advisor['Full_name']}?'),
            const SizedBox(height: 12),
            if (students.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: Row(
                  children: [
                    Icon(Icons.warning_amber, color: Colors.orange[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This advisor has ${students.length} assigned student(s). They will become unassigned.',
                        style: TextStyle(color: Colors.orange[800], fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'This action cannot be undone.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete),
            label: const Text('Yes, Delete'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _deleteAdvisor(advisor['Advisor_ID']);
    }
  }

  Future<void> _deleteAdvisor(int advisorId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/admin/advisors/$advisorId'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Advisor deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchAdvisors();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed: ${data['message']}'),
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

  // ==================== ASSIGN / REMOVE STUDENTS ====================
  Future<void> _showManageStudentsDialog(Map<String, dynamic> advisor) async {
    await _fetchUnassignedStudents();
    final assignedStudents = List<dynamic>.from(advisor['assigned_students'] ?? []);
    final advisorId = advisor['Advisor_ID'];
    final advisorName = advisor['Full_Name'];

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.people, color: Colors.indigo),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Manage Students - $advisorName',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 600,
          height: 500,
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(icon: Icon(Icons.people), text: 'Assigned'),
                    Tab(icon: Icon(Icons.person_add), text: 'Assign New'),
                  ],
                  labelColor: Colors.indigo,
                  indicatorColor: Colors.indigo,
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      // TAB 1: Currently Assigned
                      _buildAssignedStudentsTab(assignedStudents, advisorId),
                      // TAB 2: Assign New Students
                      _buildUnassignedStudentsTab(advisorId),
                    ],
                  ),
                ),
              ],
            ),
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

    // Refresh after dialog closes
    _fetchAdvisors();
  }

  Widget _buildAssignedStudentsTab(List<dynamic> assignedStudents, int advisorId) {
    if (assignedStudents.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.people_outline, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'No students assigned yet',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: assignedStudents.length,
      itemBuilder: (context, index) {
        final student = assignedStudents[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.indigo[100],
            child: Text(
              (student['First_Name'] ?? '?')[0].toUpperCase(),
              style: TextStyle(color: Colors.indigo[900], fontWeight: FontWeight.bold),
            ),
          ),
          title: Text('${student['First_Name'] ?? ''} ${student['Last_Name'] ?? ''}'),
          subtitle: Text(student['Student_Arid_No'] ?? ''),
          trailing: IconButton(
            icon: const Icon(Icons.remove_circle, color: Colors.red),
            tooltip: 'Remove Assignment',
            onPressed: () => _removeStudentFromAdvisor(advisorId, student['Student_Arid_No']),
          ),
        );
      },
    );
  }

  Widget _buildUnassignedStudentsTab(int advisorId) {
    if (_isLoadingStudents) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_studentErrorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red[300]),
            const SizedBox(height: 8),
            Text(_studentErrorMessage!, style: TextStyle(color: Colors.red[700])),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _fetchUnassignedStudents,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_unassignedStudents.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 64, color: Colors.green[400]),
            const SizedBox(height: 16),
            Text(
              'All students are assigned!',
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _unassignedStudents.length,
      itemBuilder: (context, index) {
        final student = _unassignedStudents[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: Colors.green[100],
            child: Text(
              (student['First_Name'] ?? '?')[0].toUpperCase(),
              style: TextStyle(color: Colors.green[800], fontWeight: FontWeight.bold),
            ),
          ),
          title: Text('${student['First_Name'] ?? ''} ${student['Last_Name'] ?? ''}'),
          subtitle: Text('${student['Student_Arid_No']} • ${student['Department'] ?? 'No Dept'}'),
          trailing: ElevatedButton.icon(
            onPressed: () => _assignStudentToAdvisor(advisorId, student['Student_Arid_No']),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Assign'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[700],
              foregroundColor: Colors.white,
            ),
          ),
        );
      },
    );
  }

  Future<void> _assignStudentToAdvisor(int advisorId, String studentAridNo) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/assign-student'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'advisor_id': advisorId,
          'student_arid_no': studentAridNo,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Student assigned successfully'),
            backgroundColor: Colors.green,
          ),
        );
        // Refresh both lists
        await _fetchUnassignedStudents();
        await _fetchAdvisors();
        if (mounted) setState(() {});
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed: ${data['message']}'),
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

  Future<void> _removeStudentFromAdvisor(int advisorId, String studentAridNo) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Student?'),
        content: const Text('This student will become unassigned. Are you sure?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/unassign-student'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'student_arid_no': studentAridNo,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Student removed from advisor'),
            backgroundColor: Colors.green,
          ),
        );
        await _fetchUnassignedStudents();
        await _fetchAdvisors();
        if (mounted) setState(() {});
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed: ${data['message']}'),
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

  // ==================== VIEW ADVISOR DETAILS ====================
  void _viewAdvisorDetails(Map<String, dynamic> advisor) {
    final students = advisor['assigned_students'] as List<dynamic>? ?? [];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(advisor['Full_Name'] ?? 'Advisor Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Email', advisor['Email']),
              _buildDetailRow('Phone', advisor['Phone']),
              _buildDetailRow('Department', advisor['Department']),
              _buildDetailRow('Specialization', advisor['Specialization']),
              _buildDetailRow('Office', advisor['Office_Location']),
              _buildDetailRow('Hours', advisor['Available_Hours']),
              _buildDetailRow('Status', advisor['Is_Active'] == true ? 'Active' : 'Inactive'),
              const Divider(height: 24),
              Text(
                'Assigned Students (${students.length})',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              if (students.isEmpty)
                const Text('No students assigned', style: TextStyle(color: Colors.grey))
              else
                ...students.map((s) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Icon(Icons.school, size: 16, color: Colors.indigo),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('${s['First_Name']} ${s['Last_Name']} (${s['Student_Arid_No']})'),
                      ),
                    ],
                  ),
                )),
            ],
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

  Widget _buildDetailRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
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

  // ==================== BUILD ====================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Advisors'),
        backgroundColor: Colors.indigo[900],
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchAdvisors,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with Add Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Advisors',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo[900],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add, edit, delete advisors and manage student assignments',
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                  ],
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAdvisorDialog(),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Add New Advisor'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Search
            SizedBox(
              width: 400,
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search advisors...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: Colors.white,
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      _filterAdvisors('');
                    },
                  )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Error
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error, color: Colors.red[700]),
                    const SizedBox(width: 8),
                    Text(_errorMessage!, style: TextStyle(color: Colors.red[700])),
                  ],
                ),
              ),

            // Stats
            if (_searchController.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'Found ${_filteredAdvisors.length} advisor(s)',
                  style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500),
                ),
              ),

            // Advisors List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredAdvisors.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text(
                      _searchController.text.isEmpty
                          ? 'No advisors found'
                          : 'No advisors match "${_searchController.text}"',
                      style: TextStyle(color: Colors.grey[600], fontSize: 16),
                    ),
                  ],
                ),
              )
                  : ListView.builder(
                itemCount: _filteredAdvisors.length,
                itemBuilder: (context, index) {
                  final advisor = _filteredAdvisors[index];
                  final students = advisor['assigned_students'] as List<dynamic>? ?? [];
                  final isActive = advisor['Is_Active'] ?? true;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 16),
                    elevation: 3,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      leading: CircleAvatar(
                        backgroundColor: isActive ? Colors.green[100] : Colors.grey[300],
                        radius: 28,
                        child: Icon(
                          Icons.support_agent,
                          color: isActive ? Colors.green[700] : Colors.grey[600],
                          size: 28,
                        ),
                      ),
                      title: Row(
                        children: [
                          Text(
                            advisor['Full_Name'] ?? 'Unknown',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(width: 12),
                          if (!isActive)
                            Chip(
                              label: const Text('INACTIVE'),
                              backgroundColor: Colors.grey[200],
                              side: BorderSide.none,
                              labelStyle: const TextStyle(fontSize: 10, color: Colors.grey),
                            ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${advisor['Specialization'] ?? 'General Counselor'} • ${advisor['Department'] ?? 'No Department'}',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                          Text(
                            '${students.length} Student(s) Assigned',
                            style: TextStyle(
                              color: students.isEmpty ? Colors.grey[500] : Colors.indigo[700],
                              fontWeight: students.isEmpty ? FontWeight.normal : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.orange),
                            tooltip: 'Edit Advisor',
                            onPressed: () => _showAdvisorDialog(existingAdvisor: advisor),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            tooltip: 'Delete Advisor',
                            onPressed: () => _showDeleteConfirmation(advisor),
                          ),
                        ],
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildInfoRow('Email', advisor['Email']),
                              _buildInfoRow('Phone', advisor['Phone']),
                              _buildInfoRow('Office', advisor['Office_Location']),
                              _buildInfoRow('Hours', advisor['Available_Hours']),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => _viewAdvisorDetails(advisor),
                                    icon: const Icon(Icons.visibility),
                                    label: const Text('View Details'),
                                  ),
                                  const SizedBox(width: 12),
                                  ElevatedButton.icon(
                                    onPressed: () => _showManageStudentsDialog(advisor),
                                    icon: const Icon(Icons.people),
                                    label: const Text('Manage Students'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.indigo[700],
                                      foregroundColor: Colors.white,
                                    ),
                                  ),
                                ],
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
          ],
        ),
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
            width: 120,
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

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }
}
