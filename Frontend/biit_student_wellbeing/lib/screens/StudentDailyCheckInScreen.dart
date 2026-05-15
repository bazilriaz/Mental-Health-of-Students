import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class StudentDailyCheckInScreen extends StatefulWidget {
  final String aridNo;
  final String studentName;

  const StudentDailyCheckInScreen({
    super.key,
    required this.aridNo,
    required this.studentName,
  });

  @override
  State<StudentDailyCheckInScreen> createState() => _StudentDailyCheckInScreenState();
}

class _StudentDailyCheckInScreenState extends State<StudentDailyCheckInScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  List<dynamic> questions = [];
  bool isLoading = true;
  String? errorMessage;
  bool isSubmitting = false;

  final Map<int, dynamic> answers = {};
  final Map<int, TextEditingController> textControllers = {};
  final Map<int, DateTime?> dateValues = {};

  @override
  void initState() {
    super.initState();
    loadQuestions();
  }

  @override
  void dispose() {
    for (var controller in textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String normalizeInputType(String? inputType) {
    if (inputType == null) return 'text';
    final lower = inputType.toLowerCase();
    if (lower == 'scale' || lower == 'slider') return 'slider';
    if (lower == 'number') return 'number';
    if (lower == 'text') return 'text';
    if (lower == 'date') return 'date';
    if (lower == 'dropdown') return 'dropdown';
    return lower;
  }

  Future<void> loadQuestions() async {
    setState(() => isLoading = true);
    try {
      // ✅ CORRECT
      final url = baseUrl + '/api/daily-questions/student/' + widget.aridNo;
      final response = await http.get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            questions = data['questions'] ?? [];
            isLoading = false;
            for (var q in questions) {
              final inputType = normalizeInputType(q['Input_Type']);
              final qid = q['D_Question_ID'];
              if (inputType == 'text') {
                textControllers[qid] = TextEditingController();
              }
              if (inputType == 'slider') {
                final options = parseOptions(q['Options_JSON']);
                final minVal = getOptionValue(options, 'min', 1);
                answers[qid] = (minVal is num ? minVal.toDouble() : 1.0);
              }
            }
          });
        } else {
          setState(() {
            errorMessage = data['message'] ?? 'Failed to load questions';
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Server error: ' + response.statusCode.toString();
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: ' + e.toString();
        isLoading = false;
      });
    }
  }

  Map<String, dynamic> parseOptions(dynamic optionsJson) {
    if (optionsJson == null) return {};
    try {
      if (optionsJson is String) {
        return json.decode(optionsJson) as Map<String, dynamic>;
      } else if (optionsJson is Map) {
        return Map<String, dynamic>.from(optionsJson);
      }
    } catch (e) {
      debugPrint('Error parsing options: ' + e.toString());
    }
    return {};
  }

  dynamic getOptionValue(Map<String, dynamic> options, String key, dynamic defaultValue) {
    if (options.containsKey(key)) return options[key];
    if (options.containsKey(key.toLowerCase())) return options[key.toLowerCase()];
    if (options.containsKey(key.toUpperCase())) return options[key.toUpperCase()];
    final capitalized = key[0].toUpperCase() + key.substring(1);
    if (options.containsKey(capitalized)) return options[capitalized];
    return defaultValue;
  }

  // Filter questions based on parent/conditional logic
  List<dynamic> getVisibleQuestions() {
    return questions.where((q) {
      final parentId = q['Parent_Question_ID'];
      if (parentId == null) return true;

      final parentAnswer = answers[parentId]?.toString().toLowerCase().trim();
      final showWhen = q['Show_When_Value']?.toString().toLowerCase().trim();

      if (showWhen == null || showWhen.isEmpty) return true;

      return parentAnswer == showWhen;
    }).toList();
  }

  Future<void> submitAnswers() async {
    final visibleQuestions = getVisibleQuestions();

    for (var q in visibleQuestions) {
      final qid = q['D_Question_ID'];
      final inputType = normalizeInputType(q['Input_Type']);

      if (inputType == 'text') {
        final text = textControllers[qid]?.text.trim();
        if (text == null || text.isEmpty) {
          showError('Please answer: ' + q['Question_Text'].toString());
          return;
        }
      } else if (inputType == 'date') {
        if (dateValues[qid] == null) {
          showError('Please select a date for: ' + q['Question_Text'].toString());
          return;
        }
      } else {
        if (answers[qid] == null) {
          showError('Please answer: ' + q['Question_Text'].toString());
          return;
        }
      }
    }

    setState(() => isSubmitting = true);

    final List<Map<String, dynamic>> answersList = [];
    for (var q in visibleQuestions) {
      final qid = q['D_Question_ID'];
      final inputType = normalizeInputType(q['Input_Type']);

      dynamic answerValue;
      String? textAnswer;

      if (inputType == 'text') {
        answerValue = null;
        textAnswer = textControllers[qid]?.text.trim();
      } else if (inputType == 'date') {
        final dt = dateValues[qid];
        answerValue = dt != null
            ? dt.year.toString().padLeft(4, '0') + '-' +
            dt.month.toString().padLeft(2, '0') + '-' +
            dt.day.toString().padLeft(2, '0')
            : null;
        textAnswer = null;
      } else {
        answerValue = answers[qid]?.toString();
        textAnswer = null;
      }

      answersList.add({
        'question_id': qid,
        'answer_value': answerValue,
        'text_answer': textAnswer,
      });
    }

    try {
      final response = await http.post(
        Uri.parse(baseUrl + '/api/daily-answers/submit'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'student_arid_no': widget.aridNo,
          'answers': answersList,
        }),
      ).timeout(const Duration(seconds: 15));

      final data = json.decode(response.body);

      if (response.statusCode == 200 && data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Daily check-in submitted successfully!'),
              backgroundColor: Colors.green,
            ),
          );
          setState(() {
            answers.clear();
            textControllers.forEach((_, c) => c.clear());
            dateValues.clear();
          });
          Future.delayed(const Duration(seconds: 1), () {
            if (mounted) Navigator.pop(context, true);
          });
        }
      } else {
        showError(data['message'] ?? 'Failed to submit answers');
      }
    } catch (e) {
      showError('Error submitting: ' + e.toString());
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  void showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.teal,
        elevation: 0,
        title: const Text('Daily Check-In', style: TextStyle(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.teal))
          : errorMessage != null
          ? buildErrorWidget()
          : questions.isEmpty
          ? buildEmptyWidget()
          : buildQuestionsList(),
      bottomNavigationBar: questions.isNotEmpty && !isLoading
          ? Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.shade300,
              blurRadius: 8,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: ElevatedButton(
            onPressed: isSubmitting ? null : submitAnswers,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: isSubmitting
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
                Text('Submitting...', style: TextStyle(fontSize: 16)),
              ],
            )
                : const Text(
              'Submit Check-In',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      )
          : null,
    );
  }

  Widget buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text(errorMessage!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: loadQuestions,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget buildEmptyWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle, color: Colors.green.shade300, size: 64),
          const SizedBox(height: 16),
          const Text(
            'All caught up!',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'You have completed all daily check-ins for today.',
            style: TextStyle(color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Go Back'),
          ),
        ],
      ),
    );
  }

  Widget buildQuestionsList() {
    final visibleQuestions = getVisibleQuestions();

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: visibleQuestions.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return buildHeader(visibleQuestions);
        }
        final q = visibleQuestions[index - 1];
        return buildQuestionCard(q, visibleQuestions);
      },
    );
  }

  Widget buildHeader(List<dynamic> visibleQuestions) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.teal.shade400, Colors.teal.shade600],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(51),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.psychology, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, ' + widget.studentName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Answer ' + visibleQuestions.length.toString() + " question(s) for today's check-in",
                      style: TextStyle(
                        color: Colors.white.withAlpha(230),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget buildQuestionCard(dynamic q, List<dynamic> visibleQuestions) {
    final qid = q['D_Question_ID'];
    final inputType = normalizeInputType(q['Input_Type']);
    final questionText = q['Question_Text']?.toString() ?? 'Question';
    final options = parseOptions(q['Options_JSON']);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Q' + (visibleQuestions.indexOf(q) + 1).toString(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.teal.shade800,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    questionText,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            buildInputWidget(inputType, qid, options),
          ],
        ),
      ),
    );
  }

  Widget buildInputWidget(String inputType, int qid, Map<String, dynamic> options) {
    switch (inputType) {
      case 'slider':
        return buildSliderInput(qid, options);
      case 'number':
        return buildNumberInput(qid, options);
      case 'text':
        return buildTextInput(qid);
      case 'dropdown':
        return buildDropdownInput(qid, options);
      case 'date':
        return buildDateInput(qid);
      default:
        return buildTextInput(qid);
    }
  }

  Widget buildSliderInput(int qid, Map<String, dynamic> options) {
    final min = (getOptionValue(options, 'min', 1) as num).toDouble();
    final max = (getOptionValue(options, 'max', 10) as num).toDouble();
    final divisions = (getOptionValue(options, 'divisions', (max - min).toInt()) as num).toInt();
    final currentValue = (answers[qid] ?? min).toDouble();

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(min.toStringAsFixed(0), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.teal.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.teal.shade200),
              ),
              child: Text(
                currentValue.toStringAsFixed(0),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.teal.shade800,
                ),
              ),
            ),
            Text(max.toStringAsFixed(0), style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 8),
        Slider(
          value: currentValue,
          min: min,
          max: max,
          divisions: divisions > 0 ? divisions : null,
          activeColor: Colors.teal,
          inactiveColor: Colors.teal.shade100,
          label: currentValue.toStringAsFixed(0),
          onChanged: (value) {
            setState(() => answers[qid] = value);
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Low', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
            Text('High', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
          ],
        ),
      ],
    );
  }

  Widget buildNumberInput(int qid, Map<String, dynamic> options) {
    final minVal = (getOptionValue(options, 'min', 0) as num).toDouble();
    final maxVal = (getOptionValue(options, 'max', 24) as num).toDouble();

    return TextField(
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        hintText: 'Enter a number between ' + minVal.toStringAsFixed(0) + ' and ' + maxVal.toStringAsFixed(0),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        prefixIcon: const Icon(Icons.numbers, color: Colors.teal),
        filled: true,
        fillColor: Colors.grey.shade50,
      ),
      onChanged: (value) {
        final numValue = double.tryParse(value);
        if (numValue != null && numValue >= minVal && numValue <= maxVal) {
          setState(() => answers[qid] = numValue);
        }
      },
    );
  }

  Widget buildTextInput(int qid) {
    final controller = textControllers[qid];
    if (controller == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 500,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: 'Type your answer here...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            prefixIcon: const Icon(Icons.text_fields, color: Colors.teal),
            filled: true,
            fillColor: Colors.grey.shade50,
            counterStyle: TextStyle(color: Colors.grey.shade500, fontSize: 12),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 4),
        Text(
          controller.text.length.toString() + '/500 characters',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  Widget buildDropdownInput(int qid, Map<String, dynamic> options) {
    Map<String, String> dropdownItems = {};

    if (options.containsKey('Options') && options['Options'] is List) {
      for (var opt in options['Options']) {
        final str = opt.toString();
        dropdownItems[str] = str;  // Keep original text
      }
    } else {
      for (var entry in options.entries) {
        if (entry.value != null) {
          dropdownItems[entry.key.toString()] = entry.value.toString();
        }
      }
    }

    if (dropdownItems.isEmpty) {
      return const Text('No options available', style: TextStyle(color: Colors.red));
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
        color: Colors.grey.shade50,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          hint: const Text('Select an option'),
          value: answers[qid]?.toString(),
          items: dropdownItems.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.value,
              child: Text(entry.key),
            );
          }).toList(),
          onChanged: (value) {
            setState(() => answers[qid] = value);
          },
        ),
      ),
    );
  }

  Widget buildDateInput(int qid) {
    final selectedDate = dateValues[qid];

    return InkWell(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
          builder: (context, child) {
            return Theme(
              data: Theme.of(context).copyWith(
                colorScheme: ColorScheme.light(
                  primary: Colors.teal,
                  onPrimary: Colors.white,
                  surface: Colors.white,
                  onSurface: Colors.black,
                ),
              ),
              child: child!,
            );
          },
        );
        if (picked != null) {
          setState(() => dateValues[qid] = picked);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey.shade50,
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today, color: Colors.teal.shade600),
            const SizedBox(width: 12),
            Text(
              selectedDate != null
                  ? selectedDate.day.toString().padLeft(2, '0') + '/' +
                  selectedDate.month.toString().padLeft(2, '0') + '/' +
                  selectedDate.year.toString()
                  : 'Select a date',
              style: TextStyle(
                color: selectedDate != null ? Colors.black87 : Colors.grey.shade500,
                fontSize: 15,
              ),
            ),
            const Spacer(),
            if (selectedDate != null)
              Icon(Icons.check_circle, color: Colors.green.shade400, size: 20),
          ],
        ),
      ),
    );
  }
}