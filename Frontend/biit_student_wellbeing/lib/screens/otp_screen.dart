import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'CompleteProfileQuestionScreen.dart';
import 'general_category_question_screen.dart';
import 'student_dashboard_screen.dart'; // SESSION: Import dashboard

class OtpScreen extends StatefulWidget {
  final String aridNo;
  final Map<String, dynamic> studentData;
  // SESSION: Add redirect parameters
  final String? redirectTo;
  final bool? hasCompletedAssessment;
  final int? lastSession;

  const OtpScreen({
    required this.aridNo,
    required this.studentData,
    this.redirectTo,
    this.hasCompletedAssessment,
    this.lastSession,
    super.key,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otpController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  Future<void> _verifyOtp() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final response = await http.post(
        Uri.parse('http://localhost:5000/api/verify-otp'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'arid_no': widget.aridNo,
          'otp': _otpController.text.trim(),
        }),
      );

      final data = json.decode(response.body);

      if (data['success'] == true) {
        // SESSION: Use passed redirect info or default to screening
        final String redirectTo = widget.redirectTo ?? 'screening';
        final bool hasCompletedAssessment = widget.hasCompletedAssessment ?? false;

        print('OTP verified: redirectTo=$redirectTo, hasCompleted=$hasCompletedAssessment');

        _handlePostOtpRedirect(redirectTo, hasCompletedAssessment);
      } else {
        setState(() => _error = data['message']);
      }
    } catch (e) {
      setState(() => _error = 'Connection error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // SESSION: Handle redirect after OTP verification
  void _handlePostOtpRedirect(String redirectTo, bool hasCompletedAssessment) {
    final studentData = widget.studentData;
    final isProfileComplete = studentData['is_profile_complete'] ?? false;

    // Normalize student data
    final normalizedStudentData = <String, dynamic>{
      ...studentData,
      'arid_no': studentData['arid_no']?.toString() ?? widget.aridNo,
      'student_name': '${studentData['first_name']?.toString() ?? ''} ${studentData['last_name']?.toString() ?? ''}'.trim(),
    };

    if (!isProfileComplete) {
      // Profile incomplete - always go to Complete Profile first
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => CompleteProfileQuestionScreen(
            studentData: normalizedStudentData,
          ),
        ),
      );
      return;
    }

    // Profile is complete - check where to go
    if (redirectTo == 'dashboard' && hasCompletedAssessment) {
      // SESSION: Student has completed assessment before - go to Dashboard
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => StudentDashboardScreen(
            aridNo: normalizedStudentData['arid_no'],
            studentName: normalizedStudentData['student_name'],
          ),
        ),
      );
    } else {
      // First time or incomplete - go to Screening
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => GeneralCategoryQuestionScreen(
            studentData: normalizedStudentData,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enter OTP')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              controller: _otpController,
              decoration: const InputDecoration(labelText: 'OTP'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 20),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _verifyOtp,
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Verify OTP', style: TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }
}