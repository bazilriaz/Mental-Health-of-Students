import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'Final_Results_Screen.dart';

class DeepDiveQuestionScreen extends StatefulWidget {
  final Map<String, dynamic> studentData;
  final Map<String, dynamic> screeningResult;

  const DeepDiveQuestionScreen({
    super.key,
    required this.studentData,
    required this.screeningResult,
  });

  @override
  State<DeepDiveQuestionScreen> createState() => _DeepDiveQuestionScreenState();
}

class _DeepDiveQuestionScreenState extends State<DeepDiveQuestionScreen> {
  // DYNAMIC STATE
  Map<String, dynamic>? _currentQuestion;
  String? _currentSubCategory;
  int? _currentCategoryId;
  List<String> _completedSubCategories = [];
  List<int> _completedCategories = [];
  List<String> _targetedReasons = [];
  List<int> _askedQuestionIds = [];
  List<Map<String, dynamic>> _allAnswers = [];

  // DYNAMIC: Option configuration from backend
  Map<String, dynamic> _optionConfig = {};
  List<Map<String, dynamic>> _dynamicOptions = [];

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isProcessingNext = false;
  String? _errorMessage;

  int _questionsAnswered = 0;
  int _totalCategories = 0;
  int _completedCategoriesCount = 0;

  // ✅ NEW: Track selected answer for current question
  Map<String, dynamic>? _selectedOption;

  // Category mappings
  final Map<String, String> _categoryMapping = {
    'AC': 'Academic Pressure',
    'IA': 'Institutional Stress',
    'FC': 'Financial Stress',
    'FD': 'Family Dynamics',
    'CT': 'Commute/Transport',
    'RE': 'Residence',
    'SC': 'Social Challenges',
    'SP': 'Self-Perception',
    'PH': 'Physical Health',
    'SH': 'Safety/Harassment',
    'AD': 'Addictions',
    'CF': 'Career Future',
    'SE': 'Spiritual/Existential',
  };

  final Map<int, String> _categoryIdToPrefix = {
    1: 'AC', 2: 'IA', 3: 'FC', 4: 'SP', 5: 'SC',
    6: 'CT', 7: 'RE', 8: 'FD', 9: 'CF', 10: 'PH',
    11: 'SE', 12: 'AD', 13: 'SH',
  };

  String get safeAridNo {
    final arid = widget.studentData['arid_no'] ?? widget.studentData['aridNo'];
    if (arid == null || arid.toString().isEmpty || arid.toString() == 'null') {
      return 'Unknown';
    }
    return arid.toString();
  }

  String get safeStudentName {
    final name = widget.studentData['student_name'] ?? widget.studentData['studentName'];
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
    _startAdaptiveDeepDive();
  }

  // ============================================================================
  // DYNAMIC: Build options from backend configuration
  // ============================================================================
  void _buildDynamicOptions(Map<String, dynamic> config) {
    final List<dynamic> values = config['values'] ?? [0, 1, 2, 3, 4];
    final List<dynamic> labels = config['labels'] ?? ['Never', 'Rarely', 'Sometimes', 'Often', 'Always'];
    final int threshold = config['continue_threshold'] ?? 2;

    final List<Color> colors = [
      Colors.green,
      Colors.lightGreen,
      Colors.orange,
      Colors.deepOrange,
      Colors.red,
      Colors.purple,
      Colors.blue,
    ];

    final List<IconData> icons = [
      Icons.block,
      Icons.sentiment_satisfied,
      Icons.sentiment_neutral,
      Icons.sentiment_dissatisfied,
      Icons.warning,
      Icons.error,
      Icons.help,
    ];

    _dynamicOptions = [];
    for (int i = 0; i < values.length && i < labels.length; i++) {
      final int val = values[i] is int ? values[i] : int.parse(values[i].toString());
      final String label = labels[i].toString();
      final bool shouldContinue = val >= threshold;

      _dynamicOptions.add({
        'label': label,
        'value': val,
        'displayRange': val.toString(),
        'color': colors[i % colors.length],
        'icon': icons[i % icons.length],
        'threshold': shouldContinue ? 'continue' : 'skip',
        'isContinue': shouldContinue,
      });
    }

    print('[DYNAMIC] Built ${_dynamicOptions.length} options from config: $config');
  }

  // ============================================================================
  // START DEEP DIVE
  // ============================================================================
  Future<void> _startAdaptiveDeepDive() async {
    setState(() => _isLoading = true);

    try {
      final arid = safeAridNo;
      print('Starting DYNAMIC DeepDive for: $arid');

      final response = await http.get(
        Uri.parse('http://127.0.0.1:5000/api/questions/deepdive/$arid'),
      ).timeout(const Duration(seconds: 15));

      final data = json.decode(response.body);

      if (!mounted) return;

      if (data['success'] == true) {
        final firstQuestion = data['first_question'] as Map<String, dynamic>?;
        final initialAskedIds = List<int>.from(data['asked_question_ids'] ?? []);

        final optionConfig = data['option_config'] as Map<String, dynamic>? ?? {};
        _buildDynamicOptions(optionConfig);

        setState(() {
          _currentQuestion = firstQuestion;
          _currentSubCategory = data['current_sub_category'];
          _currentCategoryId = data['current_category_id'];
          _targetedReasons = List<String>.from(data['based_on_reasons'] ?? []);
          _totalCategories = data['total_categories'] ?? 0;
          _completedSubCategories = [];
          _completedCategories = [];
          _askedQuestionIds = initialAskedIds;
          _questionsAnswered = 0;
          _completedCategoriesCount = 0;
          _optionConfig = optionConfig;
          _selectedOption = null; // ✅ Reset selected option
          _isLoading = false;
        });

        print('[DYNAMIC] Started with config: $_optionConfig');
      } else {
        setState(() {
          _errorMessage = data['message'] ?? 'Failed to start deep dive';
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error starting assessment: $e';
        _isLoading = false;
      });
    }
  }

  // ============================================================================
  // ✅ CHANGED: Select option (no auto-submit)
  // ============================================================================
  void _selectOption(Map<String, dynamic> option) {
    setState(() {
      _selectedOption = option;
    });
  }

  // ============================================================================
  // ✅ NEW: Submit answer and get next question (called by NEXT button)
  // ============================================================================
  Future<void> _submitAnswerAndGetNext() async {
    if (_currentQuestion == null || _selectedOption == null || _isProcessingNext) return;

    setState(() => _isProcessingNext = true);

    try {
      final questionId = _currentQuestion!['id'] as int;
      final weight = (_currentQuestion!['weight'] as num?)?.toDouble() ?? 1.0;
      final score = _selectedOption!['value'] as int;
      final responseLabel = _selectedOption!['label'] as String;

      final answer = {
        'question_id': questionId,
        'response_value': score,
        'weight': weight,
        'response_label': responseLabel,
      };

      _allAnswers.add(answer);
      _questionsAnswered++;

      print('[DYNAMIC] Submitted: $responseLabel (value: $score)');

      final requestBody = {
        'arid_no': safeAridNo,
        'previous_answer': {
          'question_id': questionId,
          'response_value': responseLabel,
          'score': score,
        },
        'current_category_id': _currentCategoryId,
        'current_sub_category': _currentSubCategory,
        'completed_sub_categories': _completedSubCategories,
        'completed_categories': _completedCategories,
        'screening_reasons': _targetedReasons,
        'asked_question_ids': _askedQuestionIds,
      };

      final response = await http.post(
        Uri.parse('http://127.0.0.1:5000/api/questions/next'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      ).timeout(const Duration(seconds: 10));

      final data = json.decode(response.body);

      if (!mounted) return;

      if (data['success'] == true) {
        final action = data['action'] as String;

        setState(() {
          if (data['asked_question_ids'] != null) {
            _askedQuestionIds = List<int>.from(data['asked_question_ids']);
          }
          if (data['completed_sub_categories'] != null) {
            _completedSubCategories = List<String>.from(data['completed_sub_categories']);
          }
          if (data['completed_categories'] != null) {
            _completedCategories = List<int>.from(data['completed_categories']);
            _completedCategoriesCount = _completedCategories.length;
          }

          switch (action) {
            case 'continue_deeper':
              _currentQuestion = data['next_question'];
              break;

            case 'next_subcategory_same_category':
            case 'skip_to_next_subcategory':
              _currentSubCategory = data['current_sub_category'];
              _currentCategoryId = data['current_category_id'];
              _currentQuestion = data['next_question'];
              break;

            case 'next_category':
              _currentCategoryId = data['current_category_id'];
              _currentSubCategory = data['current_sub_category'];
              _currentQuestion = data['next_question'];
              _completedCategoriesCount = _completedCategories.length;
              break;

            case 'complete':
              _currentQuestion = null;
              break;

            default:
              _errorMessage = 'Unknown response action: $action';
          }

          // ✅ Reset selected option for next question
          _selectedOption = null;
          _isProcessingNext = false;
        });
      } else {
        setState(() {
          _errorMessage = data['message'] ?? 'Failed to get next question';
          _isProcessingNext = false;
        });
      }
    } catch (e) {
      print('ERROR: $e');
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Error: $e';
        _isProcessingNext = false;
      });
    }
  }

  String _getCategoryPrefix(int? categoryId) {
    if (categoryId == null) return '??';
    return _categoryIdToPrefix[categoryId] ?? '??';
  }

  String _getCategoryDisplayName() {
    if (_currentSubCategory == null) return 'General';
    final prefix = _currentSubCategory!.length >= 2
        ? _currentSubCategory!.substring(0, 2).toUpperCase()
        : _currentSubCategory!.toUpperCase();
    return _categoryMapping[prefix] ?? 'General Assessment';
  }

  Future<void> _submitDeepDive() async {
    if (_allAnswers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please answer at least one question')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final requestBody = {
        'arid_no': safeAridNo,
        'answers': _allAnswers.map((a) => {
          'question_id': a['question_id'],
          'response_value': a['response_value'],
          'weight': a['weight'],
        }).toList(),
        'screening_result': widget.screeningResult,
        'is_adaptive': true,
      };

      final response = await http.post(
        Uri.parse('http://127.0.0.1:5000/api/submit-deepdive'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(requestBody),
      ).timeout(const Duration(seconds: 20));

      final data = json.decode(response.body);

      if (!mounted) return;

      if (data['success'] == true) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => FinalResultsScreen(
              studentData: {
                ...widget.studentData,
                'arid_no': safeAridNo,
                'aridNo': safeAridNo,
                'student_name': safeStudentName,
                'studentName': safeStudentName,
              },
              diagnosisData: data,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to submit')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  // ============================================================================
  // BUILD METHOD
  // ============================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Deep Dive Assessment'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          if (!_isLoading && _totalCategories > 0)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  'Category ${_completedCategoriesCount + (_currentQuestion != null ? 1 : 0)}/$_totalCategories',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Loading personalized questions...'),
          ],
        ),
      )
          : _errorMessage != null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_errorMessage!, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _startAdaptiveDeepDive,
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : _currentQuestion == null
          ? _buildCompletionCard()
          : _buildQuestionCard(),
    );
  }

  // ============================================================================
  // DYNAMIC QUESTION CARD - VERTICAL LAYOUT
  // ============================================================================
  Widget _buildQuestionCard() {
    final question = _currentQuestion!;
    final weight = (question['weight'] as num?)?.toDouble() ?? 1.0;
    final isHighWeight = weight > 1.0;
    final isCritical = question['is_critical'] == true;

    final categoryDisplayName = _getCategoryDisplayName();
    final categoryPrefix = _getCategoryPrefix(_currentCategoryId);
    final continueThreshold = _optionConfig['continue_threshold'] ?? 2;

    return Column(
      children: [
        LinearProgressIndicator(
          value: _totalCategories > 0
              ? (_completedCategoriesCount + (_currentQuestion != null ? 1 : 0)) / _totalCategories
              : 0,
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Question ${_questionsAnswered + 1}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'Category: $categoryPrefix (${_currentSubCategory ?? '...'})',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              if (_isProcessingNext)
                const Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text('Loading...', style: TextStyle(fontSize: 12)),
                  ],
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Chip(
                        label: Text(
                          categoryDisplayName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        backgroundColor: Colors.indigo,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      ),
                    ),
                    if (_currentSubCategory != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Topic: ${_currentSubCategory!}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    if (isCritical || isHighWeight)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isCritical ? Icons.crisis_alert : Icons.warning_amber_rounded,
                              color: Colors.red.shade700,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isCritical ? 'CRISIS QUESTION' : 'Critical (Weight: ${weight.toStringAsFixed(1)}x)',
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Text(
                      question['text']?.toString() ?? 'Question text not available',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 30),
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(Icons.info_outline, color: Colors.blue.shade700, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'How this works:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '• Responses >= $continueThreshold → Explore deeper\n'
                                '• Responses < $continueThreshold → Skip to next topic\n'
                                '• Complete all topics in this category before moving on',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.blue.shade700,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // ✅ CHANGED: Selectable options (no auto-submit)
                    _buildHorizontalAnswerButtons(),
                    const SizedBox(height: 20),
                    // ✅ NEW: Show selected option indicator
                    if (_selectedOption != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: (_selectedOption!['color'] as Color).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: _selectedOption!['color'] as Color),
                        ),
                        child: Text(
                          'Selected: ${_selectedOption!['label']}',
                          style: TextStyle(
                            color: _selectedOption!['color'] as Color,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    // ✅ NEW: NEXT button
                    if (_selectedOption != null)
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isProcessingNext ? null : _submitAnswerAndGetNext,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.indigo,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isProcessingNext
                              ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text('Loading next...'),
                            ],
                          )
                              : const Text(
                            'NEXT',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // HORIZONTAL ANSWER BUTTONS - Selectable (no auto-submit)
  // ============================================================================
  Widget _buildHorizontalAnswerButtons() {
    if (_dynamicOptions.isEmpty) {
      return const Text('No options available');
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: _dynamicOptions.map((option) => _buildHorizontalAnswerButton(option)).toList(),
    );
  }

  Widget _buildHorizontalAnswerButton(Map<String, dynamic> option) {
    final bool isContinue = option['isContinue'] == true;
    final Color color = option['color'] as Color;
    final IconData icon = option['icon'] as IconData;
    final String label = option['label'] as String;

    // ✅ CHANGED: Check if this option is selected
    final bool isSelected = _selectedOption != null && _selectedOption!['value'] == option['value'];

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          onTap: _isProcessingNext ? null : () => _selectOption(option),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            decoration: BoxDecoration(
              color: isSelected ? color.withOpacity(0.2) : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected ? color : Colors.grey.shade300,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isSelected ? color : color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: isSelected ? Colors.white : color,
                    size: 20,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                    color: isSelected ? color : Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // COMPLETION CARD
  // ============================================================================
  Widget _buildCompletionCard() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, size: 80, color: Colors.green),
            const SizedBox(height: 16),
            const Text(
              'Assessment Complete!',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'You answered ${_allAnswers.length} questions across $_completedCategoriesCount categories.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'All categories have been thoroughly assessed!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.green),
              ),
            ),
            const SizedBox(height: 30),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _submitDeepDive,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                ),
                child: _isSubmitting
                    ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    ),
                    SizedBox(width: 12),
                    Text('Analyzing...'),
                  ],
                )
                    : const Text(
                  'GET FINAL RESULTS',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}