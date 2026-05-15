import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class QuestionWeightScreen extends StatefulWidget {
  const QuestionWeightScreen({super.key});

  @override
  State<QuestionWeightScreen> createState() => _QuestionWeightScreenState();
}

class _QuestionWeightScreenState extends State<QuestionWeightScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  List<dynamic> allQuestions = [];
  List<dynamic> filteredQuestions = [];
  bool isLoading = true;
  String? errorMessage;

  Map<int, double> modifiedWeights = {};
  Map<int, TextEditingController> _weightControllers = {};

  String? selectedCategory;        // Filter by Category_ID (numeric as string)
  String selectedSubCategory = '';
  String? selectedQuestionType;
  String searchQuery = '';

  // Categories extracted from Category_Name for display
  List<String> get categoryNames {
    final cats = allQuestions
        .map((q) => q['Category_Name']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    cats.sort();
    return cats;
  }

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  @override
  void dispose() {
    for (var controller in _weightControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/questions/weights'),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success']) {
          setState(() {
            allQuestions = data['questions'] ?? [];
            _initControllers();
            _applyFilters();
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = data['message'] ?? 'Failed to load questions';
            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Server error: ${response.statusCode}';
          isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Error: $e';
        isLoading = false;
      });
    }
  }

  void _initControllers() {
    for (var c in _weightControllers.values) {
      c.dispose();
    }
    _weightControllers.clear();

    for (var q in allQuestions) {
      final id = int.tryParse(q['Question_ID'].toString()) ?? 0;
      final weight = double.tryParse(q['Question_Weight']?.toString() ?? '') ?? 1.0;
      _weightControllers[id] = TextEditingController(text: weight.toStringAsFixed(2));
    }
  }

  void _updateController(int questionId, double value) {
    if (_weightControllers.containsKey(questionId)) {
      final text = value.toStringAsFixed(2);
      final controller = _weightControllers[questionId]!;
      if (controller.text != text) {
        controller.text = text;
        controller.selection = TextSelection.collapsed(offset: text.length);
      }
    }
  }

  void _applyFilters() {
    filteredQuestions = allQuestions.where((q) {
      // Filter by Category_Name (what user sees in dropdown)
      bool matchesCategory = selectedCategory == null ||
          q['Category_Name']?.toString() == selectedCategory;
      bool matchesSubCategory = selectedSubCategory.isEmpty ||
          q['Sub_Category_ID']?.toString() == selectedSubCategory;
      bool matchesType = selectedQuestionType == null ||
          (q['Question_Type']?.toString().toLowerCase() ?? '') ==
              selectedQuestionType!.toLowerCase();
      bool matchesSearch = searchQuery.isEmpty ||
          (q['Question_Text']?.toString().toLowerCase() ?? '')
              .contains(searchQuery.toLowerCase()) ||
          (q['Question_ID']?.toString() ?? '').contains(searchQuery);

      return matchesCategory && matchesSubCategory && matchesType && matchesSearch;
    }).toList();
  }

  Future<void> _updateSingleWeight(int questionId, double newWeight) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl/api/questions/$questionId/weight'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'question_weight': newWeight}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ ${data['message']}'),
              backgroundColor: Colors.green,
            ),
          );
        }
        setState(() {
          modifiedWeights.remove(questionId);
          final index = allQuestions.indexWhere((q) =>
          int.tryParse(q['Question_ID'].toString()) == questionId);
          if (index != -1) {
            allQuestions[index]['Question_Weight'] = newWeight;
          }
        });
      } else {
        final data = json.decode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'Failed to update'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _saveAllChanges() async {
    if (modifiedWeights.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No changes to save')),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      final updates = modifiedWeights.entries.map((e) => {
        'question_id': e.key,
        'question_weight': e.value,
      }).toList();

      final response = await http.put(
        Uri.parse('$baseUrl/api/questions/batch-update-weights'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'updates': updates}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ ${data['message']}'),
              backgroundColor: Colors.green,
            ),
          );
        }
        setState(() {
          for (var entry in modifiedWeights.entries) {
            final index = allQuestions.indexWhere((q) =>
            int.tryParse(q['Question_ID'].toString()) == entry.key);
            if (index != -1) {
              allQuestions[index]['Question_Weight'] = entry.value;
            }
          }
          modifiedWeights.clear();
        });
      } else {
        final data = json.decode(response.body);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message'] ?? 'Failed to save'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasChanges = modifiedWeights.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Question Weight Manager'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
        actions: [
          if (hasChanges)
            Badge(
              label: Text('${modifiedWeights.length}'),
              child: IconButton(
                icon: const Icon(Icons.save),
                onPressed: _saveAllChanges,
                tooltip: 'Save All Changes',
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadQuestions,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: isLoading && allQuestions.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : Column(
        children: [
          _buildFilterBar(),
          _buildStatsBar(),
          Expanded(
            child: filteredQuestions.isEmpty
                ? const Center(
              child: Text(
                'No questions match your filters',
                style: TextStyle(color: Colors.grey),
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: filteredQuestions.length,
              itemBuilder: (context, index) {
                return _buildQuestionCard(filteredQuestions[index]);
              },
            ),
          ),
          if (hasChanges)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.purple.shade50,
                border: Border(
                  top: BorderSide(color: Colors.purple.shade200),
                ),
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${modifiedWeights.length} weight(s) modified',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.purple,
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: _saveAllChanges,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.purple,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.save),
                      label: const Text('SAVE ALL'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Column(
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: 'Search questions...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onChanged: (value) {
              setState(() {
                searchQuery = value;
                _applyFilters();
              });
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedCategory,
                  hint: const Text('Category'),
                  isExpanded: true,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Categories')),
                    ...categoryNames.map((c) => DropdownMenuItem(value: c, child: Text(c))),
                  ],
                  onChanged: (value) {
                    setState(() {
                      selectedCategory = value;
                      selectedSubCategory = '';
                      _applyFilters();
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedSubCategory.isEmpty ? null : selectedSubCategory,
                  hint: const Text('Sub-Category'),
                  isExpanded: true,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    border: OutlineInputBorder(),
                  ),
                  items: _getSubCategoryItems(),
                  onChanged: (value) {
                    setState(() {
                      selectedSubCategory = value ?? '';
                      _applyFilters();
                    });
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: selectedQuestionType,
                  hint: const Text('Type'),
                  isExpanded: true,
                  decoration: const InputDecoration(
                    contentPadding: EdgeInsets.symmetric(horizontal: 8),
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('All Types')),
                    DropdownMenuItem(value: 'Screening', child: Text('Screening')),
                    DropdownMenuItem(value: 'DeepDive', child: Text('DeepDive')),
                  ],
                  onChanged: (value) {
                    setState(() {
                      selectedQuestionType = value;
                      _applyFilters();
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<DropdownMenuItem<String>> _getSubCategoryItems() {
    List<String> subCats = [];
    if (selectedCategory != null) {
      subCats = allQuestions
          .where((q) => q['Category_Name']?.toString() == selectedCategory)
          .map((q) => q['Sub_Category_ID']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
    }

    return [
      const DropdownMenuItem(value: '', child: Text('All Sub-Cats')),
      ...subCats.map((s) => DropdownMenuItem(value: s, child: Text(s))),
    ];
  }

  Widget _buildStatsBar() {
    final total = allQuestions.length;
    final screening = allQuestions.where((q) =>
    (q['Question_Type']?.toString().toLowerCase() ?? '') == 'screening').length;
    final deepdive = allQuestions.where((q) =>
    (q['Question_Type']?.toString().toLowerCase() ?? '') == 'deepdive').length;
    final modified = modifiedWeights.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Colors.purple.shade50,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatChip('Total', '$total', Colors.blue),
          _buildStatChip('Screening', '$screening', Colors.orange),
          _buildStatChip('DeepDive', '$deepdive', Colors.purple),
          if (modified > 0)
            _buildStatChip('Modified', '$modified', Colors.red),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Row(
      children: [
        CircleAvatar(radius: 6, backgroundColor: color),
        const SizedBox(width: 4),
        Text('$label: ', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 12)),
      ],
    );
  }

  Widget _buildQuestionCard(dynamic question) {
    final questionId = int.tryParse(question['Question_ID'].toString()) ?? 0;
    final originalWeight = double.tryParse(question['Question_Weight']?.toString() ?? '') ?? 1.0;
    final currentWeight = modifiedWeights[questionId] ?? originalWeight;
    final isModified = modifiedWeights.containsKey(questionId);
    final isCritical = question['Is_Critical'] == 1 ||
        question['Is_Critical'] == true ||
        question['Is_Critical'].toString() == '1';
    final questionType = question['Question_Type']?.toString() ?? 'Unknown';
    final questionLevel = question['Question_Level']?.toString() ?? 'Unknown';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: isModified ? 4 : 1,
      color: isModified ? Colors.amber.shade50 : null,
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: _getTypeColor(questionType),
          child: Text(
            questionType.isNotEmpty ? questionType.substring(0, 1).toUpperCase() : '?',
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          'Q${question['Question_ID']}: ${question['Question_Text']?.toString() ?? 'No text'}',
          style: TextStyle(
            fontWeight: isModified ? FontWeight.bold : FontWeight.normal,
            fontSize: 14,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _getTypeColor(questionType).withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                questionType,
                style: TextStyle(fontSize: 10, color: _getTypeColor(questionType)),
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${question['Category_Name']}-${question['Sub_Category_ID']}',
                style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
              ),
            ),
            if (isCritical) ...[
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'CRITICAL',
                  style: TextStyle(fontSize: 10, color: Colors.red, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isModified ? Colors.amber : Colors.purple,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                currentWeight.toStringAsFixed(2),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),
            if (isModified)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(Icons.edit, color: Colors.amber, size: 16),
              ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Weight:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Slider(
                        value: currentWeight,
                        min: 0.0,
                        max: 5.0,
                        divisions: 50,
                        label: currentWeight.toStringAsFixed(2),
                        activeColor: isModified ? Colors.amber : Colors.purple,
                        onChanged: (value) {
                          final rounded = double.parse(value.toStringAsFixed(2));
                          setState(() {
                            if (rounded == originalWeight) {
                              modifiedWeights.remove(questionId);
                            } else {
                              modifiedWeights[questionId] = rounded;
                            }
                            _updateController(questionId, rounded);
                          });
                        },
                      ),
                    ),
                    SizedBox(
                      width: 70,
                      child: TextField(
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                        controller: _weightControllers[questionId],
                        onChanged: (value) {
                          final newVal = double.tryParse(value) ?? originalWeight;
                          final rounded = double.parse(newVal.toStringAsFixed(2));
                          setState(() {
                            if (rounded == originalWeight) {
                              modifiedWeights.remove(questionId);
                            } else {
                              modifiedWeights[questionId] = rounded;
                            }
                          });
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Wrap(
                  spacing: 8,
                  children: [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0].map((preset) {
                    return ChoiceChip(
                      label: Text(preset.toString()),
                      selected: (currentWeight - preset).abs() < 0.01,
                      onSelected: (_) {
                        setState(() {
                          if ((preset - originalWeight).abs() < 0.01) {
                            modifiedWeights.remove(questionId);
                          } else {
                            modifiedWeights[questionId] = preset;
                          }
                          _updateController(questionId, preset);
                        });
                      },
                      selectedColor: Colors.purple.shade100,
                    );
                  }).toList(),
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    if (isModified)
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _updateSingleWeight(questionId, currentWeight),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.save),
                          label: const Text('Save This Question'),
                        ),
                      ),
                    if (isModified) const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            modifiedWeights.remove(questionId);
                            _updateController(questionId, originalWeight);
                          });
                        },
                        icon: const Icon(Icons.undo),
                        label: const Text('Reset'),
                      ),
                    ),
                  ],
                ),

                const Divider(height: 24),

                _buildDetailRow('Target Disease', question['Target_Disease']?.toString() ?? 'N/A'),
                _buildDetailRow('Input Type', question['Input_Type']?.toString() ?? 'N/A'),
                _buildDetailRow('Level', questionLevel),
                _buildDetailRow('Max Depth', question['Max_Depth']?.toString() ?? 'N/A'),
                _buildDetailRow('Parent Question', question['Parent_Question_ID']?.toString() ?? 'None'),
                _buildDetailRow('Trigger', question['Trigger_Option']?.toString() ?? 'None'),

                if (question['Options_JSON'] != null) ...[
                  const SizedBox(height: 8),
                  const Text('Options:', style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    question['Options_JSON'].toString(),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text('Error: $errorMessage'),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadQuestions,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Color _getTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'screening':
        return Colors.orange;
      case 'deepdive':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }
}