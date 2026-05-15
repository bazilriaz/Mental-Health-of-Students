import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class MonitorDashboardScreen extends StatefulWidget {
  final String monitorId;
  final String monitorName;
  final String? department;
  final String email;
  final String? contactNo;
  final String? officeLocation;

  const MonitorDashboardScreen({
    super.key,
    required this.monitorId,
    required this.monitorName,
    this.department,
    required this.email,
    this.contactNo,
    this.officeLocation,
  });

  @override
  State<MonitorDashboardScreen> createState() => _MonitorDashboardScreenState();
}

class _MonitorDashboardScreenState extends State<MonitorDashboardScreen> {
  final String apiBaseUrl = 'http://127.0.0.1:5000';

  List<dynamic> _students = [];
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _stats;

  // Controllers for add/edit dialog
  final _aridController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _departmentController = TextEditingController();
  final _admissionSessionController = TextEditingController();
  final _semesterController = TextEditingController();
  final _cgpaController = TextEditingController();
  final _genderController = TextEditingController();
  final _dobController = TextEditingController();
  final _familyIncomeController = TextEditingController();
  final _livingArrangementController = TextEditingController();
  final _motherStatusController = TextEditingController();
  final _fatherStatusController = TextEditingController();
  final _brotherCountController = TextEditingController();
  final _sisterCountController = TextEditingController();
  final _birthOrderController = TextEditingController();
  final _guardianIncomeController = TextEditingController();
  final _relationshipStatusController = TextEditingController();
  final _advisorIdController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadStudents();
    _loadStats();
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  Future<void> _loadStats() async {
    try {
      final token = await _getToken();
      final response = await http.get(
        Uri.parse('$apiBaseUrl/api/monitor/dashboard-stats'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            _stats = data['stats'];
          });
        }
      }
    } catch (e) {
      print('Stats error: $e');
    }
  }

  Future<void> _loadStudents() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = await _getToken();
      final response = await http.get(
        Uri.parse('$apiBaseUrl/api/monitor/students'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        setState(() {
          _students = data['students'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = data['message'] ?? 'Failed to load students';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Connection error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteStudent(String aridNo) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: Text('Are you sure you want to delete student $aridNo?\n\nThis will also delete all associated records (checkins, responses, diagnosis results, etc.).'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final token = await _getToken();
      final response = await http.delete(
        Uri.parse('$apiBaseUrl/api/monitor/students/$aridNo'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Student deleted')),
        );
        _loadStudents();
        _loadStats();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Delete failed'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _showStudentDialog({Map<String, dynamic>? student}) {
    final isEditing = student != null;

    if (isEditing) {
      _aridController.text = student['Student_Arid_No'] ?? '';
      _firstNameController.text = student['First_Name'] ?? '';
      _lastNameController.text = student['Last_Name'] ?? '';
      _emailController.text = student['Email'] ?? '';
      _passwordController.text = '';
      _departmentController.text = student['Department'] ?? '';
      _admissionSessionController.text = student['Admission_Session'] ?? '';
      _semesterController.text = student['Current_Semester']?.toString() ?? '';
      _cgpaController.text = student['CGPA']?.toString() ?? '';
      _genderController.text = student['Gender'] ?? '';
      _dobController.text = student['DOB'] ?? '';
      _familyIncomeController.text = student['Family_Income']?.toString() ?? '';
      _livingArrangementController.text = student['Living_Arrangement'] ?? '';
      _motherStatusController.text = student['Mother_Status'] ?? '';
      _fatherStatusController.text = student['Father_Status'] ?? '';
      _brotherCountController.text = student['Brother_Count']?.toString() ?? '';
      _sisterCountController.text = student['Sister_Count']?.toString() ?? '';
      _birthOrderController.text = student['Birth_Order']?.toString() ?? '';
      _guardianIncomeController.text = student['Guardian_Income_Range'] ?? '';
      _relationshipStatusController.text = student['Relationship_Status'] ?? '';
      _advisorIdController.text = student['Advisor_ID']?.toString() ?? '';
    } else {
      _clearControllers();
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEditing ? 'Edit Student' : 'Add New Student'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _aridController,
                decoration: const InputDecoration(
                  labelText: 'ARID No *',
                  hintText: 'e.g., 2022-Arid_3965',
                ),
                enabled: !isEditing,
              ),
              TextField(
                controller: _firstNameController,
                decoration: const InputDecoration(labelText: 'First Name *'),
              ),
              TextField(
                controller: _lastNameController,
                decoration: const InputDecoration(labelText: 'Last Name *'),
              ),
              TextField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email *'),
                keyboardType: TextInputType.emailAddress,
              ),
              TextField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: isEditing ? 'Password (leave blank to keep unchanged)' : 'Password *',
                ),
                obscureText: true,
              ),
              const Divider(height: 24),
              const Text('Optional Fields', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 8),
              TextField(
                controller: _departmentController,
                decoration: const InputDecoration(labelText: 'Department'),
              ),
              TextField(
                controller: _admissionSessionController,
                decoration: const InputDecoration(labelText: 'Admission Session'),
              ),
              TextField(
                controller: _semesterController,
                decoration: const InputDecoration(labelText: 'Current Semester'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _cgpaController,
                decoration: const InputDecoration(labelText: 'CGPA'),
                keyboardType: TextInputType.numberWithOptions(decimal: true),
              ),
              TextField(
                controller: _genderController,
                decoration: const InputDecoration(labelText: 'Gender'),
              ),
              TextField(
                controller: _dobController,
                decoration: const InputDecoration(labelText: 'Date of Birth (YYYY-MM-DD)'),
              ),
              TextField(
                controller: _familyIncomeController,
                decoration: const InputDecoration(labelText: 'Family Income'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _livingArrangementController,
                decoration: const InputDecoration(labelText: 'Living Arrangement'),
              ),
              TextField(
                controller: _motherStatusController,
                decoration: const InputDecoration(labelText: 'Mother Status'),
              ),
              TextField(
                controller: _fatherStatusController,
                decoration: const InputDecoration(labelText: 'Father Status'),
              ),
              TextField(
                controller: _brotherCountController,
                decoration: const InputDecoration(labelText: 'Brother Count'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _sisterCountController,
                decoration: const InputDecoration(labelText: 'Sister Count'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _birthOrderController,
                decoration: const InputDecoration(labelText: 'Birth Order'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: _guardianIncomeController,
                decoration: const InputDecoration(labelText: 'Guardian Income Range'),
              ),
              TextField(
                controller: _relationshipStatusController,
                decoration: const InputDecoration(labelText: 'Relationship Status'),
              ),
              TextField(
                controller: _advisorIdController,
                decoration: const InputDecoration(labelText: 'Advisor ID'),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _clearControllers();
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () async {
              if (_aridController.text.isEmpty ||
                  _firstNameController.text.isEmpty ||
                  _lastNameController.text.isEmpty ||
                  _emailController.text.isEmpty ||
                  (!isEditing && _passwordController.text.isEmpty)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please fill all required fields')),
                );
                return;
              }

              Navigator.pop(context);
              await _saveStudent(isEditing: isEditing, originalArid: student?['Student_Arid_No']);
            },
            child: Text(isEditing ? 'Update' : 'Add', style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _saveStudent({required bool isEditing, String? originalArid}) async {
    try {
      final token = await _getToken();
      final body = {
        'Student_Arid_No': _aridController.text.trim(),
        'First_Name': _firstNameController.text.trim(),
        'Last_Name': _lastNameController.text.trim(),
        'Email': _emailController.text.trim(),
        if (!isEditing || _passwordController.text.isNotEmpty)
          'Password': _passwordController.text,
        if (_departmentController.text.isNotEmpty)
          'Department': _departmentController.text.trim(),
        if (_admissionSessionController.text.isNotEmpty)
          'Admission_Session': _admissionSessionController.text.trim(),
        if (_semesterController.text.isNotEmpty)
          'Current_Semester': int.tryParse(_semesterController.text),
        if (_cgpaController.text.isNotEmpty)
          'CGPA': double.tryParse(_cgpaController.text),
        if (_genderController.text.isNotEmpty)
          'Gender': _genderController.text.trim(),
        if (_dobController.text.isNotEmpty)
          'DOB': _dobController.text.trim(),
        if (_familyIncomeController.text.isNotEmpty)
          'Family_Income': double.tryParse(_familyIncomeController.text),
        if (_livingArrangementController.text.isNotEmpty)
          'Living_Arrangement': _livingArrangementController.text.trim(),
        if (_motherStatusController.text.isNotEmpty)
          'Mother_Status': _motherStatusController.text.trim(),
        if (_fatherStatusController.text.isNotEmpty)
          'Father_Status': _fatherStatusController.text.trim(),
        if (_brotherCountController.text.isNotEmpty)
          'Brother_Count': int.tryParse(_brotherCountController.text),
        if (_sisterCountController.text.isNotEmpty)
          'Sister_Count': int.tryParse(_sisterCountController.text),
        if (_birthOrderController.text.isNotEmpty)
          'Birth_Order': int.tryParse(_birthOrderController.text),
        if (_guardianIncomeController.text.isNotEmpty)
          'Guardian_Income_Range': _guardianIncomeController.text.trim(),
        if (_relationshipStatusController.text.isNotEmpty)
          'Relationship_Status': _relationshipStatusController.text.trim(),
        if (_advisorIdController.text.isNotEmpty)
          'Advisor_ID': int.tryParse(_advisorIdController.text),
      };

      http.Response response;
      if (isEditing) {
        response = await http.put(
          Uri.parse('$apiBaseUrl/api/monitor/students/$originalArid'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: json.encode(body),
        );
      } else {
        response = await http.post(
          Uri.parse('$apiBaseUrl/api/monitor/students'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: json.encode(body),
        );
      }

      final data = json.decode(response.body);

      if ((response.statusCode == 200 || response.statusCode == 201) && data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Student saved successfully')),
        );
        _loadStudents();
        _loadStats();
        _clearControllers();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to save student'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _clearControllers() {
    _aridController.clear();
    _firstNameController.clear();
    _lastNameController.clear();
    _emailController.clear();
    _passwordController.clear();
    _departmentController.clear();
    _admissionSessionController.clear();
    _semesterController.clear();
    _cgpaController.clear();
    _genderController.clear();
    _dobController.clear();
    _familyIncomeController.clear();
    _livingArrangementController.clear();
    _motherStatusController.clear();
    _fatherStatusController.clear();
    _brotherCountController.clear();
    _sisterCountController.clear();
    _birthOrderController.clear();
    _guardianIncomeController.clear();
    _relationshipStatusController.clear();
    _advisorIdController.clear();
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monitor Dashboard'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.orange))
          : _errorMessage != null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadStudents,
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : RefreshIndicator(
        onRefresh: () async {
          await _loadStudents();
          await _loadStats();
        },
        color: Colors.orange,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Monitor Info Card
              Card(
                color: Colors.orange.shade50,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Colors.orange,
                    child: Icon(Icons.monitor, color: Colors.white),
                  ),
                  title: Text(widget.monitorName, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${widget.department ?? 'No Department'} • ${widget.email}'),
                ),
              ),
              const SizedBox(height: 16),

              // Stats Cards
              if (_stats != null) ...[
                Row(
                  children: [
                    _buildStatCard(
                      'Total Students',
                      _stats!['total_students']?.toString() ?? '0',
                      Icons.people,
                      Colors.blue,
                    ),
                    const SizedBox(width: 8),
                    _buildStatCard(
                      'Completed Profiles',
                      _stats!['completed_profiles']?.toString() ?? '0',
                      Icons.check_circle,
                      Colors.green,
                    ),
                    const SizedBox(width: 8),
                    _buildStatCard(
                      'Recent (7d)',
                      _stats!['recent_students']?.toString() ?? '0',
                      Icons.new_releases,
                      Colors.purple,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              // Students List Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Students (${_students.length})',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                    onPressed: () => _showStudentDialog(),
                    icon: const Icon(Icons.add, color: Colors.white),
                    label: const Text('Add Student', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Students List
              _students.isEmpty
                  ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No students found'),
                ),
              )
                  : ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _students.length,
                itemBuilder: (context, index) {
                  final student = _students[index];
                  final isComplete = student['Is_Profile_Complete'] ?? false;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: isComplete ? Colors.green : Colors.grey,
                        child: Text(
                          (student['First_Name']?[0] ?? '?').toString().toUpperCase(),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      title: Text(
                        '${student['First_Name'] ?? ''} ${student['Last_Name'] ?? ''}'.trim(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('ARID: ${student['Student_Arid_No']}'),
                          Text('Dept: ${student['Department'] ?? 'N/A'} • Sem: ${student['Current_Semester'] ?? 'N/A'}'),
                          if (student['Advisor_Name'] != null)
                            Text('Advisor: ${student['Advisor_Name']}'),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _showStudentDialog(student: student),
                            tooltip: 'Edit',
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _deleteStudent(student['Student_Arid_No']),
                            tooltip: 'Delete',
                          ),
                        ],
                      ),
                      isThreeLine: true,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _aridController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _departmentController.dispose();
    _admissionSessionController.dispose();
    _semesterController.dispose();
    _cgpaController.dispose();
    _genderController.dispose();
    _dobController.dispose();
    _familyIncomeController.dispose();
    _livingArrangementController.dispose();
    _motherStatusController.dispose();
    _fatherStatusController.dispose();
    _brotherCountController.dispose();
    _sisterCountController.dispose();
    _birthOrderController.dispose();
    _guardianIncomeController.dispose();
    _relationshipStatusController.dispose();
    _advisorIdController.dispose();
    super.dispose();
  }
}