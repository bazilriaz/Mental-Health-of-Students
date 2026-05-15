import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'general_category_question_screen.dart';

class CompleteProfileQuestionScreen extends StatefulWidget {
  final Map<String, dynamic> studentData;

  const CompleteProfileQuestionScreen({super.key, required this.studentData});

  @override
  State<CompleteProfileQuestionScreen> createState() => _CompleteProfileQuestionScreenState();
}

class _CompleteProfileQuestionScreenState extends State<CompleteProfileQuestionScreen> {
  List<dynamic> _questions = [];
  Map<String, dynamic> _answers = {};
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  int _currentIndex = 0;

  // Persistent controllers to prevent text jumping
  final Map<String, TextEditingController> _textControllers = {};

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    // Dispose all controllers
    for (var controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    try {
      final response = await http.get(
        Uri.parse('http://localhost:5000/api/profile/questions'),
      );

      final data = json.decode(response.body);

      if (data['success'] == true) {
        setState(() {
          _questions = data['questions'];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = data['message'] ?? 'Failed to load questions';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _submitProfile() async {
    // Check mandatory fields
    final mandatoryQuestions = _questions.where((q) => q['is_mandatory'] == 1).toList();
    for (var q in mandatoryQuestions) {
      if (_answers[q['target_column']] == null || _answers[q['target_column']].toString().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please answer: ${q['text']}')),
        );
        return;
      }
    }

    setState(() => _isSubmitting = true);

    try {
      final response = await http.post(
        Uri.parse('http://localhost:5000/api/profile/submit'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'arid_no': widget.studentData['arid_no'],
          'answers': _answers,
        }),
      );

      final data = json.decode(response.body);

      if (data['success'] == true) {
        // Navigate to General Screening
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => GeneralCategoryQuestionScreen(
              studentData: widget.studentData,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to save')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _saveAnswer(dynamic value) {
    if (_currentIndex < _questions.length) {
      final question = _questions[_currentIndex];
      setState(() {
        _answers[question['target_column']] = value;
      });
    }
  }

  void _nextQuestion() {
    // Check if current question is answered
    final currentQuestion = _questions[_currentIndex];
    if (_answers[currentQuestion['target_column']] == null && currentQuestion['is_mandatory'] == 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please answer this question')),
      );
      return;
    }

    if (_currentIndex < _questions.length - 1) {
      setState(() => _currentIndex++);
    }
  }

  void _previousQuestion() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Your Profile'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(child: Text(_errorMessage!))
          : Column(
        children: [
          LinearProgressIndicator(
            value: (_currentIndex + 1) / _questions.length,
            backgroundColor: Colors.grey.shade300,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.indigo),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Question ${_currentIndex + 1} of ${_questions.length}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _buildQuestionCard(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_currentIndex > 0)
                  ElevatedButton(
                    onPressed: _previousQuestion,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('BACK'),
                  )
                else
                  const SizedBox(width: 80),

                if (_currentIndex < _questions.length - 1)
                  ElevatedButton(
                    onPressed: _nextQuestion,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('NEXT'),
                  )
                else
                  SizedBox(
                    width: 120,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submitProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                          : const Text('SAVE & CONTINUE'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard() {
    final question = _questions[_currentIndex];
    final inputType = question['input_type'];
    final currentValue = _answers[question['target_column']];

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              question['text'],
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (question['is_mandatory'] == 1)
              const Text('* Required', style: TextStyle(color: Colors.red, fontSize: 12)),
            const SizedBox(height: 32),
            Expanded(child: _buildInputWidget(inputType, question, currentValue)),
          ],
        ),
      ),
    );
  }

  Widget _buildInputWidget(String inputType, Map<String, dynamic> question, dynamic currentValue) {
    final options = question['options'] ?? [];
    final targetColumn = question['target_column'].toString();

    switch (inputType) {
      case 'Text':
      // Create persistent controller if not exists
        if (!_textControllers.containsKey(targetColumn)) {
          _textControllers[targetColumn] = TextEditingController(text: currentValue ?? '');
        }

        return TextField(
          controller: _textControllers[targetColumn],
          textAlign: TextAlign.left,              // FIX: Left align text
          textDirection: TextDirection.ltr,       // FIX: Left-to-right direction
          textAlignVertical: TextAlignVertical.center,  // Center vertically
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: 'Enter ${question['target_column']}',
            hintStyle: const TextStyle(color: Colors.grey),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            fillColor: Colors.white,
            filled: true,
            alignLabelWithHint: true,
          ),
          style: const TextStyle(
            fontSize: 16,
            color: Colors.black,
          ),
          onChanged: (value) => _saveAnswer(value),
        );

      case 'Number':
      // Create persistent controller if not exists
        if (!_textControllers.containsKey(targetColumn)) {
          _textControllers[targetColumn] = TextEditingController(text: currentValue?.toString() ?? '');
        }

        return TextField(
          controller: _textControllers[targetColumn],
          textAlign: TextAlign.left,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: 'Enter number',
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          ),
          style: const TextStyle(fontSize: 16, color: Colors.black),
          onChanged: (value) => _saveAnswer(int.tryParse(value) ?? value),
        );

      case 'Date':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ElevatedButton.icon(
              onPressed: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: DateTime.now(),
                  firstDate: DateTime(1950),
                  lastDate: DateTime.now(),
                );
                if (date != null) {
                  _saveAnswer(date.toIso8601String().split('T')[0]);
                  setState(() {});
                }
              },
              icon: const Icon(Icons.calendar_today),
              label: Text(currentValue ?? 'Select Date'),
            ),
            if (currentValue != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Selected: $currentValue', style: const TextStyle(color: Colors.grey)),
              ),
          ],
        );

      case 'Radio':
      case 'Dropdown':
        return ListView.builder(
          shrinkWrap: true,
          itemCount: options.length,
          itemBuilder: (context, index) {
            final option = options[index];
            String displayText;
            dynamic value;

            if (option is Map) {
              displayText = option.keys.first.toString();
              value = option.values.first.toString();
            } else {
              displayText = option.toString();
              value = option.toString();
            }

            final isSelected = currentValue == value;

            return ListTile(
              title: Text(displayText),
              leading: Radio(
                value: value,
                groupValue: currentValue,
                onChanged: (val) {
                  _saveAnswer(val);
                  setState(() {});
                },
              ),
              onTap: () {
                _saveAnswer(value);
                setState(() {});
              },
              tileColor: isSelected ? Colors.indigo.withOpacity(0.1) : null,
            );
          },
        );

      default:
        if (!_textControllers.containsKey(targetColumn)) {
          _textControllers[targetColumn] = TextEditingController(text: currentValue ?? '');
        }

        return TextField(
          controller: _textControllers[targetColumn],
          textAlign: TextAlign.left,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            hintText: 'Enter your answer',
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          ),
          style: const TextStyle(fontSize: 16, color: Colors.black),
          onChanged: (value) => _saveAnswer(value),
        );
    }
  }
}