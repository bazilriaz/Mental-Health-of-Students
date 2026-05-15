import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'results_screen.dart';

class GeneralCategoryQuestionScreen extends StatefulWidget {
  final Map<String, dynamic> studentData;

  const GeneralCategoryQuestionScreen({super.key, required this.studentData});

  @override
  State<GeneralCategoryQuestionScreen> createState() => _GeneralCategoryQuestionScreenState();
}

class _GeneralCategoryQuestionScreenState extends State<GeneralCategoryQuestionScreen> {
  List<dynamic> _questions = [];
  Map<int, int> _answers = {};
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;
  int _currentIndex = 0;
  int _totalQuestions = 0;

  final List<Map<String, dynamic>> _frequencyOptions = [
    {
      'label': 'Never',
      'value': 0,
      'displayRange': '0',
      'color': Colors.green,
      'icon': Icons.block,
    },
    {
      'label': 'Rarely',
      'value': 1,
      'displayRange': '1',
      'color': Colors.lightGreen,
      'icon': Icons.sentiment_satisfied,
    },
    {
      'label': 'Sometimes',
      'value': 2,
      'displayRange': '2',
      'color': Colors.orange,
      'icon': Icons.sentiment_neutral,
    },
    {
      'label': 'Often',
      'value': 3,
      'displayRange': '3',
      'color': Colors.deepOrange,
      'icon': Icons.sentiment_dissatisfied,
    },
    {
      'label': 'Always',
      'value': 4,
      'displayRange': '4',
      'color': Colors.red,
      'icon': Icons.warning,
    },
  ];

  String get safeAridNo {
    final arid = widget.studentData['aridNo'] ?? widget.studentData['arid_no'];
    return (arid != null && arid.toString().isNotEmpty && arid.toString() != 'null')
        ? arid.toString()
        : 'Unknown';
  }

  String get safeStudentName {
    final name = widget.studentData['studentName'] ?? widget.studentData['student_name'];
    if (name != null && name.toString().isNotEmpty && name.toString() != 'null') {
      return name.toString();
    }
    final firstName = widget.studentData['first_name']?.toString() ?? '';
    final lastName = widget.studentData['last_name']?.toString() ?? '';
    final fullName = '$firstName $lastName'.trim();
    return fullName.isNotEmpty ? fullName : 'Student';
  }

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await http.get(
          Uri.parse('http://127.0.0.1:5000/api/questions/general')
      ).timeout(const Duration(seconds: 10));

      if (response.body.trim().startsWith('<')) {
        throw Exception('Server returned HTML instead of JSON. Is Flask running?');
      }

      final data = json.decode(response.body);

      if (data['success'] == true) {
        setState(() {
          _questions = data['questions'];
          _totalQuestions = data['count'] ?? _questions.length;
          _isLoading = false;
        });
        print('Loaded $_totalQuestions questions dynamically');
      } else {
        setState(() {
          _errorMessage = data['message'] ?? 'Failed to load questions';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e\n\nPlease check:\n1. Is Flask server running?\n2. Is your internet working?';
        _isLoading = false;
      });
    }
  }

  Future<void> _submitAndGetResults() async {
    if (_answers.length < _totalQuestions) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please answer all $_totalQuestions questions')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final formattedAnswers = _answers.entries.map((entry) => {
        'question_id': entry.key,
        'response_value': entry.value,
      }).toList();

      final response = await http.post(
        Uri.parse('http://localhost:5000/api/submit-screening'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'arid_no': safeAridNo,
          'answers': formattedAnswers,
        }),
      ).timeout(const Duration(seconds: 15));

      final data = json.decode(response.body);

      if (data['success'] == true) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ResultsScreen(
              studentData: widget.studentData,
              diagnosisData: data,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Assessment failed')),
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

  // ✅ CHANGED: Removed auto-advance, now only saves the answer
  void _answerQuestion(Map<String, dynamic> option) {
    if (_currentIndex < _questions.length) {
      setState(() {
        _answers[_questions[_currentIndex]['id']] = option['value'] as int;
        // REMOVED: No longer auto-advances here
      });
    }
  }

  // ✅ NEW: Separate method to go to next question
  void _goNext() {
    if (_currentIndex < _questions.length - 1) {
      setState(() => _currentIndex++);
    }
  }

  void _goBack() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
    }
  }

  Map<String, dynamic>? _getOptionByValue(int value) {
    return _frequencyOptions.firstWhere(
          (opt) => opt['value'] == value,
      orElse: () => _frequencyOptions[2],
    );
  }

  // ✅ NEW: Helper to check if current question is answered
  bool get _isCurrentQuestionAnswered {
    if (_currentIndex >= _questions.length) return false;
    return _answers.containsKey(_questions[_currentIndex]['id']);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('General Screening'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? _buildErrorWidget()
          : Column(
        children: [
          LinearProgressIndicator(
            value: _totalQuestions > 0 ? _answers.length / _totalQuestions : 0,
            backgroundColor: Colors.grey.shade300,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.indigo),
            minHeight: 8,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Question ${_currentIndex + 1} of $_totalQuestions',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Text(
                  '${_answers.length}/$_totalQuestions answered',
                  style: TextStyle(
                    fontSize: 14,
                    color: _answers.length == _totalQuestions ? Colors.green : Colors.grey,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: _currentIndex < _questions.length
                  ? _buildQuestionCard()
                  : _buildCompletionCard(),
            ),
          ),
          _buildNavigationButtons(),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: _loadQuestions, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }

  // ✅ CHANGED: Updated navigation buttons to include NEXT button
  Widget _buildNavigationButtons() {
    // Check if all questions are completed
    final bool allCompleted = _answers.length == _totalQuestions;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          // BACK button (shown if not on first question)
          if (_currentIndex > 0)
            Expanded(
              child: ElevatedButton(
                onPressed: _goBack,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: const Text('BACK'),
              ),
            ),

          if (_currentIndex > 0) const SizedBox(width: 10),

          // ✅ NEW: NEXT button (shown if current question is answered AND not on last question AND not all completed)
          if (_isCurrentQuestionAnswered && _currentIndex < _questions.length - 1 && !allCompleted) ...[
            Expanded(
              child: ElevatedButton(
                onPressed: _goNext,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                ),
                child: const Text('NEXT'),
              ),
            ),
            const SizedBox(width: 10),
          ],

          // GET RESULTS button (shown if all questions answered)
          if (allCompleted)
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitAndGetResults,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('GET RESULTS', style: TextStyle(fontSize: 16)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard() {
    final question = _questions[_currentIndex];
    final currentAnswerValue = _answers[question['id']];
    final selectedOption = currentAnswerValue != null ? _getOptionByValue(currentAnswerValue) : null;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Chip(
              label: Text(
                question['category'] ?? 'General',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              backgroundColor: Colors.indigo,
            ),
            const SizedBox(height: 20),
            Text(
              question['text'],
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),
            _buildHorizontalAnswerButtons(question, selectedOption),
            if (selectedOption != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: (selectedOption['color'] as Color).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: selectedOption['color'] as Color),
                ),
                child: Text(
                  'Selected: ${selectedOption['label']}',
                  style: TextStyle(
                    color: selectedOption['color'] as Color,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHorizontalAnswerButtons(Map<String, dynamic> question, Map<String, dynamic>? selectedOption) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: _frequencyOptions.map((option) {
        final isSelected = selectedOption != null && selectedOption['value'] == option['value'];
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: () => _answerQuestion(option),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                decoration: BoxDecoration(
                  color: isSelected ? (option['color'] as Color).withOpacity(0.2) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? option['color'] as Color : Colors.grey.shade300,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: isSelected ? option['color'] as Color : (option['color'] as Color).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        option['icon'] as IconData,
                        color: isSelected ? Colors.white : option['color'] as Color,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      option['label'] as String,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                        color: isSelected ? option['color'] as Color : Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      option['displayRange'] as String,
                      style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCompletionCard() {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, size: 80, color: Colors.green),
            const SizedBox(height: 24),
            const Text(
              'All Questions Completed!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'Click "GET RESULTS" to see your analysis.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            Text(
              'Answered: ${_answers.length}/$_totalQuestions',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
            ),
          ],
        ),
      ),
    );
  }
}