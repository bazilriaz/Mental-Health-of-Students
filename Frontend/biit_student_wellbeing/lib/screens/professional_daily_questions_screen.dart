import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class ProfessionalDailyQuestionsScreen extends StatefulWidget {
  final int professionalId;
  final String baseUrl;

  const ProfessionalDailyQuestionsScreen({
    super.key,
    required this.professionalId,
    this.baseUrl = 'http://127.0.0.1:5000',
  });

  @override
  State<ProfessionalDailyQuestionsScreen> createState() =>
      _ProfessionalDailyQuestionsScreenState();
}

class _ProfessionalDailyQuestionsScreenState
    extends State<ProfessionalDailyQuestionsScreen> {
  List<dynamic> dailyQuestions = [];
  List<dynamic> parentQuestions = [];
  bool isLoading = true;

  final List<String> inputTypes = [
    'slider', 'dropdown', 'text', 'number', 'date', 'checkbox', 'radio', 'yes_no'
  ];
  final List<String> targetColumns = [
    'Mood_Score', 'Sleep_Hours', 'Stress_Level', 'Quiz_Subject',
    'Assignment_Due_Date', 'Note', 'Family_Status_Update',
    'Family_Loss_Relation', 'Remedies_Completed_Count','Subject_Difficulty','Custom'
  ];

  @override
  void initState() {
    super.initState();
    _loadDailyQuestions();
  }

  Future<void> _loadDailyQuestions() async {
    setState(() => isLoading = true);
    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/api/daily-questions'),
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          setState(() {
            dailyQuestions = data['questions'] ?? [];
            parentQuestions = dailyQuestions
                .where((q) => q['Input_Type'] == 'dropdown' || q['Input_Type'] == 'radio' || q['Input_Type'] == 'yes_no')
                .toList();
            isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error: $e');
      setState(() => isLoading = false);
    }
  }

  void _showSnackBar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Questions'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDailyQuestions,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : dailyQuestions.isEmpty
          ? _buildEmptyState()
          : _buildQuestionsList(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateDialog(),
        backgroundColor: Colors.indigo,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Add Question', style: TextStyle(color: Colors.white)),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.question_answer, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text('No daily questions yet', style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () => _showCreateDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Add First Question'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionsList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: dailyQuestions.length,
      itemBuilder: (context, index) {
        final q = dailyQuestions[index];
        return _buildQuestionCard(q, index);
      },
    );
  }

  Widget _buildQuestionCard(dynamic q, int index) {
    final bool isActive = q['Is_Active'] ?? true;
    final Color typeColor = _getTypeColor(q['Input_Type']);
    final bool hasParent = q['Parent_Question_ID'] != null;
    final bool hasOptions = q['Options_JSON'] != null && (q['Options_JSON'] as Map).isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isActive ? BorderSide.none : BorderSide(color: Colors.grey.shade300),
      ),
      child: ExpansionTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: typeColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              '${q['Display_Order'] ?? index + 1}',
              style: TextStyle(color: typeColor, fontWeight: FontWeight.bold, fontSize: 14),
            ),
          ),
        ),
        title: Text(
          q['Question_Text'] ?? 'Untitled',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            decoration: isActive ? null : TextDecoration.lineThrough,
            color: isActive ? Colors.black87 : Colors.grey.shade500,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _buildChip(q['Input_Type']?.toString().toUpperCase() ?? 'TEXT', typeColor),
              _buildChip(q['Target_Column'] ?? 'Custom', Colors.blue),
              if (hasParent) _buildChip('Conditional', Colors.purple, icon: Icons.account_tree),
              if (hasOptions) _buildChip('${(q['Options_JSON'] as Map).length} Options', Colors.teal, icon: Icons.list),
              if (!isActive) _buildChip('INACTIVE', Colors.red, icon: Icons.cancel),
              if (q['Created_By'] != null) _buildChip('By: ${q['Created_By']}', Colors.orange, icon: Icons.person_outline),
            ],
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(),
                _buildDetailRow('Question ID', '#${q['D_Question_ID']}'),
                _buildDetailRow('Display Order', '${q['Display_Order'] ?? 'Not set'}'),
                _buildDetailRow('Target Column', q['Target_Column'] ?? 'N/A'),
                if (q['Parent_Question_ID'] != null) ...[
                  _buildDetailRow('Parent Question', 'ID: ${q['Parent_Question_ID']}'),
                  _buildDetailRow('Show When', q['Show_When_Value'] ?? 'Any value'),
                ],
                if (hasOptions) ...[
                  const SizedBox(height: 8),
                  const Text('Options:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: (q['Options_JSON'] as Map).entries.map<Widget>((e) {
                      return Chip(
                        label: Text('${e.key}: ${e.value}', style: const TextStyle(fontSize: 11)),
                        backgroundColor: Colors.grey.shade100,
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 12),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _toggleActive(q['D_Question_ID'], !isActive),
                      icon: Icon(isActive ? Icons.cancel : Icons.check_circle, size: 18, color: isActive ? Colors.orange : Colors.green),
                      label: Text(isActive ? 'Deactivate' : 'Activate', style: TextStyle(fontSize: 12, color: isActive ? Colors.orange : Colors.green)),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => _showEditDialog(q),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => _deleteQuestion(q['D_Question_ID'], q['Question_Text']),
                      icon: const Icon(Icons.delete, size: 18, color: Colors.red),
                      label: const Text('Delete', style: TextStyle(fontSize: 12, color: Colors.red)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChip(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
          Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 110, child: Text('$label:', style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Color _getTypeColor(String? type) {
    switch (type?.toLowerCase()) {
      case 'slider': return Colors.blue;
      case 'dropdown': return Colors.purple;
      case 'text': return Colors.grey.shade700;
      case 'number': return Colors.teal;
      case 'date': return Colors.orange;
      case 'checkbox': return Colors.green;
      case 'radio': return Colors.pink;
      case 'yes_no': return Colors.indigo;
      default: return Colors.grey;
    }
  }

  // ==================== CREATE DIALOG ====================
  Future<void> _showCreateDialog() async {
    final questionController = TextEditingController();
    final targetCustomController = TextEditingController();
    final showWhenController = TextEditingController();
    final optionsTextController = TextEditingController();

    String inputType = 'slider';
    String targetColumn = 'Mood_Score';
    int displayOrder = dailyQuestions.isEmpty
        ? 1
        : (dailyQuestions.map((q) => q['Display_Order'] ?? 0).reduce((a, b) => a > b ? a : b) + 1);
    int? parentQuestionId;
    Map<String, dynamic> optionsJson = {};

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(children: [
            Icon(Icons.add_circle, color: Colors.indigo), SizedBox(width: 8), Text('Add Daily Question'),
          ]),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: questionController,
                  decoration: const InputDecoration(
                    labelText: 'Question Text *', hintText: 'e.g., How did you sleep last night?',
                    prefixIcon: Icon(Icons.help_outline), border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: inputType,
                  decoration: const InputDecoration(labelText: 'Input Type *', prefixIcon: Icon(Icons.input), border: OutlineInputBorder()),
                  items: inputTypes.map((type) => DropdownMenuItem(value: type, child: Text(type.toUpperCase()))).toList(),
                  onChanged: (v) => setDialogState(() {
                    inputType = v!;
                    if (inputType == 'yes_no') {
                      optionsJson = {'Yes': 'yes', 'No': 'no'};
                      optionsTextController.text = 'Yes, No';
                    } else if (inputType == 'slider') {
                      optionsJson = {'min': 1, 'max': 10, 'divisions': 9};
                      optionsTextController.text = 'min:1, max:10, divisions:9';
                    } else {
                      optionsJson = {};
                      optionsTextController.clear();
                    }
                  }),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: targetColumn,
                  decoration: const InputDecoration(labelText: 'Target Column *', prefixIcon: Icon(Icons.storage), border: OutlineInputBorder()),
                  items: targetColumns.map((col) => DropdownMenuItem(value: col, child: Text(col))).toList(),
                  onChanged: (v) => setDialogState(() => targetColumn = v!),
                ),
                const SizedBox(height: 16),
                if (targetColumn == 'Custom')
                  TextField(
                    controller: targetCustomController,
                    decoration: const InputDecoration(labelText: 'Custom Column Name *', prefixIcon: Icon(Icons.edit), border: OutlineInputBorder()),
                  ),
                if (targetColumn == 'Custom') const SizedBox(height: 16),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox')
                  TextField(
                    controller: optionsTextController,
                    decoration: const InputDecoration(
                      labelText: 'Options (comma separated) *', hintText: 'e.g., Good, Fair, Poor',
                      prefixIcon: Icon(Icons.list), border: OutlineInputBorder(),
                      helperText: 'Each option will be stored as key:value pair',
                    ),
                    onChanged: (v) {
                      final items = v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                      optionsJson = {for (var item in items) item: item.toLowerCase().replaceAll(' ', '_')};
                    },
                  ),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox') const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(labelText: 'Display Order', prefixIcon: Icon(Icons.format_list_numbered), border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  controller: TextEditingController(text: '$displayOrder'),
                  onChanged: (v) => displayOrder = int.tryParse(v) ?? displayOrder,
                ),
                const SizedBox(height: 16),
                if (parentQuestions.isNotEmpty) ...[
                  DropdownButtonFormField<int?>(
                    value: parentQuestionId,
                    decoration: const InputDecoration(labelText: 'Parent Question (Optional)', prefixIcon: Icon(Icons.account_tree), border: OutlineInputBorder()),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('None - Always Show')),
                      ...parentQuestions.map<DropdownMenuItem<int?>>((q) {
                        final text = q['Question_Text']?.toString() ?? 'Question #${q['D_Question_ID']}';
                        final displayText = text.length > 40 ? '${text.substring(0, 40)}...' : text;
                        return DropdownMenuItem<int?>(value: q['D_Question_ID'] as int, child: Text('#${q['D_Question_ID']}: $displayText'));
                      }).toList(),
                    ],
                    onChanged: (v) => setDialogState(() => parentQuestionId = v),
                  ),
                  const SizedBox(height: 16),
                ],
                if (parentQuestionId != null)
                  TextField(
                    controller: showWhenController,
                    decoration: const InputDecoration(labelText: 'Show When Value (Optional)', prefixIcon: Icon(Icons.visibility), border: OutlineInputBorder()),
                  ),
                if (parentQuestionId != null) const SizedBox(height: 16),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
              onPressed: questionController.text.trim().isNotEmpty && (targetColumn != 'Custom' || targetCustomController.text.trim().isNotEmpty)
                  ? () async {
                Navigator.pop(context);
                await _submitQuestion(
                  questionText: questionController.text.trim(),
                  inputType: inputType,
                  targetColumn: targetColumn == 'Custom' ? targetCustomController.text.trim() : targetColumn,
                  optionsJson: optionsJson,
                  displayOrder: displayOrder,
                  parentQuestionId: parentQuestionId,
                  showWhenValue: showWhenController.text.trim().isNotEmpty ? showWhenController.text.trim() : null,
                );
              }
                  : null,
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text('Save', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== EDIT DIALOG ====================
  Future<void> _showEditDialog(dynamic question) async {
    final questionController = TextEditingController(text: question['Question_Text'] ?? '');
    final showWhenController = TextEditingController(text: question['Show_When_Value'] ?? '');
    final optionsTextController = TextEditingController();

    String inputType = question['Input_Type'] ?? 'slider';
    String targetColumn = question['Target_Column'] ?? 'Mood_Score';
    int displayOrder = question['Display_Order'] ?? 0;
    bool isActive = question['Is_Active'] ?? true;
    int? parentQuestionId = question['Parent_Question_ID'];
    Map<String, dynamic> optionsJson = question['Options_JSON'] ?? {};

    if (optionsJson.isNotEmpty) {
      if (inputType == 'slider') {
        optionsTextController.text = 'min:${optionsJson['min']}, max:${optionsJson['max']}, divisions:${optionsJson['divisions']}';
      } else if (inputType == 'yes_no') {
        optionsTextController.text = 'Yes, No';
      } else {
        optionsTextController.text = (optionsJson as Map).keys.join(', ');
      }
    }

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(children: [
            Icon(Icons.edit, color: Colors.orange), SizedBox(width: 8), Text('Edit Daily Question'),
          ]),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: questionController,
                  decoration: const InputDecoration(labelText: 'Question Text *', prefixIcon: Icon(Icons.help_outline), border: OutlineInputBorder()),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: inputType,
                  decoration: const InputDecoration(labelText: 'Input Type *', prefixIcon: Icon(Icons.input), border: OutlineInputBorder()),
                  items: inputTypes.map((type) => DropdownMenuItem(value: type, child: Text(type.toUpperCase()))).toList(),
                  onChanged: (v) => setDialogState(() => inputType = v!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: targetColumn,
                  decoration: const InputDecoration(labelText: 'Target Column *', prefixIcon: Icon(Icons.storage), border: OutlineInputBorder()),
                  items: targetColumns.map((col) => DropdownMenuItem(value: col, child: Text(col))).toList(),
                  onChanged: (v) => setDialogState(() => targetColumn = v!),
                ),
                const SizedBox(height: 16),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox')
                  TextField(
                    controller: optionsTextController,
                    decoration: const InputDecoration(labelText: 'Options (comma separated)', prefixIcon: Icon(Icons.list), border: OutlineInputBorder()),
                    onChanged: (v) {
                      final items = v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                      optionsJson = {for (var item in items) item: item.toLowerCase().replaceAll(' ', '_')};
                    },
                  ),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox') const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(labelText: 'Display Order', prefixIcon: Icon(Icons.format_list_numbered), border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  controller: TextEditingController(text: '$displayOrder'),
                  onChanged: (v) => displayOrder = int.tryParse(v) ?? displayOrder,
                ),
                const SizedBox(height: 16),
                if (parentQuestions.isNotEmpty) ...[
                  DropdownButtonFormField<int?>(
                    value: parentQuestionId,
                    decoration: const InputDecoration(labelText: 'Parent Question (Optional)', prefixIcon: Icon(Icons.account_tree), border: OutlineInputBorder()),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('None - Always Show')),
                      ...parentQuestions.where((q) => q['D_Question_ID'] != question['D_Question_ID']).map<DropdownMenuItem<int?>>((q) {
                        final text = q['Question_Text']?.toString() ?? 'Question #${q['D_Question_ID']}';
                        final displayText = text.length > 40 ? '${text.substring(0, 40)}...' : text;
                        return DropdownMenuItem<int?>(value: q['D_Question_ID'] as int, child: Text('#${q['D_Question_ID']}: $displayText'));
                      }).toList(),
                    ],
                    onChanged: (v) => setDialogState(() => parentQuestionId = v),
                  ),
                  const SizedBox(height: 16),
                ],
                if (parentQuestionId != null)
                  TextField(
                    controller: showWhenController,
                    decoration: const InputDecoration(labelText: 'Show When Value', prefixIcon: Icon(Icons.visibility), border: OutlineInputBorder()),
                  ),
                if (parentQuestionId != null) const SizedBox(height: 16),
                SwitchListTile(
                  title: const Text('Active'),
                  subtitle: const Text('Show this question to students during daily check-in'),
                  value: isActive,
                  activeColor: Colors.indigo,
                  onChanged: (v) => setDialogState(() => isActive = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              onPressed: questionController.text.trim().isNotEmpty
                  ? () async {
                Navigator.pop(context);
                await _updateQuestion(
                  questionId: question['D_Question_ID'],
                  questionText: questionController.text.trim(),
                  inputType: inputType,
                  targetColumn: targetColumn,
                  optionsJson: optionsJson,
                  displayOrder: displayOrder,
                  parentQuestionId: parentQuestionId,
                  showWhenValue: showWhenController.text.trim().isNotEmpty ? showWhenController.text.trim() : null,
                  isActive: isActive,
                );
              }
                  : null,
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text('Update', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== API CALLS ====================
  Future<void> _submitQuestion({
    required String questionText,
    required String inputType,
    required String targetColumn,
    required Map<String, dynamic> optionsJson,
    required int displayOrder,
    int? parentQuestionId,
    String? showWhenValue,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('${widget.baseUrl}/api/daily-questions/create'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'question_text': questionText,
          'input_type': inputType,
          'target_column': targetColumn,
          'options_json': optionsJson,
          'display_order': displayOrder,
          'parent_question_id': parentQuestionId,
          'show_when_value': showWhenValue,
          'created_by': 'professional',
          'created_by_id': widget.professionalId,
          'is_active': true,
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        _showSnackBar('✅ ${data['message']}', Colors.indigo);
        _loadDailyQuestions();
      } else {
        final data = json.decode(response.body);
        _showSnackBar(data['message'] ?? 'Failed', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Error: $e', Colors.red);
    }
  }

  Future<void> _updateQuestion({
    required int questionId,
    required String questionText,
    required String inputType,
    required String targetColumn,
    required Map<String, dynamic> optionsJson,
    required int displayOrder,
    int? parentQuestionId,
    String? showWhenValue,
    required bool isActive,
  }) async {
    try {
      final response = await http.put(
        Uri.parse('${widget.baseUrl}/api/daily-questions/$questionId'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'question_text': questionText,
          'input_type': inputType,
          'target_column': targetColumn,
          'options_json': optionsJson,
          'display_order': displayOrder,
          'parent_question_id': parentQuestionId,
          'show_when_value': showWhenValue,
          'is_active': isActive,
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _showSnackBar('✅ ${data['message']}', Colors.orange);
        _loadDailyQuestions();
      } else {
        final data = json.decode(response.body);
        _showSnackBar(data['message'] ?? 'Failed', Colors.red);
      }
    } catch (e) {
      _showSnackBar('Error: $e', Colors.red);
    }
  }

  Future<void> _toggleActive(int questionId, bool active) async {
    try {
      final response = await http.post(
        Uri.parse('${widget.baseUrl}/api/daily-questions/$questionId/toggle'),
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _showSnackBar('✅ ${data['message']}', active ? Colors.green : Colors.orange);
        _loadDailyQuestions();
      }
    } catch (e) {
      _showSnackBar('Error: $e', Colors.red);
    }
  }

  Future<void> _deleteQuestion(int questionId, String? questionText) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(children: [Icon(Icons.warning, color: Colors.red), SizedBox(width: 8), Text('Delete Question?')]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Are you sure you want to delete this question?'),
            if (questionText != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                child: Text('"$questionText"', style: const TextStyle(fontStyle: FontStyle.italic)),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final response = await http.delete(Uri.parse('${widget.baseUrl}/api/daily-questions/$questionId'));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          _showSnackBar('🗑️ ${data['message']}', Colors.red);
          _loadDailyQuestions();
        }
      } catch (e) {
        _showSnackBar('Error: $e', Colors.red);
      }
    }
  }
}