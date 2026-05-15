import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'login_screen.dart';
import 'package:fl_chart/fl_chart.dart';

// ============================================
// DAILY QUESTIONS MANAGEMENT SCREEN
// For Advisor, Admin, and Professional
// ============================================
class DailyQuestionsScreen extends StatefulWidget {
  final String userId;
  final String userName;
  final String userRole; // 'advisor', 'admin', 'professional'
  final String? department;
  final String? expertise;

  const DailyQuestionsScreen({
    super.key,
    required this.userId,
    required this.userName,
    required this.userRole,
    this.department,
    this.expertise,
  });

  @override
  State<DailyQuestionsScreen> createState() => _DailyQuestionsScreenState();
}

class _DailyQuestionsScreenState extends State<DailyQuestionsScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  List<dynamic> dailyQuestions = [];
  List<dynamic> parentQuestions = [];
  bool isLoading = true;
  String? errorMessage;
  int _selectedIndex = 0;

  final TextEditingController _searchController = TextEditingController();
  String _filterType = 'All';
  String _filterStatus = 'All';

  final List<String> inputTypes = [
    'slider', 'dropdown', 'text', 'number', 'date', 'checkbox', 'radio', 'yes_no'
  ];

  final List<String> targetColumns = [
    'Mood_Score', 'Sleep_Hours', 'Stress_Level', 'Quiz_Subject',
    'Assignment_Due_Date', 'Note', 'Family_Status_Update',
    'Family_Loss_Relation', 'Remedies_Completed_Count', 'Custom'
  ];

  @override
  void initState() {
    super.initState();
    _loadDailyQuestions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDailyQuestions() async {
    setState(() => isLoading = true);
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/daily-questions'),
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
      } else {
        setState(() {
          errorMessage = 'Failed to load questions: ${response.statusCode}';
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

  List<dynamic> get _filteredQuestions {
    return dailyQuestions.where((q) {
      final searchText = _searchController.text.toLowerCase();
      final matchesSearch = searchText.isEmpty ||
          (q['Question_Text']?.toString().toLowerCase().contains(searchText) ?? false) ||
          (q['Target_Column']?.toString().toLowerCase().contains(searchText) ?? false);
      final matchesType = _filterType == 'All' || q['Input_Type'] == _filterType;
      final matchesStatus = _filterStatus == 'All' ||
          (_filterStatus == 'Active' && (q['Is_Active'] ?? true)) ||
          (_filterStatus == 'Inactive' && !(q['Is_Active'] ?? true));
      return matchesSearch && matchesType && matchesStatus;
    }).toList();
  }

  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                    (Route<dynamic> route) => false,
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Question Bank'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadDailyQuestions,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : _buildBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        selectedItemColor: Colors.indigo,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.list), label: 'All Questions'),
          BottomNavigationBarItem(icon: Icon(Icons.check_circle), label: 'Active'),
          BottomNavigationBarItem(icon: Icon(Icons.cancel), label: 'Inactive'),
          BottomNavigationBarItem(icon: Icon(Icons.analytics), label: 'Analytics'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'My Profile'),
        ],
      ),
      floatingActionButton: _selectedIndex != 3 && _selectedIndex != 4
          ? FloatingActionButton.extended(
        onPressed: () => _showCreateQuestionDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Question'),
        backgroundColor: Colors.indigo,
      )
          : null,
    );
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return _buildAllQuestionsTab();
      case 1:
        return _buildFilteredQuestionsTab(true);
      case 2:
        return _buildFilteredQuestionsTab(false);
      case 3:
        return _buildAnalyticsTab();
      case 4:
        return _buildProfileTab();
      default:
        return _buildAllQuestionsTab();
    }
  }

  Widget _buildAllQuestionsTab() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: Colors.grey.shade50,
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search questions...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _filterType,
                      decoration: InputDecoration(
                        labelText: 'Type',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      items: ['All', ...inputTypes].map((type) =>
                          DropdownMenuItem(value: type, child: Text(type == 'All' ? 'All Types' : type.toUpperCase()))
                      ).toList(),
                      onChanged: (v) => setState(() => _filterType = v!),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _filterStatus,
                      decoration: InputDecoration(
                        labelText: 'Status',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      items: ['All', 'Active', 'Inactive'].map((status) =>
                          DropdownMenuItem(value: status, child: Text(status))
                      ).toList(),
                      onChanged: (v) => setState(() => _filterStatus = v!),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_filteredQuestions.length} Questions',
                style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w500),
              ),
              Text(
                'Total: ${dailyQuestions.length}',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: _filteredQuestions.isEmpty
              ? _buildEmptyState()
              : ReorderableListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _filteredQuestions.length,
            onReorder: (oldIndex, newIndex) async {
              if (newIndex > oldIndex) newIndex--;
              final item = _filteredQuestions.removeAt(oldIndex);
              _filteredQuestions.insert(newIndex, item);
              for (int i = 0; i < dailyQuestions.length; i++) {
                final q = dailyQuestions[i];
                final filteredIndex = _filteredQuestions.indexWhere((fq) => fq['D_Question_ID'] == q['D_Question_ID']);
                if (filteredIndex != -1) {
                  q['Display_Order'] = filteredIndex + 1;
                }
              }
              setState(() {});
              await _reorderQuestions();
            },
            itemBuilder: (context, index) {
              final q = _filteredQuestions[index];
              return _buildQuestionCard(q, index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilteredQuestionsTab(bool active) {
    final filtered = dailyQuestions.where((q) => active == (q['Is_Active'] ?? true)).toList();
    return filtered.isEmpty
        ? Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            active ? Icons.check_circle_outline : Icons.cancel_outlined,
            size: 64,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            active ? 'No active questions' : 'No inactive questions',
            style: TextStyle(color: Colors.grey.shade600),
          ),
        ],
      ),
    )
        : ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      itemBuilder: (context, index) => _buildQuestionCard(filtered[index], index),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.question_answer, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            'No questions found',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap + Add Question to create your first daily question',
            style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(dynamic q, int index) {
    final bool isActive = q['Is_Active'] ?? true;
    final Color typeColor = _getInputTypeColor(q['Input_Type']);
    final bool hasParent = q['Parent_Question_ID'] != null;
    final bool hasOptions = q['Options_JSON'] != null && (q['Options_JSON'] as Map).isNotEmpty;

    return Card(
      key: ValueKey(q['D_Question_ID']),
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isActive ? BorderSide.none : BorderSide(color: Colors.grey.shade300, width: 1),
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
          q['Question_Text'] ?? 'Untitled Question',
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
                if (q['Created_At'] != null) _buildDetailRow('Created', _formatDate(q['Created_At'])),
                if (q['Updated_At'] != null) _buildDetailRow('Updated', _formatDate(q['Updated_At'])),
                const SizedBox(height: 12),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _toggleQuestionActive(q['D_Question_ID'], !isActive),
                      icon: Icon(isActive ? Icons.cancel : Icons.check_circle, size: 18, color: isActive ? Colors.orange : Colors.green),
                      label: Text(isActive ? 'Deactivate' : 'Activate', style: TextStyle(fontSize: 12, color: isActive ? Colors.orange : Colors.green)),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => _showEditQuestionDialog(q),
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
          SizedBox(
            width: 110,
            child: Text('$label:', style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? isoDate) {
    if (isoDate == null) return 'N/A';
    try {
      final date = DateTime.parse(isoDate);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return isoDate;
    }
  }

  Color _getInputTypeColor(String? type) {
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

  Widget _buildProfileTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundColor: Colors.indigo,
            child: Text(
              widget.userName.substring(0, 1).toUpperCase(),
              style: const TextStyle(fontSize: 40, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 16),
          Text(widget.userName, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              widget.userRole.toUpperCase(),
              style: TextStyle(fontSize: 12, color: Colors.indigo.shade700, fontWeight: FontWeight.bold),
            ),
          ),
          if (widget.department != null) ...[
            const SizedBox(height: 8),
            Text(widget.department!, style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
          ],
          const SizedBox(height: 24),
          _buildProfileStatCard('Total Questions', '${dailyQuestions.length}', Icons.question_answer, Colors.indigo),
          _buildProfileStatCard('Active Questions', '${dailyQuestions.where((q) => q['Is_Active'] == true).length}', Icons.check_circle, Colors.green),
          _buildProfileStatCard('Inactive Questions', '${dailyQuestions.where((q) => q['Is_Active'] == false).length}', Icons.cancel, Colors.red),
          _buildProfileStatCard('My Questions', '${dailyQuestions.where((q) => q['Created_By_ID'].toString() == widget.userId).length}', Icons.person, Colors.orange),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileStatCard(String title, String value, IconData icon, Color color) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        subtitle: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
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
          ElevatedButton.icon(
            onPressed: _loadDailyQuestions,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreateQuestionDialog() async {
    final questionController = TextEditingController();
    final targetCustomController = TextEditingController();
    final showWhenController = TextEditingController();
    final optionsTextController = TextEditingController();

    String inputType = 'slider';
    String targetColumn = 'Mood_Score';
    int displayOrder = dailyQuestions.isEmpty ? 1 : (dailyQuestions.map((q) => q['Display_Order'] ?? 0).reduce((a, b) => a > b ? a : b) + 1);
    int? parentQuestionId;
    Map<String, dynamic> optionsJson = {};

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.add_circle, color: Colors.indigo),
              SizedBox(width: 8),
              Text('Add Daily Question'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: questionController,
                  decoration: const InputDecoration(
                    labelText: 'Question Text *',
                    hintText: 'e.g., How did you sleep last night?',
                    prefixIcon: Icon(Icons.help_outline),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: inputType,
                  decoration: const InputDecoration(
                    labelText: 'Input Type *',
                    prefixIcon: Icon(Icons.input),
                    border: OutlineInputBorder(),
                  ),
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
                  decoration: const InputDecoration(
                    labelText: 'Target Column *',
                    prefixIcon: Icon(Icons.storage),
                    hintText: 'Which database column this answer maps to',
                    border: OutlineInputBorder(),
                  ),
                  items: targetColumns.map((col) => DropdownMenuItem(value: col, child: Text(col))).toList(),
                  onChanged: (v) => setDialogState(() => targetColumn = v!),
                ),
                const SizedBox(height: 16),
                if (targetColumn == 'Custom')
                  TextField(
                    controller: targetCustomController,
                    decoration: const InputDecoration(
                      labelText: 'Custom Column Name *',
                      hintText: 'e.g., Custom_Exercise_Minutes',
                      prefixIcon: Icon(Icons.edit),
                      border: OutlineInputBorder(),
                    ),
                  ),
                if (targetColumn == 'Custom') const SizedBox(height: 16),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox')
                  TextField(
                    controller: optionsTextController,
                    decoration: const InputDecoration(
                      labelText: 'Options (comma separated) *',
                      hintText: 'e.g., Good, Fair, Poor, Terrible',
                      prefixIcon: Icon(Icons.list),
                      border: OutlineInputBorder(),
                      helperText: 'Each option will be stored as key:value pair',
                    ),
                    onChanged: (v) {
                      final items = v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                      optionsJson = {for (var item in items) item: item.toLowerCase().replaceAll(' ', '_')};
                    },
                  ),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox') const SizedBox(height: 16),
                TextField(
                  decoration: InputDecoration(
                    labelText: 'Display Order',
                    prefixIcon: const Icon(Icons.format_list_numbered),
                    border: const OutlineInputBorder(),
                    helperText: 'Order in which question appears to students',
                  ),
                  keyboardType: TextInputType.number,
                  controller: TextEditingController(text: '$displayOrder'),
                  onChanged: (v) => displayOrder = int.tryParse(v) ?? displayOrder,
                ),
                const SizedBox(height: 16),
                if (parentQuestions.isNotEmpty) ...[
                  DropdownButtonFormField<int?>(
                    value: parentQuestionId,
                    decoration: const InputDecoration(
                      labelText: 'Parent Question (Optional)',
                      prefixIcon: Icon(Icons.account_tree),
                      hintText: 'Show this question only when parent is answered',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('None - Always Show')),
                      ...parentQuestions.map<DropdownMenuItem<int?>>((q) {
                        final text = q['Question_Text']?.toString() ?? 'Question #${q['D_Question_ID']}';
                        final displayText = text.length > 40 ? '${text.substring(0, 40)}...' : text;
                        return DropdownMenuItem<int?>(
                          value: q['D_Question_ID'] as int,
                          child: Text('#${q['D_Question_ID']}: $displayText'),
                        );
                      }).toList(),
                    ],
                    onChanged: (v) => setDialogState(() => parentQuestionId = v),
                  ),
                  const SizedBox(height: 16),
                ],
                if (parentQuestionId != null)
                  TextField(
                    controller: showWhenController,
                    decoration: const InputDecoration(
                      labelText: 'Show When Value (Optional)',
                      hintText: 'e.g., yes, stressed, 5',
                      prefixIcon: Icon(Icons.visibility),
                      border: OutlineInputBorder(),
                      helperText: 'Show this question only when parent answer equals this value',
                    ),
                  ),
                if (parentQuestionId != null) const SizedBox(height: 16),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo),
              onPressed: questionController.text.trim().isNotEmpty &&
                  (targetColumn != 'Custom' || targetCustomController.text.trim().isNotEmpty)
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
              label: const Text('Save Question', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditQuestionDialog(dynamic question) async {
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
          title: const Row(
            children: [
              Icon(Icons.edit, color: Colors.orange),
              SizedBox(width: 8),
              Text('Edit Daily Question'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: questionController,
                  decoration: const InputDecoration(
                    labelText: 'Question Text *',
                    prefixIcon: Icon(Icons.help_outline),
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: inputType,
                  decoration: const InputDecoration(
                    labelText: 'Input Type *',
                    prefixIcon: Icon(Icons.input),
                    border: OutlineInputBorder(),
                  ),
                  items: inputTypes.map((type) => DropdownMenuItem(value: type, child: Text(type.toUpperCase()))).toList(),
                  onChanged: (v) => setDialogState(() => inputType = v!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: targetColumn,
                  decoration: const InputDecoration(
                    labelText: 'Target Column *',
                    prefixIcon: Icon(Icons.storage),
                    border: OutlineInputBorder(),
                  ),
                  items: targetColumns.map((col) => DropdownMenuItem(value: col, child: Text(col))).toList(),
                  onChanged: (v) => setDialogState(() => targetColumn = v!),
                ),
                const SizedBox(height: 16),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox')
                  TextField(
                    controller: optionsTextController,
                    decoration: const InputDecoration(
                      labelText: 'Options (comma separated)',
                      prefixIcon: Icon(Icons.list),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) {
                      final items = v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
                      optionsJson = {for (var item in items) item: item.toLowerCase().replaceAll(' ', '_')};
                    },
                  ),
                if (inputType == 'dropdown' || inputType == 'radio' || inputType == 'checkbox') const SizedBox(height: 16),
                TextField(
                  decoration: const InputDecoration(
                    labelText: 'Display Order',
                    prefixIcon: Icon(Icons.format_list_numbered),
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  controller: TextEditingController(text: '$displayOrder'),
                  onChanged: (v) => displayOrder = int.tryParse(v) ?? displayOrder,
                ),
                const SizedBox(height: 16),
                if (parentQuestions.isNotEmpty) ...[
                  DropdownButtonFormField<int?>(
                    value: parentQuestionId,
                    decoration: const InputDecoration(
                      labelText: 'Parent Question (Optional)',
                      prefixIcon: Icon(Icons.account_tree),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('None - Always Show')),
                      ...parentQuestions.where((q) => q['D_Question_ID'] != question['D_Question_ID']).map<DropdownMenuItem<int?>>((q) {
                        final text = q['Question_Text']?.toString() ?? 'Question #${q['D_Question_ID']}';
                        final displayText = text.length > 40 ? '${text.substring(0, 40)}...' : text;
                        return DropdownMenuItem<int?>(
                          value: q['D_Question_ID'] as int,
                          child: Text('#${q['D_Question_ID']}: $displayText'),
                        );
                      }).toList(),
                    ],
                    onChanged: (v) => setDialogState(() => parentQuestionId = v),
                  ),
                  const SizedBox(height: 16),
                ],
                if (parentQuestionId != null)
                  TextField(
                    controller: showWhenController,
                    decoration: const InputDecoration(
                      labelText: 'Show When Value',
                      prefixIcon: Icon(Icons.visibility),
                      border: OutlineInputBorder(),
                    ),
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
        Uri.parse('$baseUrl/api/daily-questions/create'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'question_text': questionText,
          'input_type': inputType,
          'target_column': targetColumn,
          'options_json': optionsJson,
          'display_order': displayOrder,
          'parent_question_id': parentQuestionId,
          'show_when_value': showWhenValue,
          'created_by': widget.userRole,
          'created_by_id': int.parse(widget.userId),
          'is_active': true,
        }),
      );

      if (response.statusCode == 201) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${data['message']}'), backgroundColor: Colors.indigo),
        );
        _loadDailyQuestions();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to create question')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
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
        Uri.parse('$baseUrl/api/daily-questions/$questionId'),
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${data['message']}'), backgroundColor: Colors.orange),
        );
        _loadDailyQuestions();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to update')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _toggleQuestionActive(int questionId, bool active) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/daily-questions/$questionId/toggle'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('✅ ${data['message']}'), backgroundColor: active ? Colors.green : Colors.orange),
        );
        _loadDailyQuestions();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _deleteQuestion(int questionId, String? questionText) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Question?'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Are you sure you want to delete this question?'),
            const SizedBox(height: 8),
            if (questionText != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('"$questionText"', style: const TextStyle(fontStyle: FontStyle.italic)),
              ),
            const SizedBox(height: 8),
            const Text(
              'This will deactivate the question. Students will no longer see it in daily check-ins.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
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
        final response = await http.delete(
          Uri.parse('$baseUrl/api/daily-questions/$questionId'),
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('🗑️ ${data['message']}'), backgroundColor: Colors.red),
          );
          _loadDailyQuestions();
        } else {
          final data = json.decode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(data['message'] ?? 'Failed to delete')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _reorderQuestions() async {
    try {
      final orders = dailyQuestions.map((q) => {
        'id': q['D_Question_ID'],
        'display_order': q['Display_Order'],
      }).toList();

      final response = await http.post(
        Uri.parse('$baseUrl/api/daily-questions/reorder'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'orders': orders}),
      );

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Order updated')),
        );
      }
    } catch (e) {
      debugPrint('Reorder error: $e');
    }
  }


  // ============================================================================
  // ANALYTICS TAB WITH BAR CHARTS
  // ============================================================================
  Widget _buildAnalyticsTab() {
    if (dailyQuestions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.analytics, size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No data to analyze', style: TextStyle(color: Colors.grey.shade600, fontSize: 16)),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // Summary Stats Row
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              _buildStatCard(
                'Total',
                dailyQuestions.length.toString(),
                Icons.question_answer,
                Colors.indigo,
              ),
              const SizedBox(width: 8),
              _buildStatCard(
                'Active',
                dailyQuestions.where((q) => q['Is_Active'] == true || q['Is_Active'] == 1).length.toString(),
                Icons.check_circle,
                Colors.green,
              ),
              const SizedBox(width: 8),
              _buildStatCard(
                'Inactive',
                dailyQuestions.where((q) => q['Is_Active'] != true && q['Is_Active'] != 1).length.toString(),
                Icons.cancel,
                Colors.orange,
              ),
              const SizedBox(width: 8),
              _buildStatCard(
                'Mine',
                dailyQuestions.where((q) => q['Created_By_ID'].toString() == widget.userId).length.toString(),
                Icons.person,
                Colors.purple,
              ),
            ],
          ),
        ),

        // Bar Graph 1: Input Type Distribution
        _buildInputTypeBarGraph(),

        // Bar Graph 2: Active vs Inactive
        _buildStatusBarGraph(),

        // Bar Graph 3: By Creator Role
        _buildRoleBarGraph(),
      ],
    );
  }

  // ============================================================================
  // BAR GRAPH 1: Question Distribution by Input Type
  // ============================================================================
  Widget _buildInputTypeBarGraph() {
    final Map<String, int> typeCounts = {};
    for (final q in dailyQuestions) {
      final type = q['Input_Type']?.toString() ?? 'Unknown';
      typeCounts[type] = (typeCounts[type] ?? 0) + 1;
    }

    final sortedTypes = typeCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final maxCount = sortedTypes.isEmpty ? 1 : sortedTypes.first.value;
    final barGroups = <BarChartGroupData>[];
    final colors = [
      Colors.blue, Colors.purple, Colors.teal, Colors.orange,
      Colors.green, Colors.pink, Colors.indigo, Colors.red,
    ];

    for (int i = 0; i < sortedTypes.length; i++) {
      final entry = sortedTypes[i];
      barGroups.add(
        BarChartGroupData(
          x: i,
          barRods: [
            BarChartRodData(
              toY: entry.value.toDouble(),
              color: colors[i % colors.length],
              width: 28,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(6),
                topRight: Radius.circular(6),
              ),
              backDrawRodData: BackgroundBarChartRodData(
                show: true,
                toY: maxCount.toDouble(),
                color: Colors.grey.shade100,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bar_chart, color: Colors.indigo.shade700, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Questions by Input Type',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.indigo.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${dailyQuestions.length} total questions',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 220,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (maxCount * 1.2).ceil().toDouble(),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => Colors.indigo.shade800,
                      tooltipRoundedRadius: 8,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final type = sortedTypes[groupIndex].key;
                        final count = sortedTypes[groupIndex].value;
                        return BarTooltipItem(
                          type.toUpperCase(),
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                          children: [
                            TextSpan(
                              text: '\n$count questions',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= sortedTypes.length) return const SizedBox.shrink();
                          final type = sortedTypes[index].key;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              type.substring(0, type.length > 6 ? 6 : type.length).toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          );
                        },
                        reservedSize: 36,
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          return Text(
                            value.toInt().toString(),
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                          );
                        },
                        reservedSize: 28,
                        interval: 1,
                      ),
                    ),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 1,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(
                        color: Colors.grey.shade200,
                        strokeWidth: 1,
                      );
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: barGroups,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: sortedTypes.asMap().entries.map((entry) {
                final i = entry.key;
                final type = entry.value.key;
                final count = entry.value.value;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: colors[i % colors.length],
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$type ($count)',
                      style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                    ),
                  ],
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // BAR GRAPH 2: Active vs Inactive Questions
  // ============================================================================
  Widget _buildStatusBarGraph() {
    final activeCount = dailyQuestions.where((q) => q['Is_Active'] == true || q['Is_Active'] == 1).length;
    final inactiveCount = dailyQuestions.length - activeCount;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.stacked_bar_chart, color: Colors.green.shade700, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Active vs Inactive',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 180,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (dailyQuestions.length * 1.2).ceil().toDouble(),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => Colors.grey.shade800,
                      tooltipRoundedRadius: 8,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final isActive = groupIndex == 0;
                        return BarTooltipItem(
                          isActive ? 'ACTIVE' : 'INACTIVE',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                          children: [
                            TextSpan(
                              text: '\n${rod.toY.toInt()} questions',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                            TextSpan(
                              text: '\n${((rod.toY / dailyQuestions.length) * 100).toStringAsFixed(1)}%',
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final labels = ['Active', 'Inactive'];
                          if (value.toInt() < 0 || value.toInt() >= labels.length) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              labels[value.toInt()],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: value.toInt() == 0 ? Colors.green.shade700 : Colors.red.shade700,
                              ),
                            ),
                          );
                        },
                        reservedSize: 36,
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          return Text(
                            value.toInt().toString(),
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                          );
                        },
                        reservedSize: 28,
                        interval: 1,
                      ),
                    ),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 1,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(color: Colors.grey.shade200, strokeWidth: 1);
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: [
                    BarChartGroupData(
                      x: 0,
                      barRods: [
                        BarChartRodData(
                          toY: activeCount.toDouble(),
                          color: Colors.green.shade500,
                          width: 50,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: dailyQuestions.length.toDouble(),
                            color: Colors.grey.shade100,
                          ),
                        ),
                      ],
                    ),
                    BarChartGroupData(
                      x: 1,
                      barRods: [
                        BarChartRodData(
                          toY: inactiveCount.toDouble(),
                          color: Colors.red.shade400,
                          width: 50,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: dailyQuestions.length.toDouble(),
                            color: Colors.grey.shade100,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildStatusLegendItem('Active', activeCount, Colors.green.shade500),
                const SizedBox(width: 24),
                _buildStatusLegendItem('Inactive', inactiveCount, Colors.red.shade400),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusLegendItem(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$label: $count',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade700),
        ),
      ],
    );
  }

  // ============================================================================
  // BAR GRAPH 3: Questions by Creator Role
  // ============================================================================
  Widget _buildRoleBarGraph() {
    final Map<String, int> roleCounts = {};
    for (final q in dailyQuestions) {
      final role = q['Created_By']?.toString() ?? 'Unknown';
      roleCounts[role] = (roleCounts[role] ?? 0) + 1;
    }

    final sortedRoles = roleCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final maxCount = sortedRoles.isEmpty ? 1 : sortedRoles.first.value;
    final roleColors = {
      'advisor': Colors.blue,
      'admin': Colors.purple,
      'professional': Colors.teal,
    };

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.groups, color: Colors.purple.shade700, size: 22),
                const SizedBox(width: 8),
                Text(
                  'Questions by Creator Role',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: (maxCount * 1.3).ceil().toDouble(),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => Colors.purple.shade800,
                      tooltipRoundedRadius: 8,
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final role = sortedRoles[groupIndex].key;
                        final count = sortedRoles[groupIndex].value;
                        return BarTooltipItem(
                          role.toUpperCase(),
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                          children: [
                            TextSpan(
                              text: '\n$count questions',
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= sortedRoles.length) return const SizedBox.shrink();
                          final role = sortedRoles[index].key;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              role.toUpperCase(),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: roleColors[role] ?? Colors.grey.shade700,
                              ),
                            ),
                          );
                        },
                        reservedSize: 36,
                      ),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (value, meta) {
                          if (value == 0) return const SizedBox.shrink();
                          return Text(
                            value.toInt().toString(),
                            style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                          );
                        },
                        reservedSize: 28,
                        interval: 1,
                      ),
                    ),
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: 1,
                    getDrawingHorizontalLine: (value) {
                      return FlLine(color: Colors.grey.shade200, strokeWidth: 1);
                    },
                  ),
                  borderData: FlBorderData(show: false),
                  barGroups: List.generate(sortedRoles.length, (i) {
                    final role = sortedRoles[i].key;
                    final count = sortedRoles[i].value;
                    return BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: count.toDouble(),
                          color: roleColors[role] ?? Colors.grey,
                          width: 40,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(8),
                            topRight: Radius.circular(8),
                          ),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: maxCount.toDouble(),
                            color: Colors.grey.shade100,
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ),
    );
  }

}