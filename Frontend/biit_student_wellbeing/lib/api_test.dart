import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class ApiTest extends StatefulWidget {
  const ApiTest({super.key});

  @override
  State<ApiTest> createState() => _ApiTestState();
}

class _ApiTestState extends State<ApiTest> {
  String result = 'Press button to test connection';
  bool loading = false;

  Future<void> testConnection() async {
    setState(() {
      loading = true;
      result = 'Connecting...';
    });

    try {
      // Use localhost for Windows Desktop (NOT 10.0.2.2)
      final response = await http.get(
        Uri.parse('http://localhost:5000/api/test'),
      );

      // Debug: Show raw response
      print('Status: ${response.statusCode}');
      print('Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        // SAFER: Check if student exists
        if (data['status'] == 'success' && data['student'] != null) {
          setState(() {
            result = '✅ SUCCESS!\n\nStudent: ${data['student']['name']}\nEmail: ${data['student']['email']}';
          });
        } else {
          setState(() {
            result = '⚠️ Connected but:\n${data['message']}\n\nRaw: ${response.body}';
          });
        }
      } else {
        setState(() {
          result = '❌ Server error: ${response.statusCode}\n${response.body}';
        });
      }
    } catch (e) {
      setState(() {
        result = '❌ Error: $e';
      });
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Connection Test')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(
                onPressed: loading ? null : testConnection,
                child: loading
                    ? const CircularProgressIndicator()
                    : const Text('TEST CONNECTION'),
              ),
              const SizedBox(height: 30),
              Text(
                result,
                style: const TextStyle(fontSize: 16),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}