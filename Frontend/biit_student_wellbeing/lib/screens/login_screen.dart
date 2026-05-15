import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'CompleteProfileQuestionScreen.dart';
import 'general_category_question_screen.dart';
import 'student_dashboard_screen.dart';
import 'otp_screen.dart';
import 'advisor_dashboard_screen.dart';
import 'ProfessionalDashboardScreen.dart';
import 'admin_dashboard_screen.dart';
import 'signup_screen.dart';  // adjust path as needed
import 'monitor_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Current login mode - 4 OPTIONS
  String _loginMode = 'student'; // 'student', 'advisor', 'professional', 'admin'

  // Controllers
  final _aridController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();

  bool _isLoading = false;
  String? _errorMessage;
  bool _obscurePassword = true;

  final String apiBaseUrl = 'http://127.0.0.1:5000'; // Android Emulator localhost

  // Route to appropriate login method
  Future<void> _login() async {
    switch (_loginMode) {
      case 'student':
        await _studentLogin();
        break;
      case 'advisor':
        await _advisorLogin();
        break;
      case 'professional':
        await _professionalLogin();
        break;
      case 'admin':
        await _adminLogin();
        break;
      case 'monitor':
        await _monitorLogin();
        break;
    }
  }

  // ==================== STUDENT LOGIN ====================
  Future<void> _studentLogin() async {
    if (_aridController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter ARID No and Password');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/login'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'arid_no': _aridController.text.trim(),
          'password': _passwordController.text,
        }),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Welcome ${data['student']['first_name']}!'))
          );

          final studentData = Map<String, dynamic>.from(data['student']);
          final normalizedStudentData = <String, dynamic>{
            ...studentData,
            'arid_no': studentData['arid_no']?.toString() ?? '',
            'student_name': '${studentData['first_name']?.toString() ?? ''} ${studentData['last_name']?.toString() ?? ''}'.trim(),
          };

          final String redirectTo = data['redirect_to']?.toString() ?? 'screening';
          final bool hasCompletedAssessment = data['has_completed_assessment'] ?? false;

          if (data['require_otp'] == true) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => OtpScreen(
                  aridNo: normalizedStudentData['arid_no']!,
                  studentData: normalizedStudentData,
                  redirectTo: redirectTo,
                  hasCompletedAssessment: hasCompletedAssessment,
                  lastSession: data['last_session'] ?? 0,
                ),
              ),
            );
            return;
          }

          _handlePostLoginRedirect(normalizedStudentData, redirectTo, hasCompletedAssessment);
        }
      } else {
        setState(() => _errorMessage = data['message'] ?? 'Login failed');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Connection error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ==================== ADVISOR LOGIN ====================
  Future<void> _advisorLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter Email and Password');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/advisor/login'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
        }),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Welcome ${data['advisor']['full_name']}!'))
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => AdvisorDashboardScreen(
                advisorId: data['advisor']['advisor_id'].toString(),
                advisorName: data['advisor']['full_name'],
                department: data['advisor']['department'],
                expertise: data['advisor']['expertise'],
                officeLocation: data['advisor']['office_location'],
                availability: data['advisor']['availability'],
              ),
            ),
          );
        }
      } else {
        setState(() => _errorMessage = data['message'] ?? 'Login failed');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Connection error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ==================== PROFESSIONAL LOGIN ====================
  Future<void> _professionalLogin() async {
    if (_emailController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter your professional email');
      return;
    }

    final pin = await _showPinInputDialog();
    if (pin == null || pin.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/professional/login'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': _emailController.text.trim(),
          'pin': pin,
        }),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Welcome Dr. ${data['professional']['full_name']}!'),
                backgroundColor: Colors.purple,
              )
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => ProfessionalDashboardScreen(
                professionalId: data['professional']['professional_id'],
                professionalName: data['professional']['full_name'],
                designation: data['professional']['designation'],
                email: data['professional']['email'],
              ),
            ),
          );
        }
      } else {
        setState(() => _errorMessage = data['message'] ?? 'Login failed');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Connection error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ==================== ADMIN LOGIN (FIXED) ====================
  Future<void> _adminLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter Admin Username and Password');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/admin/login'),  // ✅ FIXED: Was /api/login
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'username': _emailController.text.trim(),
          'password': _passwordController.text,
        }),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        // Verify it's actually an admin
        final role = data['user']['role'];
        if (role != 'admin' && role != 'super_admin') {
          setState(() {
            _errorMessage = 'Access denied. Admin credentials required.';
            _isLoading = false;
          });
          return;
        }

        // Save token and user data
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', data['token']);
        await prefs.setString('user', jsonEncode(data['user']));
        await prefs.setString('role', data['user']['role']);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Welcome Admin ${data['user']['first_name']}!'),
              backgroundColor: Colors.red,
            ),
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => const AdminDashboardScreen(),
            ),
          );
        }
      } else {
        setState(() => _errorMessage = data['message'] ?? 'Invalid admin credentials');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Connection error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

// ==================== MONITOR LOGIN ====================
  Future<void> _monitorLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter Monitor Email and Password');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/monitor/login'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
        }),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', data['token']);
        await prefs.setString('role', 'monitor');
        await prefs.setString('monitor_data', jsonEncode(data['monitor']));

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Welcome Monitor ${data['monitor']['full_name']}!'),
              backgroundColor: Colors.orange,
            ),
          );

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => MonitorDashboardScreen(
                monitorId: data['monitor']['monitor_id'].toString(),
                monitorName: data['monitor']['full_name'],
                department: data['monitor']['department'],
                email: data['monitor']['email'],
                contactNo: data['monitor']['contact_no'],
                officeLocation: data['monitor']['office_location'],
              ),
            ),
          );
        }
      } else {
        setState(() => _errorMessage = data['message'] ?? 'Login failed');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Connection error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<String?> _showPinInputDialog() async {
    final pinController = TextEditingController();
    bool isRequestingPin = false;

    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.psychology, color: Colors.purple),
              const SizedBox(width: 8),
              const Text('Professional Login'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Email: ${_emailController.text}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Enter 6-digit PIN',
                  hintText: 'Check your email',
                  prefixIcon: Icon(Icons.lock),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: isRequestingPin
                    ? null
                    : () async {
                  setDialogState(() => isRequestingPin = true);
                  await _requestProfessionalPin();
                  setDialogState(() => isRequestingPin = false);
                },
                icon: isRequestingPin
                    ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2)
                )
                    : const Icon(Icons.send),
                label: Text(isRequestingPin ? 'Sending...' : 'Request PIN'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
              onPressed: () {
                if (pinController.text.length == 6) {
                  Navigator.pop(context, pinController.text);
                }
              },
              child: const Text('Login'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _requestProfessionalPin() async {
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/api/professional/request-pin'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': _emailController.text.trim()}),
      );

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PIN sent! (Demo PIN: ${data['demo_pin']})'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 5),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(data['message'] ?? 'Failed to send PIN'),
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

  void _handlePostLoginRedirect(
      Map<String, dynamic> studentData,
      String redirectTo,
      bool hasCompletedAssessment, {
        int lastSession = 0,
      }) {
    final isProfileComplete = studentData['is_profile_complete'] ?? false;

    if (!isProfileComplete) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => CompleteProfileQuestionScreen(studentData: studentData),
        ),
      );
      return;
    }

    if (redirectTo == 'dashboard' && hasCompletedAssessment) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => StudentDashboardScreen(
            aridNo: studentData['arid_no'],
            studentName: studentData['student_name'],
          ),
        ),
      );
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => GeneralCategoryQuestionScreen(studentData: studentData),
        ),
      );
    }
  }

  // Cycle through login modes: student → advisor → professional → admin → student
// Update _toggleLoginMode():
  void _toggleLoginMode() {
    setState(() {
      switch (_loginMode) {
        case 'student':
          _loginMode = 'advisor';
          break;
        case 'advisor':
          _loginMode = 'professional';
          break;
        case 'professional':
          _loginMode = 'admin';
          break;
        case 'admin':
          _loginMode = 'monitor';
          break;
        // case 'monitor':
        //   _loginMode = 'student';
        //   break;
      }
      _errorMessage = null;
      _aridController.clear();
      _passwordController.clear();
      _emailController.clear();
    });
  }

  // Get display text for current mode
  String _getToggleText() {
    switch (_loginMode) {
      case 'advisor':
        return 'Login as Advisor';
      case 'professional':
        return 'Login as Professional';
      case 'admin':
        return 'Login as Admin';
      case 'monitor':
        return 'Login as Monitor';
      default:
        return 'Login as Student';
    }
  }

  // Get next mode text for toggle
// Update _getNextModeText():
  String _getNextModeText() {
    switch (_loginMode) {
      case 'student':
        return 'Switch to Advisor →';
      case 'advisor':
        return 'Switch to Professional →';
      case 'professional':
        return 'Switch to Admin →';
      case 'admin':
        return 'Switch to Student →';
      // case 'monitor':
      //   return 'Switch to Student →';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 40),

                // Logo
                Image.asset('assets/images/logo.png', height: 100),
                const SizedBox(height: 16),

                // Title
                Text(
                  'Sign in',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 40),

                // TOGGLE SWITCH
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _getToggleText(),
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    Switch(
                      value: _loginMode != 'student',
                      onChanged: (value) => _toggleLoginMode(),
                      activeColor: _getActiveColor(),
                      activeTrackColor: _getActiveColor().withOpacity(0.5),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Mode indicator chips - 4 OPTIONS
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildModeChip('Student', 'student', Colors.indigo),
                    _buildModeChip('Advisor', 'advisor', Colors.teal),
                    _buildModeChip('Professional', 'professional', Colors.purple),
                    _buildModeChip('Admin', 'admin', Colors.red),
                    // _buildModeChip('Monitor', 'monitor', Colors.orange),
                  ],
                ),

                // DYNAMIC INPUT FIELDS based on mode
                if (_loginMode == 'student') ...[
                  // Student: AR-ID field
                  TextField(
                    controller: _aridController,
                    decoration: InputDecoration(
                      labelText: 'Student AR-ID',
                      hintText: 'e.g., 2022-Arid_3965',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.indigo),
                      ),
                    ),
                    textCapitalization: TextCapitalization.characters,
                  ),
                  const SizedBox(height: 16),

                  // Password field
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.indigo),
                      ),
                    ),
                  ),
                ] else if (_loginMode == 'advisor') ...[
                  // Advisor: Email field
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Advisor Email',
                      hintText: 'e.g., advisor@university.edu.pk',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.teal),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Password field
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.teal),
                      ),
                    ),
                  ),
                ] else if (_loginMode == 'professional') ...[
                  // Professional: Email field only (PIN in next step)
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Professional Email',
                      hintText: 'e.g., doctor@clinic.com',
                      prefixIcon: const Icon(Icons.psychology),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.purple),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Info box for professional
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.purple.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline, color: Colors.purple.shade700, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'You will receive a 6-digit PIN via email to complete login',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.purple.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (_loginMode == 'admin') ...[
                  // ADMIN: Username field
                  TextField(
                    controller: _emailController,
                    decoration: InputDecoration(
                      labelText: 'Admin Username',
                      hintText: 'e.g., admin',
                      prefixIcon: const Icon(Icons.admin_panel_settings),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Admin Password field
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: InputDecoration(
                      labelText: 'Admin Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(color: Colors.grey.shade400),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Info box for admin
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.security, color: Colors.red.shade700, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Restricted access. Admin credentials required.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                ] else if (_loginMode == 'monitor') ...[
            // Monitor: Email field
            TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Monitor Email',
              hintText: 'e.g., monitor@university.edu.pk',
              prefixIcon: const Icon(Icons.monitor),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade400),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: Colors.orange),
              ),
            ),
          ),
            const SizedBox(height: 16),

            // Monitor: Password field
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey.shade400),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Colors.orange),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Info box for monitor
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange.shade700,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Monitor can add, update, and delete student records',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ],   // ← T

                const SizedBox(height: 16),

                // Remember me checkbox (only for student/advisor/admin)
                if (_loginMode != 'professional')
                  Row(
                    children: [
                      Checkbox(
                        value: false,
                        onChanged: (value) {},
                      ),
                      const Text('Remember me'),
                    ],
                  ),

                const SizedBox(height: 24),

                // Error Message
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Sign in Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _getActiveColor(),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                        : Text(
                      'Sign in',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),
                // ========== SIGNUP BUTTON (Student mode only) ==========
                if (_loginMode == 'student')
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SignupScreen(),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.indigo,
                        side: const BorderSide(color: Colors.indigo),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        'Create Account',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 24),

                // Toggle hint text
                TextButton(
                  onPressed: _toggleLoginMode,
                  child: Text(
                    _getNextModeText(),
                    style: TextStyle(
                      color: _getActiveColor(),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Build mode selection chip
  Widget _buildModeChip(String label, String mode, Color color) {
    final isSelected = _loginMode == mode;

    return GestureDetector(
      onTap: () {
        setState(() {
          _loginMode = mode;
          _errorMessage = null;
          _aridController.clear();
          _passwordController.clear();
          _emailController.clear();
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade400,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey.shade700,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  // Get active color based on current mode

// Update _getActiveColor():
  Color _getActiveColor() {
    switch (_loginMode) {
      case 'advisor':
        return Colors.teal;
      case 'professional':
        return Colors.purple;
      case 'admin':
        return Colors.red;
      case 'monitor':
        return Colors.orange;
      default:
        return Colors.indigo;
    }
  }


  @override
  void dispose() {
    _aridController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    super.dispose();
  }
}