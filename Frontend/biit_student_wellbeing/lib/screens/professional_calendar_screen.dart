import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'session_feedback_screen.dart';

class ProfessionalCalendarScreen extends StatefulWidget {
  final int professionalId;
  final String professionalName;

  const ProfessionalCalendarScreen({
    super.key,
    required this.professionalId,
    required this.professionalName,
  });

  @override
  State<ProfessionalCalendarScreen> createState() => _ProfessionalCalendarScreenState();
}

class _ProfessionalCalendarScreenState extends State<ProfessionalCalendarScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  DateTime _selectedDate = DateTime.now();
  DateTime _focusedMonth = DateTime.now();
  List<dynamic> allSlots = [];
  Map<String, List<dynamic>> slotsByDate = {};
  bool isLoading = true;
  String? errorMessage;

  int totalSlots = 0;
  int bookedCount = 0;
  int availableCount = 0;
  int completedCount = 0;

  @override
  void initState() {
    super.initState();
    _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    setState(() => isLoading = true);

    final startDate = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final endDate = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0);

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/professional/schedule/${widget.professionalId}')
            .replace(queryParameters: {
          'start_date': _formatDateParam(startDate),
          'end_date': _formatDateParam(endDate),
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            allSlots = data['slots'] ?? [];
            slotsByDate = Map<String, List<dynamic>>.from(
                data['schedule_by_date']?.map((k, v) => MapEntry(k, List<dynamic>.from(v))) ?? {}
            );

            final stats = data['stats'] ?? {};
            totalSlots = stats['total_slots'] ?? 0;
            bookedCount = stats['booked'] ?? 0;
            availableCount = stats['available'] ?? 0;
            completedCount = stats['completed'] ?? 0;

            isLoading = false;
          });
        }
      } else {
        setState(() {
          errorMessage = 'Failed to load schedule';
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

  String _formatDateParam(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Schedule & Calendar'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadSchedule,
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _showAddSlotDialog,
            tooltip: 'Add Availability',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : Column(
        children: [
          _buildMonthHeader(),
          _buildStatsRow(),
          _buildCalendarGrid(),
          const Divider(),
          Expanded(
            child: _buildSelectedDateSlots(),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () {
              setState(() {
                _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
                _loadSchedule();
              });
            },
          ),
          Text(
            '${_getMonthName(_focusedMonth.month)} ${_focusedMonth.year}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () {
              setState(() {
                _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
                _loadSchedule();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          _buildStatChip('Booked', bookedCount, Colors.red),
          const SizedBox(width: 8),
          _buildStatChip('Available', availableCount, Colors.green),
          const SizedBox(width: 8),
          _buildStatChip('Completed', completedCount, Colors.blue),
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: color.withOpacity(0.8)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarGrid() {
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final firstWeekday = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday % 7;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: const [
              Text('Sun', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Text('Mon', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Text('Tue', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Text('Wed', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Text('Thu', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Text('Fri', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              Text('Sat', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 8),
          ..._buildCalendarRows(daysInMonth, firstWeekday),
        ],
      ),
    );
  }

  List<Widget> _buildCalendarRows(int daysInMonth, int firstWeekday) {
    List<Widget> rows = [];
    List<Widget> currentRow = [];

    for (int i = 0; i < firstWeekday; i++) {
      currentRow.add(const Expanded(child: SizedBox()));
    }

    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(_focusedMonth.year, _focusedMonth.month, day);
      final dateKey = _formatDateParam(date);
      final daySlots = slotsByDate[dateKey] ?? [];

      final hasBooked = daySlots.any((s) => s['Slot_Type'] == 'Booked');
      final hasAvailable = daySlots.any((s) => s['Slot_Type'] == 'Available');
      final hasCompleted = daySlots.any((s) => s['Slot_Type'] == 'Completed');
      final isSelected = _isSameDay(date, _selectedDate);
      final isToday = _isSameDay(date, DateTime.now());

      Color? dotColor;
      if (hasBooked) dotColor = Colors.red;
      else if (hasAvailable) dotColor = Colors.green;
      else if (hasCompleted) dotColor = Colors.blue;

      currentRow.add(
        Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _selectedDate = date),
            child: Container(
              margin: const EdgeInsets.all(2),
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: isSelected ? Colors.purple : (isToday ? Colors.purple.shade50 : null),
                borderRadius: BorderRadius.circular(8),
                border: isToday ? Border.all(color: Colors.purple) : null,
              ),
              child: Column(
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontWeight: isSelected || isToday ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (dotColor != null)
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );

      if ((day + firstWeekday) % 7 == 0 || day == daysInMonth) {
        while (currentRow.length < 7) {
          currentRow.add(const Expanded(child: SizedBox()));
        }
        rows.add(Row(children: currentRow));
        currentRow = [];
      }
    }

    return rows;
  }

  Widget _buildSelectedDateSlots() {
    final dateKey = _formatDateParam(_selectedDate);
    final daySlots = slotsByDate[dateKey] ?? [];

    if (daySlots.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_available, size: 48, color: Colors.grey.shade300),
            const SizedBox(height: 8),
            Text(
              'No slots for ${_selectedDate.day}/${_selectedDate
                  .month}/${_selectedDate.year}',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
            const SizedBox(height: 4),
            ElevatedButton.icon(
              onPressed: _showAddSlotDialog,
              icon: const Icon(Icons.add, size: 16),
              label: const Text(
                  'Add Availability', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: daySlots.length,
      itemBuilder: (context, index) {
        final slot = daySlots[index];
        return _buildSlotCard(slot);
      },
    );
  }

  Widget _buildSlotCard(dynamic slot) {
    final slotType = slot['Slot_Type'] ?? 'Available';
    final Color typeColor = _getSlotTypeColor(slotType);
    final bool isBooked = slotType == 'Booked';
    final bool isCompleted = slotType == 'Completed';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: isBooked ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isBooked
            ? const BorderSide(color: Colors.red, width: 1.5)
            : BorderSide.none,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: typeColor.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: Text(
              '${slot['Start_Time']}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: typeColor,
              ),
            ),
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                isBooked
                    ? (slot['Student_Name'] ?? 'Student')
                    : (isCompleted ? 'Completed Session' : 'Available Slot'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: typeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: typeColor.withOpacity(0.3)),
              ),
              child: Text(
                slotType,
                style: TextStyle(fontSize: 11, color: typeColor, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('${slot['Start_Time']} - ${slot['End_Time']}'),
            if (isBooked && slot['Issue_Category'] != null)
              Text('Issue: ${slot['Issue_Category']}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            if (isBooked && slot['Urgency_Level'] != null)
              Text('Urgency: ${slot['Urgency_Level']}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            if (slot['Session_Notes'] != null && slot['Session_Notes'].toString().isNotEmpty)
              Text('Notes: ${slot['Session_Notes']}',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic)),
          ],
        ),
        trailing: _buildSlotActions(slot),
      ),
    );
  }

  Widget? _buildSlotActions(dynamic slot) {
    final slotType = slot['Slot_Type'] ?? 'Available';

    if (slotType == 'Booked') {
      return PopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'complete') {
            _completeSession(slot);
          } else if (value == 'cancel') {
            _cancelSlot(slot['Schedule_ID']);
          } else if (value == 'feedback') {
            _writeFeedback(slot);
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'complete', child: Row(
            children: [Icon(Icons.check_circle, color: Colors.green), SizedBox(width: 8), Text('Mark Complete')],
          )),
          const PopupMenuItem(value: 'feedback', child: Row(
            children: [Icon(Icons.note_add, color: Colors.purple), SizedBox(width: 8), Text('Write Feedback')],
          )),
          const PopupMenuItem(value: 'cancel', child: Row(
            children: [Icon(Icons.cancel, color: Colors.red), SizedBox(width: 8), Text('Cancel Slot')],
          )),
        ],
      );
    } else if (slotType == 'Available') {
      return IconButton(
        icon: const Icon(Icons.delete_outline, color: Colors.grey),
        onPressed: () => _cancelSlot(slot['Schedule_ID']),
        tooltip: 'Remove slot',
      );
    }
    return null;
  }

  Color _getSlotTypeColor(String type) {
    switch (type.toLowerCase()) {
      case 'booked':
        return Colors.red;
      case 'available':
        return Colors.green;
      case 'completed':
        return Colors.blue;
      case 'blocked':
        return Colors.grey;
      case 'cancelled':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  Future<void> _showAddSlotDialog() async {
    TimeOfDay? startTime;
    TimeOfDay? endTime;
    bool recurring = false;
    DateTime? recurringUntil;
    final notesController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.add_circle, color: Colors.purple),
              SizedBox(width: 8),
              Text('Add Availability Slot'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('Date'),
                  subtitle: Text(
                    '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                  ),
                  leading: const Icon(Icons.calendar_today),
                ),
                ListTile(
                  title: const Text('Start Time'),
                  subtitle: Text(startTime != null
                      ? '${startTime!.hour.toString().padLeft(2, '0')}:${startTime!.minute.toString().padLeft(2, '0')}'
                      : 'Tap to select'),
                  trailing: const Icon(Icons.access_time),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.now(),
                    );
                    if (time != null) setDialogState(() => startTime = time);
                  },
                ),
                ListTile(
                  title: const Text('End Time'),
                  subtitle: Text(endTime != null
                      ? '${endTime!.hour.toString().padLeft(2, '0')}:${endTime!.minute.toString().padLeft(2, '0')}'
                      : 'Tap to select'),
                  trailing: const Icon(Icons.access_time),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: startTime ?? TimeOfDay.now(),
                    );
                    if (time != null) setDialogState(() => endTime = time);
                  },
                ),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(
                    labelText: 'Notes (Optional)',
                    hintText: 'e.g., Online session, in-person at clinic',
                  ),
                ),
                SwitchListTile(
                  title: const Text('Recurring Weekly'),
                  subtitle: const Text('Repeat this slot every week'),
                  value: recurring,
                  onChanged: (v) => setDialogState(() => recurring = v),
                ),
                if (recurring)
                  ListTile(
                    title: const Text('Recurring Until'),
                    subtitle: Text(recurringUntil != null
                        ? '${recurringUntil!.day}/${recurringUntil!.month}/${recurringUntil!.year}'
                        : 'Tap to select end date'),
                    trailing: const Icon(Icons.calendar_today),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate.add(const Duration(days: 30)),
                        firstDate: _selectedDate,
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                      );
                      if (date != null) setDialogState(() => recurringUntil = date);
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
              onPressed: startTime != null && endTime != null
                  ? () async {
                Navigator.pop(context);
                await _createSlot(
                  slotDate: _selectedDate,
                  startTime: startTime!,
                  endTime: endTime!,
                  notes: notesController.text,
                  recurring: recurring,
                  recurringUntil: recurringUntil,
                );
              }
                  : null,
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text('Add Slot', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createSlot({
    required DateTime slotDate,
    required TimeOfDay startTime,
    required TimeOfDay endTime,
    required String notes,
    required bool recurring,
    DateTime? recurringUntil,
  }) async {
    setState(() => isLoading = true);

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/professional/schedule'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'professional_id': widget.professionalId,
          'slot_date': _formatDateParam(slotDate),
          'start_time': '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}',
          'end_time': '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}',
          'slot_type': 'Available',
          'session_notes': notes.isNotEmpty ? notes : null,
          'recurring_weekly': recurring,
          if (recurringUntil != null) 'recurring_until': _formatDateParam(recurringUntil),
        }),
      );

      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Availability slot added'), backgroundColor: Colors.green),
        );
        _loadSchedule();
      } else {
        final data = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(data['message'] ?? 'Failed to add slot')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _cancelSlot(int scheduleId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Slot?'),
        content: const Text('This will remove the availability slot. If booked, the student will be notified.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Remove', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final response = await http.delete(
          Uri.parse('$baseUrl/api/professional/schedule/$scheduleId'),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Slot removed'), backgroundColor: Colors.orange),
          );
          _loadSchedule();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _completeSession(dynamic slot) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Complete Session?'),
        content: const Text('Mark this session as completed. You can write feedback afterwards.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Complete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final response = await http.put(
          Uri.parse('$baseUrl/api/professional/schedule/${slot['Schedule_ID']}'),
          headers: {'Content-Type': 'application/json'},
          body: json.encode({'slot_type': 'Completed'}),
        );

        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Session marked as completed'), backgroundColor: Colors.green),
          );

          if (slot['External_Ref_ID'] != null && slot['Student_ARID_No'] != null) {
            _writeFeedback(slot);
          } else {
            _loadSchedule();
          }
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  void _writeFeedback(dynamic slot) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SessionFeedbackScreen(
          externalRefId: slot['External_Ref_ID'],
          professionalId: widget.professionalId,
          studentAridNo: slot['Student_ARID_No'],
          studentName: slot['Student_Name'] ?? 'Unknown Student',
        ),
      ),
    ).then((result) {
      if (result == true) _loadSchedule();
    });
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text(errorMessage!),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadSchedule,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  String _getMonthName(int month) {
    const months = ['', 'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'];
    return months[month];
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}