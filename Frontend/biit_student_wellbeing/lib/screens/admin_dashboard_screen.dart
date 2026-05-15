import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'login_screen.dart';
import 'student_dashboard_screen.dart';
import 'manage_advisors_screen.dart';
import 'manage_professionals_screen.dart';
import 'student_card_screen.dart';

// ==================== MAIN ADMIN DASHBOARD ====================

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  Map<String, dynamic> _stats = {};
  bool _isLoadingStats = true;
  String? _token;
  String? _adminName;

  static const String baseUrl = 'http://127.0.0.1:5000';

  final List<Widget> _screens = [];

  @override
  void initState() {
    super.initState();
    _screens.addAll([
      const _DashboardOverviewScreen(),
      const _StudentProfilesScreen(),
      const _AdvisorsCoordinationScreen(),
      const _AddQuestionScreen(),
      const _AdminProfileQuestionsScreen(),
      const ManageProfessionalsScreen(),
    ]);
    _loadTokenAndData();
  }

  Future<void> _loadTokenAndData() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _token = prefs.getString('token');
      final userStr = prefs.getString('user');
      if (userStr != null) {
        final user = jsonDecode(userStr);
        _adminName = user['first_name'] ?? 'Admin';
      }
    });

    if (_token != null) {
      await _fetchDashboardStats();
    }
  }

  Future<void> _fetchDashboardStats() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/dashboard-stats'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _stats = data['stats'] ?? {};
          _isLoadingStats = false;
        });
      } else {
        setState(() => _isLoadingStats = false);
      }
    } catch (e) {
      setState(() => _isLoadingStats = false);
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BIIT Admin Dashboard'),
        backgroundColor: Colors.indigo[900],
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(child: Text('Welcome, $_adminName')),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchDashboardStats,
            tooltip: 'Refresh Data',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            extended: MediaQuery.of(context).size.width > 1200,
            minExtendedWidth: 250,
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
            backgroundColor: Colors.indigo[50],
            selectedIconTheme: IconThemeData(color: Colors.indigo[900], size: 28),
            unselectedIconTheme: IconThemeData(color: Colors.grey[600]),
            selectedLabelTextStyle: TextStyle(
              color: Colors.indigo[900],
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
            unselectedLabelTextStyle: TextStyle(
              color: Colors.grey[600],
              fontSize: 12,
            ),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard),
                label: Text('Dashboard'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: Text('Students'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.support_agent_outlined),
                selectedIcon: Icon(Icons.support_agent),
                label: Text('Advisors'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.add_circle_outline),
                selectedIcon: Icon(Icons.add_circle),
                label: Text('Add Question'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.quiz_outlined),
                selectedIcon: Icon(Icons.quiz),
                label: Text('Profile Qs'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.psychology_outlined),
                selectedIcon: Icon(Icons.psychology),
                label: Text('Professionals'),
              ),
            ],
          ),
          const VerticalDivider(thickness: 1, width: 1),
          Expanded(
            child: Container(
              color: Colors.grey[100],
              child: _selectedIndex == 0 && _isLoadingStats
                  ? const Center(child: CircularProgressIndicator())
                  : _screens[_selectedIndex],
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== DASHBOARD OVERVIEW ====================

class _DashboardOverviewScreen extends StatefulWidget {
  const _DashboardOverviewScreen();

  @override
  State<_DashboardOverviewScreen> createState() => _DashboardOverviewScreenState();
}

class _DashboardOverviewScreenState extends State<_DashboardOverviewScreen> {
  Map<String, dynamic> _stats = {};
  bool _isLoading = true;
  String? _token;
  String? _errorMessage;

  static const String baseUrl = 'http://127.0.0.1:5000';

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _token = prefs.getString('token'));
    if (_token != null) {
      _fetchStats();
    }
  }

  Future<void> _fetchStats() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/dashboard-stats'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _stats = data['stats'] ?? {};
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Server error: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Connection error: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Dashboard Overview',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: Colors.indigo[900],
            ),
          ),
          const SizedBox(height: 24),

          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[300]!),
              ),
              child: Row(
                children: [
                  Icon(Icons.error, color: Colors.red[700]),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.red[700]),
                    ),
                  ),
                  TextButton(
                    onPressed: _fetchStats,
                    child: const Text('RETRY'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],

          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
            children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: MediaQuery.of(context).size.width > 800 ? 4 : 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.5,
                children: [
                  _buildStatCard(
                    'Total Students',
                    (_stats['total_students'] ?? 0).toString(),
                    Icons.people,
                    Colors.blue,
                    Colors.blue[50]!,
                  ),
                  _buildStatCard(
                    'Advisors',
                    (_stats['total_advisors'] ?? 0).toString(),
                    Icons.support_agent,
                    Colors.green,
                    Colors.green[50]!,
                  ),
                  _buildStatCard(
                    'Pending Deep Dives',
                    (_stats['pending_deep_dives'] ?? 0).toString(),
                    Icons.warning,
                    Colors.red,
                    Colors.red[50]!,
                  ),
                  _buildStatCard(
                    'Questions',
                    (_stats['total_questions'] ?? 0).toString(),
                    Icons.help_outline,
                    Colors.purple,
                    Colors.purple[50]!,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _buildRiskDistribution(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color, Color bgColor) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: bgColor,
        ),
        padding: const EdgeInsets.all(20),
        child: FittedBox( // Added FittedBox to prevent overflow
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min, // Added to minimize height
            children: [
              Icon(icon, size: 48, color: color),
              const SizedBox(height: 12),
              Text(
                value,
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRiskDistribution() {
    final distribution = _stats['risk_distribution'] as List<dynamic>? ?? [];
    if (distribution.isEmpty) return const SizedBox.shrink();

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, // Added to minimize height
          children: [
            Text(
              'Risk Level Distribution',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ...distribution.map((item) {
              final level = item['level'] ?? 'Unknown';
              final count = item['count'] ?? 0;
              final color = _getRiskColor(level);
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        level,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    Text(
                      count.toString(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: color,
                        fontSize: 18,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ],
        ),
      ),
    );
  }

  Color _getRiskColor(String level) {
    switch (level.toLowerCase()) {
      case 'critical': return Colors.red;
      case 'high': return Colors.orange;
      case 'moderate': return Colors.yellow[700]!;
      case 'low': return Colors.green;
      default: return Colors.grey;
    }
  }
}

// ==================== STUDENT PROFILES ====================

class _StudentProfilesScreen extends StatefulWidget {
  const _StudentProfilesScreen();

  @override
  State<_StudentProfilesScreen> createState() => _StudentProfilesScreenState();
}

class _StudentProfilesScreenState extends State<_StudentProfilesScreen> {
  List<dynamic> _allStudents = [];
  List<dynamic> _filteredStudents = [];
  bool _isLoading = true;
  String? _token;
  final _searchController = TextEditingController();
  String? _errorMessage;

  static const String baseUrl = 'http://127.0.0.1:5000';

  @override
  void initState() {
    super.initState();
    _loadToken();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    _filterStudents(_searchController.text);
  }

  void _filterStudents(String query) {
    if (query.isEmpty) {
      setState(() {
        _filteredStudents = List.from(_allStudents);
      });
      return;
    }

    final lowerQuery = query.toLowerCase();
    setState(() {
      _filteredStudents = _allStudents.where((student) {
        final firstName = (student['First_Name'] ?? '').toString().toLowerCase();
        final lastName = (student['Last_Name'] ?? '').toString().toLowerCase();
        final email = (student['Email'] ?? '').toString().toLowerCase();
        final aridNo = (student['Student_Arid_No'] ?? '').toString().toLowerCase();

        return firstName.contains(lowerQuery) ||
            lastName.contains(lowerQuery) ||
            email.contains(lowerQuery) ||
            aridNo.contains(lowerQuery);
      }).toList();
    });
  }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _token = prefs.getString('token'));
    _fetchStudents();
  }

  Future<void> _fetchStudents() async {
    if (_token == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/students'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _allStudents = data['students'] ?? [];
          _filteredStudents = List.from(_allStudents);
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

  // ==================== ADD NEW STUDENT (SIMPLIFIED) ====================
  Future<void> _showAddStudentDialog() async {
    final formKey = GlobalKey<FormState>();

    // Only Required Fields - Admin fills basic info only
    final aridController = TextEditingController();
    final firstNameController = TextEditingController();
    final lastNameController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.person_add, color: Colors.indigo),
            SizedBox(width: 8),
            Text('Add New Student'),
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
                  // Required Fields Only - No Academic/Personal sections
                  TextFormField(
                    controller: aridController,
                    decoration: const InputDecoration(
                      labelText: 'Student ARID No *',
                      hintText: 'e.g., 2020-ARID-1234',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.badge),
                    ),
                    validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: firstNameController,
                          decoration: const InputDecoration(
                            labelText: 'First Name *',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person),
                          ),
                          validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: lastNameController,
                          decoration: const InputDecoration(
                            labelText: 'Last Name *',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email *',
                      hintText: 'student@bit.edu.pk',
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
                  const SizedBox(height: 16),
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
                  const SizedBox(height: 20),
                  // Info message for admin
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.blue[700]),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Student will complete their profile (Department, Semester, Personal Info) after first login.',
                            style: TextStyle(
                              color: Colors.blue[700],
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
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
              if (formKey.currentState!.validate()) {
                Navigator.pop(context);
                await _addStudent({
                  'Student_Arid_No': aridController.text,
                  'First_Name': firstNameController.text,
                  'Last_Name': lastNameController.text,
                  'Email': emailController.text,
                  'Password': passwordController.text,
                  // Other fields will be NULL or default - student fills these later
                });
              }
            },
            icon: const Icon(Icons.save),
            label: const Text('Add Student'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo[700]),
          ),
        ],
      ),
    );
  }
  Future<void> _addStudent(Map<String, dynamic> studentData) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/students'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(studentData),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Student added successfully: ${data['student_arid_no']}'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchStudents(); // Refresh the list
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed to add student: ${data['message']}'),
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

  // ==================== EDIT STUDENT ====================
  Future<void> _showEditStudentDialog(Map<String, dynamic> student) async {
    final formKey = GlobalKey<FormState>();

    // Pre-fill controllers with existing data
    final firstNameController = TextEditingController(text: student['First_Name'] ?? '');
    final lastNameController = TextEditingController(text: student['Last_Name'] ?? '');
    final emailController = TextEditingController(text: student['Email'] ?? '');
    final departmentController = TextEditingController(text: student['Department'] ?? '');
    final currentSemesterController = TextEditingController(text: student['Current_Semester']?.toString() ?? '');
    final cgpaController = TextEditingController(text: student['CGPA']?.toString() ?? '');
    final genderController = TextEditingController(text: student['Gender'] ?? '');
    final advisorIdController = TextEditingController(text: student['Advisor_ID']?.toString() ?? '');
    final dobController = TextEditingController(text: student['DOB'] ?? '');
    final familyIncomeController = TextEditingController(text: student['Family_Income'] ?? '');
    final livingArrangementController = TextEditingController(text: student['Living_Arrangement'] ?? '');

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.edit, color: Colors.orange),
            const SizedBox(width: 8),
            Text('Edit Student: ${student['Student_Arid_No']}'),
          ],
        ),
        content: SizedBox(
          width: 600,
          height: 450,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: firstNameController,
                          decoration: const InputDecoration(
                            labelText: 'First Name *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: lastNameController,
                          decoration: const InputDecoration(
                            labelText: 'Last Name *',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value?.isEmpty ?? true) return 'Required';
                      if (!value!.contains('@')) return 'Invalid email';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: departmentController,
                    decoration: const InputDecoration(
                      labelText: 'Department',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: currentSemesterController,
                          decoration: const InputDecoration(
                            labelText: 'Current Semester',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: cgpaController,
                          decoration: const InputDecoration(
                            labelText: 'CGPA',
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: genderController.text.isEmpty ? null : genderController.text,
                    decoration: const InputDecoration(
                      labelText: 'Gender',
                      border: OutlineInputBorder(),
                    ),
                    items: ['Male', 'Female', 'Other']
                        .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                        .toList(),
                    onChanged: (value) => genderController.text = value ?? '',
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: advisorIdController,
                    decoration: const InputDecoration(
                      labelText: 'Advisor ID',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: dobController,
                    decoration: const InputDecoration(
                      labelText: 'Date of Birth',
                      hintText: 'YYYY-MM-DD',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: familyIncomeController,
                    decoration: const InputDecoration(
                      labelText: 'Family Income',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: livingArrangementController,
                    decoration: const InputDecoration(
                      labelText: 'Living Arrangement',
                      border: OutlineInputBorder(),
                    ),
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
              if (formKey.currentState!.validate()) {
                Navigator.pop(context);
                await _updateStudent(student['Student_Arid_No'], {
                  'First_Name': firstNameController.text,
                  'Last_Name': lastNameController.text,
                  'Email': emailController.text,
                  'Department': departmentController.text,
                  'Current_Semester': int.tryParse(currentSemesterController.text),
                  'CGPA': double.tryParse(cgpaController.text),
                  'Gender': genderController.text,
                  'Advisor_ID': int.tryParse(advisorIdController.text),
                  'DOB': dobController.text,
                  'Family_Income': familyIncomeController.text,
                  'Living_Arrangement': livingArrangementController.text,
                });
              }
            },
            icon: const Icon(Icons.save),
            label: const Text('Update Student'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange[700]),
          ),
        ],
      ),
    );
  }

  Future<void> _updateStudent(String aridNo, Map<String, dynamic> studentData) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/admin/students/$aridNo'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(studentData),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✓ Student updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchStudents(); // Refresh the list
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed to update student: ${data['message']}'),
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

  // ==================== DELETE STUDENT ====================
  Future<void> _showDeleteConfirmation(String aridNo, String studentName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            SizedBox(width: 8),
            Text('Confirm Delete'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Are you sure you want to delete this student?'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Student: $studentName', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('ARID: $aridNo', style: TextStyle(color: Colors.red[700])),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'This action cannot be undone. All associated data (assessments, sessions, remedies) will also be deleted.',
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
      await _deleteStudent(aridNo);
    }
  }

  Future<void> _deleteStudent(String aridNo) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/admin/students/$aridNo'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Student $aridNo deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchStudents(); // Refresh the list
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ Failed to delete student: ${data['message']}'),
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

  void _viewStudentProfile(Map<String, dynamic> student) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${student['First_Name']} ${student['Last_Name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildProfileRow('ARID No', student['Student_Arid_No']),
              _buildProfileRow('Email', student['Email']),
              _buildProfileRow('Department', student['Department']),
              _buildProfileRow('Semester', student['Current_Semester']?.toString()),
              _buildProfileRow('CGPA', student['CGPA']?.toString()),
              _buildProfileRow('Gender', student['Gender']),
              _buildProfileRow('DOB', student['DOB']),
              _buildProfileRow('Family Income', student['Family_Income']),
              _buildProfileRow('Living Arrangement', student['Living_Arrangement']),
              _buildProfileRow('Advisor', student['Advisor_Name']),
              _buildProfileRow('Profile Complete', student['Is_Profile_Complete'] == true ? 'Yes' : 'No'),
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

  Widget _buildProfileRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(value ?? 'N/A'),
          ),
        ],
      ),
    );
  }

  void _viewStudentDashboard(String aridNo, String studentName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text('$studentName - Dashboard'),
            backgroundColor: Colors.indigo[900],
            foregroundColor: Colors.white,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: StudentDashboardScreen(
            aridNo: aridNo,
            studentName: studentName,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Student Profiles', style: Theme.of(context).textTheme.headlineSmall),
              Row(
                children: [
                  // ADD NEW STUDENT BUTTON
                  ElevatedButton.icon(
                    onPressed: _showAddStudentDialog,
                    icon: const Icon(Icons.person_add),
                    label: const Text('Add New Student'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 250,
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search students...',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.white,
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            _filterStudents('');
                          },
                        )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _fetchStudents,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),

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

          if (_searchController.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                'Found ${_filteredStudents.length} student(s)',
                style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500),
              ),
            ),

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredStudents.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    _searchController.text.isEmpty
                        ? 'No students found'
                        : 'No students match "${_searchController.text}"',
                    style: TextStyle(color: Colors.grey[600], fontSize: 16),
                  ),
                ],
              ),
            )
                : ListView.builder(
              itemCount: _filteredStudents.length,
              itemBuilder: (context, index) {
                final student = _filteredStudents[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.indigo[100],
                      child: Text(
                        (student['First_Name'] ?? '?')[0].toUpperCase(),
                        style: TextStyle(color: Colors.indigo[900], fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(
                      '${student['First_Name'] ?? ''} ${student['Last_Name'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(student['Email'] ?? ''),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Chip(
                          label: Text(
                            student['Is_Profile_Complete'] == true ? 'Complete' : 'Incomplete',
                            style: const TextStyle(fontSize: 12),
                          ),
                          backgroundColor: student['Is_Profile_Complete'] == true
                              ? Colors.green[100]
                              : Colors.orange[100],
                          side: BorderSide.none,
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.expand_more),
                      ],
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildInfoRow('Student ID', student['Student_Arid_No']),
                            _buildInfoRow('Gender', student['Gender']),
                            _buildInfoRow('Date of Birth', student['DOB']),
                            _buildInfoRow('Family Income', student['Family_Income']),
                            _buildInfoRow('Living Arrangement', student['Living_Arrangement']),
                            _buildInfoRow('Advisor', student['Advisor_Name'] ?? 'Not Assigned'),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                OutlinedButton(
                                  onPressed: () => _viewStudentProfile(student),
                                  child: const Text('View Full Profile'),
                                ),
                                const SizedBox(width: 8),
                                // EDIT BUTTON
                                ElevatedButton.icon(
                                  onPressed: () => _showEditStudentDialog(student),
                                  icon: const Icon(Icons.edit, size: 18),
                                  label: const Text('Edit'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.orange[700],
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                // DELETE BUTTON
                                ElevatedButton.icon(
                                  onPressed: () => _showDeleteConfirmation(
                                    student['Student_Arid_No'],
                                    '${student['First_Name']} ${student['Last_Name']}',
                                  ),
                                  icon: const Icon(Icons.delete, size: 18),
                                  label: const Text('Delete'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red[700],
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _viewStudentDashboard(
                                    student['Student_Arid_No'],
                                    '${student['First_Name']} ${student['Last_Name']}',
                                  ),
                                  icon: const Icon(Icons.dashboard),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo[700]),
                                  label: const Text('View Dashboard'),
                                ),
                                // Inside _StudentProfilesScreenState, in the ExpansionTile children Row:
                                ElevatedButton.icon(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => StudentCardScreen(
                                        studentAridNo: student['Student_Arid_No'],
                                        studentName: '${student['First_Name']} ${student['Last_Name']}',
                                        userRole: 'admin',
                                      ),
                                    ),
                                  ),
                                  icon: const Icon(Icons.credit_card, size: 18),
                                  label: const Text('Student Card'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.deepPurple[700],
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
    );
  }

  Widget _buildInfoRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value ?? 'N/A',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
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

// ==================== ADVISORS COORDINATION SCREEN ====================

class _AdvisorsCoordinationScreen extends StatefulWidget {
  const _AdvisorsCoordinationScreen();

  @override
  State<_AdvisorsCoordinationScreen> createState() => _AdvisorsCoordinationScreenState();
}

class _AdvisorsCoordinationScreenState extends State<_AdvisorsCoordinationScreen> {
  List<dynamic> _advisors = [];
  bool _isLoading = true;
  String? _token;
  String? _errorMessage;

  static const String baseUrl = 'http://127.0.0.1:5000';

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _token = prefs.getString('token'));
    _fetchAdvisors();
  }

  Future<void> _fetchAdvisors() async {
    if (_token == null) return;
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

  void _showCoordinationDialog(Map<String, dynamic> advisor, Map<String, dynamic> student) {
    final notesController = TextEditingController();
    final planController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Coordinate Support'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDialogInfoRow('Advisor', advisor['Full_Name']),
              _buildDialogInfoRow('Student', student['Student_Name']),
              _buildDialogInfoRow('Risk Level', student['Risk_Level'] ?? 'Unknown'),
              const SizedBox(height: 20),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Discussion Notes',
                  border: OutlineInputBorder(),
                  hintText: 'Enter notes about student case...',
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: planController,
                decoration: const InputDecoration(
                  labelText: 'Support Plan',
                  border: OutlineInputBorder(),
                  hintText: 'Enter planned support actions...',
                ),
                maxLines: 3,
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
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Coordination notes saved successfully')),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showMessageAdvisorDialog(Map<String, dynamic> advisor) {
    final messageController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Message ${advisor['Full_Name']}'),
        content: TextField(
          controller: messageController,
          decoration: const InputDecoration(
            labelText: 'Message',
            border: OutlineInputBorder(),
            hintText: 'Type your message...',
          ),
          maxLines: 4,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Message sent to advisor')),
              );
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  void _createReferral(Map<String, dynamic> advisor, Map<String, dynamic> student) {
    final reasonController = TextEditingController();
    String selectedCategory = 'Academic';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create Referral'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDialogInfoRow('Student', student['Student_Name']),
              _buildDialogInfoRow('Advisor', advisor['Full_Name']),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Issue Category',
                  border: OutlineInputBorder(),
                ),
                items: ['Academic', 'Behavioral', 'Emotional', 'Social', 'Other']
                    .map((category) => DropdownMenuItem(
                  value: category,
                  child: Text(category),
                )).toList(),
                onChanged: (value) => selectedCategory = value!,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Referral Reason',
                  border: OutlineInputBorder(),
                  hintText: 'Why is this student being referred?',
                ),
                maxLines: 3,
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
              await _submitReferral(
                advisor['Advisor_ID'],
                student['Student_Arid_No'],
                selectedCategory,
                reasonController.text,
              );
              Navigator.pop(context);
            },
            child: const Text('Create Referral'),
          ),
        ],
      ),
    );
  }

  Future<void> _submitReferral(int advisorId, String studentArid, String category, String reason) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/referral'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'advisor_id': advisorId,
          'student_arid_no': studentArid,
          'issue_category': category,
          'referral_reason': reason,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Referral created successfully')),
        );
        _fetchAdvisors();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to create referral: ${response.statusCode}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }
  Widget _buildDialogInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Advisor Coordination', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    'View advisors and their assigned students for case discussion',
                    style: TextStyle(color: Colors.grey[600], fontSize: 14),
                  ),
                ],
              ),
              ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ManageAdvisorsScreen()),
                ),
                icon: const Icon(Icons.settings),
                label: const Text('Manage Advisors'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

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

          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
              itemCount: _advisors.length,
              itemBuilder: (context, index) {
                final advisor = _advisors[index];
                final students = advisor['assigned_students'] as List<dynamic>? ?? [];
                final referrals = advisor['pending_referrals'] as List<dynamic>? ?? [];

                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  elevation: 3,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    leading: CircleAvatar(
                      backgroundColor: Colors.green[100],
                      radius: 28,
                      child: const Icon(Icons.support_agent, color: Colors.green, size: 28),
                    ),
                    title: Text(
                      advisor['Full_Name'] ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${advisor['Specialization'] ?? 'General Counselor'} • ${students.length} Students',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                        if (referrals.isNotEmpty)
                          Text(
                            '${referrals.length} Pending Referrals',
                            style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold),
                          ),
                      ],
                    ),
                    children: [
                      if (referrals.isNotEmpty) ...[
                        Container(
                          color: Colors.red[50],
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pending Referrals',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.red[900],
                                ),
                              ),
                              const SizedBox(height: 8),
                              ...referrals.map((referral) => ListTile(
                                dense: true,
                                leading: const Icon(Icons.notification_important, color: Colors.red),
                                title: Text(referral['Student_Name'] ?? ''),
                                subtitle: Text('${referral['Issue_Category']} • ${referral['Referral_Date']}'),
                                trailing: Chip(
                                  label: Text(referral['Status']),
                                  backgroundColor: Colors.orange[100],
                                ),
                              )).toList(),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                      ],

                      if (students.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('No students assigned', style: TextStyle(color: Colors.grey)),
                        )
                      else
                        Column(
                          children: students.map<Widget>((student) {
                            return ListTile(
                              dense: true,
                              leading: const Icon(Icons.school, color: Colors.indigo),
                              title: Text(student['Student_Name'] ?? ''),
                              subtitle: Text('Risk: ${student['Risk_Level'] ?? 'Not assessed'}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextButton(
                                    onPressed: () => _showCoordinationDialog(advisor, student),
                                    child: const Text('Coordinate'),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: () => _createReferral(advisor, student),
                                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                                    child: const Text('Refer'),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),

                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _showMessageAdvisorDialog(advisor),
                              icon: const Icon(Icons.message),
                              label: const Text('Message Advisor'),
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo[700]),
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
    );
  }
}

// ==================== ADMIN PROFILE QUESTIONS MANAGEMENT ====================

class _AdminProfileQuestionsScreen extends StatefulWidget {
  const _AdminProfileQuestionsScreen();

  @override
  State<_AdminProfileQuestionsScreen> createState() => _AdminProfileQuestionsScreenState();
}

class _AdminProfileQuestionsScreenState extends State<_AdminProfileQuestionsScreen> {
  List<dynamic> _questions = [];
  bool _isLoading = true;
  String? _token;
  String? _errorMessage;

  static const String baseUrl = 'http://127.0.0.1:5000';

  final List<String> _inputTypes = ['text', 'dropdown', 'radio', 'checkbox', 'number', 'date', 'email', 'tel'];

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _token = prefs.getString('token'));
    _fetchQuestions();
  }

  Future<void> _fetchQuestions() async {
    if (_token == null) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/admin/profile-questions'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _questions = data['questions'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Server error: ${response.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Connection error: $e';
      });
    }
  }

  Future<void> _deleteQuestion(int pqId, String questionText) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Question?'),
          ],
        ),
        content: Text('Are you sure you want to delete "$questionText"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/api/admin/profile-questions/$pqId'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✓ Question deleted'), backgroundColor: Colors.green),
        );
        _fetchQuestions();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✗ ${data['message']}'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _showQuestionDialog({Map<String, dynamic>? existingQuestion}) async {
    final isEdit = existingQuestion != null;
    final formKey = GlobalKey<FormState>();

    final textController = TextEditingController(text: existingQuestion?['question_text'] ?? '');
    final targetController = TextEditingController(text: existingQuestion?['target_column'] ?? '');
    final orderController = TextEditingController(
      text: (existingQuestion?['display_order'] ?? 0).toString(),
    );

    String selectedInputType = (existingQuestion?['input_type']?.toString() ?? 'text').toLowerCase();
    bool isMandatory = existingQuestion?['is_mandatory'] ?? true;

    // FIXED: Safely parse options from backend (handles both List and Map)
    List<String> options = [];
    if (existingQuestion != null && existingQuestion['options'] != null) {
      final rawOptions = existingQuestion['options'];
      if (rawOptions is List) {
        options = rawOptions.map((e) => e.toString()).toList();
      } else if (rawOptions is Map) {
        options = rawOptions.keys.map((e) => e.toString()).toList();
      }
    }

    final optionController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(isEdit ? Icons.edit : Icons.add_circle, color: Colors.indigo),
              const SizedBox(width: 8),
              Text(isEdit ? 'Edit Profile Question' : 'Add Profile Question'),
            ],
          ),
          content: SizedBox(
            width: 600,
            height: 500,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: textController,
                      decoration: const InputDecoration(
                        labelText: 'Question Text *',
                        hintText: 'e.g., What is your monthly family income?',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.question_answer),
                      ),
                      maxLines: 2,
                      validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedInputType,
                            decoration: const InputDecoration(
                              labelText: 'Input Type *',
                              border: OutlineInputBorder(),
                            ),
                            items: _inputTypes.map((type) => DropdownMenuItem(
                              value: type,
                              child: Text(type.toUpperCase()),
                            )).toList(),
                            onChanged: (value) => setDialogState(() => selectedInputType = value!),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: targetController,
                            decoration: const InputDecoration(
                              labelText: 'Target Column *',
                              hintText: 'e.g., Family_Income',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.storage),
                            ),
                            validator: (value) {
                              if (value?.isEmpty ?? true) return 'Required';
                              if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(value!)) {
                                return 'Invalid SQL column name';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: orderController,
                            decoration: const InputDecoration(
                              labelText: 'Display Order',
                              hintText: '0, 1, 2...',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: CheckboxListTile(
                            title: const Text('Mandatory', style: TextStyle(fontWeight: FontWeight.w600)),
                            value: isMandatory,
                            onChanged: (value) => setDialogState(() => isMandatory = value!),
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (['dropdown', 'radio', 'checkbox'].contains(selectedInputType)) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.indigo[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.indigo[200]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.list, color: Colors.indigo[700]),
                                const SizedBox(width: 8),
                                Text(
                                  'Options (${options.length})',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo[900]),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: optionController,
                                    decoration: const InputDecoration(
                                      hintText: 'Add option...',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    onSubmitted: (value) {
                                      if (value.isNotEmpty) {
                                        setDialogState(() {
                                          options.add(value);
                                          optionController.clear();
                                        });
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () {
                                    if (optionController.text.isNotEmpty) {
                                      setDialogState(() {
                                        options.add(optionController.text);
                                        optionController.clear();
                                      });
                                    }
                                  },
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.indigo[700],
                                    foregroundColor: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: options.asMap().entries.map((entry) {
                                return Chip(
                                  label: Text(entry.value),
                                  deleteIcon: const Icon(Icons.close, size: 18),
                                  onDeleted: () => setDialogState(() => options.removeAt(entry.key)),
                                  backgroundColor: Colors.white,
                                  side: BorderSide(color: Colors.indigo[300]!),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber[50],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber[200]!),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.amber[700]),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Target Column must match a column in the Students table. The student\'s answer will be saved to this column.',
                              style: TextStyle(color: Colors.amber[800], fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton.icon(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final body = {
                  'question_text': textController.text,
                  'input_type': selectedInputType,
                  'target_column': targetController.text,
                  'options': ['dropdown', 'radio', 'checkbox'].contains(selectedInputType) ? options : [],
                  'is_mandatory': isMandatory,
                  'display_order': int.tryParse(orderController.text) ?? 0,
                };

                Navigator.pop(context);

                if (isEdit) {
                  await _updateQuestion(existingQuestion!['pq_id'], body);
                } else {
                  await _addQuestion(body);
                }
              },
              icon: Icon(isEdit ? Icons.save : Icons.add),
              label: Text(isEdit ? 'Update' : 'Add Question'),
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

  Future<void> _addQuestion(Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/profile-questions'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ ${data['message']} (ID: ${data['pq_id']})'),
            backgroundColor: Colors.green,
          ),
        );
        _fetchQuestions();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✗ ${data['message']}'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _updateQuestion(int pqId, Map<String, dynamic> body) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/admin/profile-questions/$pqId'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✓ Question updated'), backgroundColor: Colors.green),
        );
        _fetchQuestions();
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✗ ${data['message']}'), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Profile Questions', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    'Manage questions students answer during profile completion',
                    style: TextStyle(color: Colors.grey[600], fontSize: 14),
                  ),
                ],
              ),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _showQuestionDialog(),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Question'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _fetchQuestions,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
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
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _questions.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.quiz_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'No profile questions yet',
                    style: TextStyle(color: Colors.grey[600], fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Click "Add Question" to create your first question',
                    style: TextStyle(color: Colors.grey[500], fontSize: 14),
                  ),
                ],
              ),
            )
                : ListView.builder(
              itemCount: _questions.length,
              itemBuilder: (context, index) {
                final q = _questions[index];
                // FIXED: Safely get options as List
                final dynamic rawOpts = q['options'];
                final List<dynamic> options = rawOpts is List ? rawOpts : [];

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ExpansionTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.indigo[100],
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(color: Colors.indigo[900], fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(
                      q['question_text'] ?? 'Untitled',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Row(
                      children: [
                        Chip(
                          label: Text(q['input_type']?.toUpperCase() ?? 'TEXT'),
                          backgroundColor: Colors.blue[50],
                          side: BorderSide.none,
                          labelStyle: const TextStyle(fontSize: 10),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 8),
                        Chip(
                          label: Text(q['target_column'] ?? 'N/A'),
                          backgroundColor: Colors.green[50],
                          side: BorderSide.none,
                          labelStyle: const TextStyle(fontSize: 10),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                        const SizedBox(width: 8),
                        if (q['is_mandatory'] == true)
                          const Icon(Icons.star, color: Colors.red, size: 16),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.orange),
                          onPressed: () => _showQuestionDialog(existingQuestion: q),
                          tooltip: 'Edit',
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteQuestion(q['pq_id'], q['question_text']),
                          tooltip: 'Delete',
                        ),
                      ],
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildDetailRow('Question', q['question_text']),
                            _buildDetailRow('Input Type', q['input_type']),
                            _buildDetailRow('Target Column', q['target_column']),
                            _buildDetailRow('Display Order', q['display_order']?.toString()),
                            _buildDetailRow('Mandatory', q['is_mandatory'] == true ? 'Yes' : 'No'),
                            if (options.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Options:',
                                style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey[700]),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 8,
                                children: options.map<Widget>((opt) {
                                  return Chip(
                                    label: Text(opt.toString()),
                                    backgroundColor: Colors.indigo[50],
                                    side: BorderSide.none,
                                    labelStyle: const TextStyle(fontSize: 12),
                                  );
                                }).toList(),
                              ),
                            ],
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
    );
  }

  Widget _buildDetailRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
}

// ==================== ADD QUESTION SCREEN ====================

class _AddQuestionScreen extends StatefulWidget {
  const _AddQuestionScreen();

  @override
  State<_AddQuestionScreen> createState() => _AddQuestionScreenState();
}

class _AddQuestionScreenState extends State<_AddQuestionScreen> {
  final _formKey = GlobalKey<FormState>();
  String _questionType = 'Screening';

  final _questionController = TextEditingController();
  final _categoryIdController = TextEditingController();
  final _subCategoryController = TextEditingController();
  final _targetDiseaseController = TextEditingController(text: 'Stress');
  final _weightController = TextEditingController(text: '1.00');
  final _parentQuestionIdController = TextEditingController();
  final _triggerOptionController = TextEditingController(text: 'Often');
  final _questionLevelController = TextEditingController(text: '1');
  final _maxDepthController = TextEditingController(text: '5');

  String _inputType = 'MCQ';
  bool _isCritical = false;
  bool _isLoading = false;
  String? _token;

  final List<String> _inputTypes = ['MCQ', 'Boolean', 'Text', 'Number'];
  final List<String> _targetDiseases = ['Stress', 'Anxiety', 'Depression'];
  final List<String> _triggerOptions = ['Never', 'Rarely', 'Sometimes', 'Often', 'Always'];

  static const String baseUrl = 'http://127.0.0.1:5000';

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _token = prefs.getString('token'));
  }

  Future<void> _submitQuestion() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      Map<String, dynamic> body = {
        'question_type': _questionType,
        'question_text': _questionController.text,
        'input_type': _inputType,
        'target_disease': _targetDiseaseController.text,
        'category_id': int.parse(_categoryIdController.text),
        'question_weight': double.parse(_weightController.text),
        'is_critical': _isCritical ? 1 : 0,
      };

      if (_questionType == 'DeepDive') {
        body.addAll({
          'sub_category_id': _subCategoryController.text,
          'parent_question_id': int.parse(_parentQuestionIdController.text),
          'trigger_option': _triggerOptionController.text,
          'question_level': int.parse(_questionLevelController.text),
          'max_depth': int.parse(_maxDepthController.text),
        });
      }

      final response = await http.post(
        Uri.parse('$baseUrl/api/admin/questions'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        _clearForm();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ ${data['message']} (ID: ${data['question_id']})'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        final data = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✗ ${data['message'] ?? 'Failed to add question'}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _clearForm() {
    _questionController.clear();
    _categoryIdController.clear();
    _subCategoryController.clear();
    _parentQuestionIdController.clear();
    setState(() => _isCritical = false);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add Question to Question_Bank', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 24),

            // Question Type Selector
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Question Type', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'Screening', label: Text('SCREENING'), icon: Icon(Icons.filter_1)),
                        ButtonSegment(value: 'DeepDive', label: Text('DEEP DIVE'), icon: Icon(Icons.filter_2)),
                      ],
                      selected: {_questionType},
                      onSelectionChanged: (Set<String> newSelection) {
                        setState(() => _questionType = newSelection.first);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Question Text
            TextFormField(
              controller: _questionController,
              decoration: InputDecoration(
                labelText: 'Question Text *',
                hintText: 'Enter the complete question...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.white,
              ),
              maxLines: 3,
              validator: (value) => value == null || value.isEmpty ? 'Required' : null,
            ),
            const SizedBox(height: 16),

            // Category ID
            TextFormField(
              controller: _categoryIdController,
              decoration: InputDecoration(
                labelText: 'Category ID * (1-14)',
                hintText: 'e.g., 1 for Academic Pressure',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: TextInputType.number,
              validator: (value) {
                if (value == null || value.isEmpty) return 'Required';
                final id = int.tryParse(value);
                if (id == null || id < 1 || id > 14) return 'Must be between 1-14';
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Input Type & Target Disease
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _inputType,
                    decoration: InputDecoration(
                      labelText: 'Input Type',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    items: _inputTypes.map((type) => DropdownMenuItem(value: type, child: Text(type))).toList(),
                    onChanged: (value) => setState(() => _inputType = value!),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _targetDiseaseController.text,
                    decoration: InputDecoration(
                      labelText: 'Target Disease',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    items: _targetDiseases.map((disease) => DropdownMenuItem(value: disease, child: Text(disease))).toList(),
                    onChanged: (value) => _targetDiseaseController.text = value!,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Question Weight
            TextFormField(
              controller: _weightController,
              decoration: InputDecoration(
                labelText: 'Question Weight',
                hintText: 'e.g., 1.00, 2.00, 5.00',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),

            // Is Critical
            CheckboxListTile(
              title: const Text('Is Critical Question', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Mark if this indicates high-risk mental health concerns'),
              value: _isCritical,
              onChanged: (value) => setState(() => _isCritical = value!),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              tileColor: Colors.white,
            ),
            const SizedBox(height: 20),

            // DEEP DIVE SPECIFIC FIELDS
            if (_questionType == 'DeepDive') ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.indigo[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.indigo[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info, color: Colors.indigo[700]),
                        const SizedBox(width: 8),
                        Text(
                          'Deep Dive Configuration',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.indigo[900], fontSize: 16),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    TextFormField(
                      controller: _subCategoryController,
                      decoration: InputDecoration(
                        labelText: 'Sub-Category ID *',
                        hintText: 'e.g., AC-15, IA-10, FC-11',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      validator: (value) => _questionType == 'DeepDive' && (value == null || value.isEmpty) ? 'Required for DeepDive' : null,
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _parentQuestionIdController,
                      decoration: InputDecoration(
                        labelText: 'Parent Question ID *',
                        hintText: 'ID of screening question that triggers this',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) => _questionType == 'DeepDive' && (value == null || value.isEmpty) ? 'Required for DeepDive' : null,
                    ),
                    const SizedBox(height: 16),

                    DropdownButtonFormField<String>(
                      value: _triggerOptionController.text,
                      decoration: InputDecoration(
                        labelText: 'Trigger Option *',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: _triggerOptions.map((option) => DropdownMenuItem(value: option, child: Text(option))).toList(),
                      onChanged: (value) => _triggerOptionController.text = value!,
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _questionLevelController,
                            decoration: InputDecoration(
                              labelText: 'Question Level',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _maxDepthController,
                            decoration: InputDecoration(
                              labelText: 'Max Depth',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _submitQuestion,
                icon: _isLoading
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.add_circle, size: 28),
                label: Text(
                  _isLoading ? 'Adding Question...' : 'Add $_questionType Question',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo[700],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  @override
  void dispose() {
    _questionController.dispose();
    _categoryIdController.dispose();
    _subCategoryController.dispose();
    _targetDiseaseController.dispose();
    _weightController.dispose();
    _parentQuestionIdController.dispose();
    _triggerOptionController.dispose();
    _questionLevelController.dispose();
    _maxDepthController.dispose();
    super.dispose();
  }
}