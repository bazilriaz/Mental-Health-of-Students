import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

// ==================== PROFESSIONAL ADD QUESTION SCREEN ====================
// Same functionality as Admin's _AddQuestionScreen but for Psychiatrist/Professional

class ProfessionalAddQuestionScreen extends StatefulWidget {
  const ProfessionalAddQuestionScreen();

  @override
  State<ProfessionalAddQuestionScreen> createState() => _ProfessionalAddQuestionScreenState();
}

class _ProfessionalAddQuestionScreenState extends State<ProfessionalAddQuestionScreen> {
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
            Text('Add Screening Question', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Professional Question Management',
              style: TextStyle(color: Colors.grey[600], fontSize: 14),
            ),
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
                  color: Colors.purple[50],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.purple[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info, color: Colors.purple[700]),
                        const SizedBox(width: 8),
                        Text(
                          'Deep Dive Configuration',
                          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.purple[900], fontSize: 16),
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
                  backgroundColor: Colors.purple[700],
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