import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:fl_chart/fl_chart.dart';

class CalendarWidget extends StatefulWidget {
  final String aridNo;
  final String baseUrl;
  final double? height; // Optional fixed height
  final VoidCallback? onRefreshRequested; // ✅ ADD THIS

  const CalendarWidget({
    Key? key,
    required this.aridNo,
    required this.baseUrl,
    this.height = 320, // Default bounded height
    this.onRefreshRequested, // ✅ ADD THIS
  }) : super(key: key);

  @override
  State<CalendarWidget> createState() => _CalendarWidgetState();
}

class _CalendarWidgetState extends State<CalendarWidget> {
  DateTime selectedDate = DateTime.now();
  Map<String, dynamic> calendarData = {};
  bool isLoading = true;
  bool _isFetching = false;

  // Auto-detection alerts
  String? _alertMessage;
  Color _alertColor = Colors.orange;

  @override
  void initState() {
    super.initState();
    _fetchCalendarData();
  }
  @override
  void didUpdateWidget(covariant CalendarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.aridNo != oldWidget.aridNo) {
      _fetchCalendarData();
    }
  }

  // ✅ ADD THIS: public refresh method
  void refresh() {
    _fetchCalendarData();
  }

  int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.round();
    return double.tryParse(value.toString())?.round() ?? 0;
  }

  // Safe double conversion with NaN/Infinity check
  double _safeDouble(dynamic value) {
    if (value == null) return 0.0;
    double result = 0.0;
    if (value is int) result = value.toDouble();
    else if (value is double) result = value;
    else result = double.tryParse(value.toString()) ?? 0.0;

    if (result.isNaN || result.isInfinite) return 0.0;
    return result;
  }

  Future<void> _fetchCalendarData() async {
    if (_isFetching || widget.aridNo == 'Unknown') {
      if (mounted && widget.aridNo == 'Unknown') {
        setState(() => isLoading = false);
      }
      return;
    }

    _isFetching = true;

    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/api/calendar/${widget.aridNo}?month=${selectedDate.month}&year=${selectedDate.year}'),
      ).timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          final calendar = data['calendar'] ?? {};
          final alerts = _analyzePatterns(calendar);

          setState(() {
            calendarData = calendar;
            isLoading = false;
            _alertMessage = alerts['message'];
            _alertColor = alerts['color'];
          });
          return;
        }
      }

      setState(() {
        calendarData = {};
        isLoading = false;
        _alertMessage = null;
      });

    } catch (e) {
      if (mounted) {
        setState(() {
          calendarData = {};
          isLoading = false;
          _alertMessage = null;
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  Map<String, dynamic> _analyzePatterns(Map<String, dynamic> calendar) {
    if (calendar.isEmpty) return {'message': null, 'color': Colors.transparent};

    final sortedDates = calendar.keys.toList()..sort();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int criticalStreak = 0;
    int maxCriticalStreak = 0;
    DateTime? lastDate;
    int totalCritical = 0;
    int totalDays = 0;

    for (final dateStr in sortedDates) {
      final date = DateTime.parse(dateStr);
      if (date.isAfter(today)) continue;

      final data = calendar[dateStr];
      final status = (data['status'] ?? '').toString().toLowerCase();

      totalDays++;

      if (status == 'critical' || status == 'red') {
        criticalStreak++;
        totalCritical++;
        maxCriticalStreak = criticalStreak > maxCriticalStreak ? criticalStreak : maxCriticalStreak;
      } else {
        criticalStreak = 0;
      }

      lastDate = date;
    }

    int missedDays = 0;
    if (lastDate != null) {
      missedDays = today.difference(lastDate).inDays;
    }

    if (maxCriticalStreak >= 3) {
      return {
        'message': '⚠️ Critical: $maxCriticalStreak consecutive high-risk days',
        'color': Colors.red.shade800,
      };
    } else if (missedDays >= 5) {
      return {
        'message': '⚠️ Alert: $missedDays days without check-in',
        'color': Colors.orange.shade800,
      };
    } else if (totalDays > 0 && totalCritical / totalDays > 0.5 && totalDays > 3) {
      return {
        'message': '⚠️ Warning: ${(totalCritical / totalDays * 100).round()}% days critical',
        'color': Colors.orange.shade700,
      };
    }

    return {'message': null, 'color': Colors.transparent};
  }

  void _changeMonth(int delta) {
    setState(() {
      selectedDate = DateTime(
        selectedDate.year,
        selectedDate.month + delta,
        1,
      );
      isLoading = true;
      _alertMessage = null;
    });
    _fetchCalendarData();
  }

  Color _getRecoveryColor(String? status) {
    final s = status?.trim().toLowerCase();

    switch (s) {
      case 'green':
      case 'good':
        return const Color(0xFF4CAF50);
      case 'lightgreen':
      case 'better':
        return const Color(0xFF81C784);
      case 'yellow':
      case 'same':
        return const Color(0xFFFFD54F);
      case 'orange':
      case 'worse':
        return const Color(0xFFFFB74D);
      case 'red':
      case 'critical':
        return const Color(0xFFE57373);
      default:
        return Colors.grey.shade800;
    }
  }
  void _showDayDetails(DateTime date, Map<String, dynamic> data) {
    showDialog(
      context: context,
      builder: (_) {
        return Dialog(
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('dd MMM yyyy').format(date),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                // ✅ FIX: Add .toString() to all numeric values
                _infoRow("Mood Level", (data['mood'] ?? 0).toString()),
                _infoRow("Stress", "${_toInt(data['stress'])}%"),
                _infoRow("Anxiety", "${_toInt(data['anxiety'])}%"),
                _infoRow("Depression", "${_toInt(data['depression'])}%"),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: _getRecoveryColor(data['status']),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    (data['status_text'] ?? data['status'] ?? 'Normal').toString(),
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    child: const Text("Close"),
                    onPressed: () => Navigator.pop(context),
                  ),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  void _showNoDataDialog(DateTime date, String message) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: const Color(0xFF1E1E1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                DateFormat('dd MMM yyyy').format(date),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              const Icon(Icons.event_busy, color: Colors.orange, size: 40),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 14),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("OK"),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(color: Colors.white70)),
          Text(value,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  // ✅ FIXED: Weekly indicator with overflow protection
  Widget _buildWeeklyIndicator() {
    final now = DateTime.now();
    final weekData = <Map<String, dynamic>>[];

    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final dateKey = DateFormat('yyyy-MM-dd').format(date);
      final data = calendarData[dateKey];

      if (data != null) {
        final wellness = _safeDouble(data['wellness_score']);
        if (wellness >= 0 && wellness <= 100) {
          weekData.add({
            'day': DateFormat('E').format(date)[0],
            'wellness': wellness,
          });
        }
      }
    }

    // No data
    if (weekData.isEmpty) {
      return Container(
        height: 32,
        margin: const EdgeInsets.only(bottom: 4, left: 8, right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            const Icon(Icons.trending_up, color: Colors.white54, size: 16),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'No data: Complete daily check-in',
                style: TextStyle(color: Colors.white54, fontSize: 11),
              ),
            ),
          ],
        ),
      );
    }

    // Single day - no chart
    if (weekData.length == 1) {
      final wellness = weekData.first['wellness'] as double;
      return Container(
        height: 32,
        margin: const EdgeInsets.only(bottom: 4, left: 8, right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(
              Icons.favorite,
              color: wellness > 70 ? Colors.green : wellness > 40 ? Colors.orange : Colors.red,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '1 day: ${wellness.round()}/100. Check in tomorrow!',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ),
          ],
        ),
      );
    }

    // 2+ days - show chart
    return Container(
      height: 40,
      margin: const EdgeInsets.only(bottom: 4, left: 8, right: 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A2A),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                minY: 0,
                maxY: 100,
                lineBarsData: [
                  LineChartBarData(
                    spots: weekData.asMap().entries.map((e) {
                      final val = e.value['wellness'] as double;
                      return FlSpot(e.key.toDouble(), val.clamp(0.0, 100.0));
                    }).toList(),
                    isCurved: true,
                    color: _getTrendColor(weekData),
                    barWidth: 2,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: _getTrendColor(weekData).withAlpha(20),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // ✅ FIXED: Compact indicator with FittedBox and min size
          Container(
            width: 40,
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min, // ✅ KEY FIX
                children: [
                  Text(
                    _getTrendLabel(weekData),
                    style: TextStyle(
                      color: _getTrendColor(weekData),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      height: 1.0, // ✅ Tight line height
                    ),
                  ),
                  Text(
                    '${weekData.last['wellness'].round()}',
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 9,
                      height: 1.0, // ✅ Tight line height
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getTrendColor(List<Map<String, dynamic>> weekData) {
    if (weekData.length < 2) return Colors.grey;
    final first = weekData.first['wellness'] as double;
    final last = weekData.last['wellness'] as double;
    if (last > first) return const Color(0xFF4CAF50);
    if (last < first) return const Color(0xFFE57373);
    return const Color(0xFFFFD54F);
  }

  String _getTrendLabel(List<Map<String, dynamic>> weekData) {
    if (weekData.length < 2) return 'Start';
    final first = (weekData.first['wellness'] as double).round();
    final last = (weekData.last['wellness'] as double).round();
    final diff = last - first;
    if (diff > 5) return '+$diff%';
    if (diff < -5) return '$diff%';
    return '→';
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return SizedBox(
        height: widget.height,
        child: _buildSkeleton(),
      );
    }

    // ✅ FIXED: Bounded height container - no LayoutBuilder with infinite constraints
    return SizedBox(
      height: widget.height,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Alert banner
          if (_alertMessage != null)
            Container(
              width: double.infinity,
              height: 28,
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: _alertColor,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 14),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _alertMessage!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

          // Weekly indicator (fixed height)
          SizedBox(
            height: 36,
            child: _buildWeeklyIndicator(),
          ),

          // Calendar (fills remaining space with Expanded)
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 10, color: Colors.white70),
                            const SizedBox(width: 4),
                            const Text(
                              'Recovery',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            _iconBtn(Icons.chevron_left, () => _changeMonth(-1)),
                            Text(
                              DateFormat('MMM yyyy').format(selectedDate),
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            _iconBtn(Icons.chevron_right, () => _changeMonth(1)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: _buildGrid(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 1, 8, 4),
                    child: _buildLegend(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Icon(icon, size: 12, color: Colors.white70),
      ),
    );
  }

  Widget _buildSkeleton() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Center(
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildGrid() {
    final daysInMonth = DateUtils.getDaysInMonth(selectedDate.year, selectedDate.month);
    final firstWeekday = DateTime(selectedDate.year, selectedDate.month, 1).weekday;
    final offset = firstWeekday == 7 ? 0 : firstWeekday - 1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: ['M','T','W','T','F','S','S'].map((d) => Expanded(
            child: Center(
              child: Text(
                d,
                style: const TextStyle(
                  fontSize: 7,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
            ),
          )).toList(),
        ),
        const SizedBox(height: 1),
        ...List.generate(6, (week) => Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: Row(
              children: List.generate(7, (day) {
                final dayNum = week * 7 + day - offset + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const Expanded(child: SizedBox());
                }

                final dateKey = DateFormat('yyyy-MM-dd').format(
                  DateTime(selectedDate.year, selectedDate.month, dayNum),
                );

                final rawData = calendarData[dateKey];
                final data = rawData is Map<String, dynamic> ? rawData : null;

                final hasData = data != null;

                Color color = hasData
                    ? _getRecoveryColor(data['status'])
                    : Colors.grey.shade800;

                final now = DateTime.now();
                final isToday = now.year == selectedDate.year &&
                    now.month == selectedDate.month &&
                    now.day == dayNum;

                if (isToday) {
                  color = color.withAlpha((color.a * 230).toInt());
                }

                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      final tappedDate = DateTime(selectedDate.year, selectedDate.month, dayNum);
                      final today = DateTime.now();

                      if (tappedDate.isAfter(DateTime(today.year, today.month, today.day))) {
                        _showNoDataDialog(tappedDate, "This day has not occurred yet");
                        return;
                      }

                      if (!hasData && tappedDate.year == today.year &&
                          tappedDate.month == today.month &&
                          tappedDate.day == today.day) {
                        _showNoDataDialog(tappedDate, "You haven't completed today's check-in yet");
                        return;
                      }

                      if (!hasData) {
                        _showNoDataDialog(tappedDate, "No check-in recorded for this day");
                        return;
                      }

                      _showDayDetails(tappedDate, data);
                    },
                    child: Container(
                      margin: const EdgeInsets.all(0.5),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                        border: isToday
                            ? Border.all(color: Colors.white, width: 1)
                            : null,
                      ),
                      child: Center(
                        child: Text(
                          '$dayNum',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        )),
      ],
    );
  }

  Widget _buildLegend() {
    final items = [
      ('G', const Color(0xFF4CAF50)),
      ('B', const Color(0xFF81C784)),
      ('S', const Color(0xFFFFD54F)),
      ('W', const Color(0xFFFFB74D)),
      ('C', const Color(0xFFE57373)),
    ];

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: items.map((item) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                color: item.$2,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
            const SizedBox(width: 1),
            Text(
              item.$1,
              style: const TextStyle(
                fontSize: 6,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      )).toList(),
    );
  }
}