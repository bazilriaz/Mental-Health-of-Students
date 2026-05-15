import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math';

class DailyReportComparisonScreen extends StatefulWidget {
  final String aridNo;
  final String studentName;
  final String baseUrl;

  const DailyReportComparisonScreen({
    super.key,
    required this.aridNo,
    required this.studentName,
    required this.baseUrl,
  });

  @override
  State<DailyReportComparisonScreen> createState() => _DailyReportComparisonScreenState();
}

class _DailyReportComparisonScreenState extends State<DailyReportComparisonScreen> {
  List<dynamic> dailyCheckins = [];
  bool isLoading = true;
  String? errorMessage;
  int selectedDays = 3; // Default compare last 3 days

  @override
  void initState() {
    super.initState();
    _fetchDailyCheckins();
  }

  Future<void> _fetchDailyCheckins() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final response = await http
          .get(Uri.parse('${widget.baseUrl}/api/daily-checkins/${widget.aridNo}'))
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final List<dynamic> allCheckins = data is List ? data : [];

        // Sort by date descending (newest first)
        allCheckins.sort((a, b) {
          final dateA = DateTime.tryParse(a['Checkin_Date']?.toString() ?? '') ?? DateTime(2000);
          final dateB = DateTime.tryParse(b['Checkin_Date']?.toString() ?? '') ?? DateTime(2000);
          return dateB.compareTo(dateA);
        });

        setState(() {
          dailyCheckins = allCheckins;
          isLoading = false;
        });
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

  List<dynamic> getFilteredCheckins() {
    return dailyCheckins.take(selectedDays).toList();
  }

  double _parseDouble(dynamic value, {double defaultValue = 0.0}) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Unknown';
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final today = DateTime(now.year, now.month, now.day);
      final checkinDate = DateTime(date.year, date.month, date.day);

      String dayLabel;
      if (checkinDate == today) {
        dayLabel = 'Today';
      } else if (checkinDate == yesterday) {
        dayLabel = 'Yesterday';
      } else {
        dayLabel = '${date.day}/${date.month}';
      }
      return dayLabel;
    } catch (e) {
      return dateStr;
    }
  }

  Color _getMetricColor(String metric) {
    switch (metric.toLowerCase()) {
      case 'stress':
        return Colors.orange;
      case 'anxiety':
        return Colors.blue;
      case 'depression':
        return Colors.purple;
      case 'mood':
        return Colors.green;
      case 'sleep':
        return Colors.indigo;
      default:
        return Colors.teal;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.teal,
        elevation: 0,
        title: const Text(
          'Daily Report Comparison',
          style: TextStyle(color: Colors.white),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _fetchDailyCheckins,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.teal))
          : errorMessage != null
          ? _buildErrorWidget()
          : dailyCheckins.isEmpty
          ? _buildEmptyWidget()
          : _buildComparisonContent(),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text(errorMessage!, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _fetchDailyCheckins,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.calendar_today, color: Colors.grey.shade400, size: 64),
          const SizedBox(height: 16),
          const Text(
            'No Daily Check-ins Yet',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Complete daily check-ins to see comparisons',
            style: TextStyle(color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonContent() {
    final filtered = getFilteredCheckins();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Card
          _buildHeaderCard(filtered),
          const SizedBox(height: 20),

          // Day Selector
          _buildDaySelector(),
          const SizedBox(height: 20),

          // Summary Stats Cards
          _buildSummaryCards(filtered),
          const SizedBox(height: 24),

          // Pie Charts Section
          _buildPieChartsSection(filtered),
          const SizedBox(height: 24),

          // Bar Charts Section
          _buildBarChartsSection(filtered),
          const SizedBox(height: 24),

          // Trend Analysis
          _buildTrendAnalysis(filtered),
          const SizedBox(height: 24),

          // Detailed Comparison Table
          _buildDetailedTable(filtered),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(List<dynamic> checkins) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.teal.shade400, Colors.teal.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.teal.shade200,
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.compare_arrows,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, ${widget.studentName}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Comparing ${checkins.length} day${checkins.length > 1 ? 's' : ''} of daily check-ins',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDaySelector() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          _buildDayChip('Last 2 Days', 2),
          _buildDayChip('Last 3 Days', 3),
          _buildDayChip('Last 5 Days', 5),
          _buildDayChip('Last 7 Days', 7),
        ],
      ),
    );
  }

  Widget _buildDayChip(String label, int days) {
    final isSelected = selectedDays == days;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => selectedDays = days),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.teal : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCards(List<dynamic> checkins) {
    if (checkins.isEmpty) return const SizedBox.shrink();

    // Calculate averages
    double avgMood = 0, avgSleep = 0, avgStress = 0;
    for (var c in checkins) {
      avgMood += _parseDouble(c['Mood_Score'], defaultValue: 5);
      avgSleep += _parseDouble(c['Sleep_Hours'], defaultValue: 7);
      avgStress += _parseDouble(c['Stress_Level'], defaultValue: 5);
    }
    avgMood /= checkins.length;
    avgSleep /= checkins.length;
    avgStress /= checkins.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Average Metrics',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildMetricCard('Avg Mood', avgMood.toStringAsFixed(1), '/10', Colors.green, Icons.sentiment_satisfied)),
            const SizedBox(width: 8),
            Expanded(child: _buildMetricCard('Avg Sleep', avgSleep.toStringAsFixed(1), 'h', Colors.indigo, Icons.bedtime)),
            const SizedBox(width: 8),
            Expanded(child: _buildMetricCard('Avg Stress', avgStress.toStringAsFixed(1), '/10', Colors.orange, Icons.psychology)),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard(String label, String value, String unit, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            unit,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }

  // ==================== PIE CHARTS SECTION ====================
  Widget _buildPieChartsSection(List<dynamic> checkins) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.pie_chart, color: Colors.teal.shade700),
            const SizedBox(width: 8),
            const Text(
              'Daily Breakdown (Pie Charts)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Stress vs Anxiety vs Depression distribution per day',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 16),

        SizedBox(
          height: 220,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: checkins.length,
            itemBuilder: (context, index) {
              return _buildDailyPieChart(checkins[index], index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDailyPieChart(dynamic checkin, int index) {
    final mood = _parseDouble(checkin['Mood_Score'], defaultValue: 5);
    final sleep = _parseDouble(checkin['Sleep_Hours'], defaultValue: 7);
    final stress = _parseDouble(checkin['Stress_Level'], defaultValue: 5);

    // Convert to severity percentages (inverse for mood/sleep)
    final stressPct = ((stress - 1) / 9 * 100).clamp(0, 100).toDouble();
    final anxietyPct = (stressPct * 0.9).toDouble(); // Derived from stress pattern
    final depressionPct = ((10 - mood) / 9 * 100).clamp(0, 100).toDouble();
    final sleepIssues = (sleep >= 7 && sleep <= 9) ? 0.0 : ((8 - sleep).abs() * 12.0).clamp(0, 100).toDouble();

    final dateLabel = _formatDate(checkin['Checkin_Date']?.toString());
    final total = stressPct + anxietyPct + depressionPct + sleepIssues;
    final normalizedTotal = total > 0 ? total : 1.0;

    return Container(
      width: 180,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Date header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              dateLabel,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Colors.teal.shade800,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Custom Pie Chart
          SizedBox(
            height: 100,
            width: 100,
            child: CustomPaint(
              painter: PieChartPainter(
                segments: [
                  PieSegment(stressPct / normalizedTotal, Colors.orange, 'Stress'),
                  PieSegment(anxietyPct / normalizedTotal, Colors.blue, 'Anxiety'),
                  PieSegment(depressionPct / normalizedTotal, Colors.purple, 'Depression'),
                  PieSegment(sleepIssues / normalizedTotal, Colors.indigo, 'Sleep'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Legend
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              _buildLegendItem(Colors.orange, 'S'),
              _buildLegendItem(Colors.blue, 'A'),
              _buildLegendItem(Colors.purple, 'D'),
              _buildLegendItem(Colors.indigo, 'Sl'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 2),
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade700)),
      ],
    );
  }

  // ==================== BAR CHARTS SECTION ====================
  Widget _buildBarChartsSection(List<dynamic> checkins) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.bar_chart, color: Colors.teal.shade700),
            const SizedBox(width: 8),
            const Text(
              'Metric Comparison (Bar Graphs)',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Side-by-side comparison of all metrics',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 16),

        // Stress Comparison Bar Chart
        _buildMetricBarChart('Stress Level', checkins, 'Stress_Level', Colors.orange, 10),
        const SizedBox(height: 16),

        // Mood Comparison Bar Chart
        _buildMetricBarChart('Mood Score', checkins, 'Mood_Score', Colors.green, 10),
        const SizedBox(height: 16),

        // Sleep Comparison Bar Chart
        _buildMetricBarChart('Sleep Hours', checkins, 'Sleep_Hours', Colors.indigo, 12),
        const SizedBox(height: 16),

        // Combined Severity Bar Chart
        _buildCombinedSeverityChart(checkins),
      ],
    );
  }

  Widget _buildMetricBarChart(String title, List<dynamic> checkins, String field, Color color, double maxValue) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: checkins.map((checkin) {
                final value = _parseDouble(checkin[field], defaultValue: 0);
                final height = (value / maxValue * 120).clamp(10, 120).toDouble();
                final dateLabel = _formatDate(checkin['Checkin_Date']?.toString());

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Value label on top
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            value.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),

                        // Animated bar
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 800),
                          curve: Curves.easeOutCubic,
                          height: height,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [color.withValues(alpha: 0.7), color],
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                            ),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Day label
                        Text(
                          dateLabel,
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCombinedSeverityChart(List<dynamic> checkins) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Combined Severity Comparison',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Stress (Orange) | Anxiety (Blue) | Depression (Purple)',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),

          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: checkins.map((checkin) {
                final mood = _parseDouble(checkin['Mood_Score'], defaultValue: 5);
                final stress = _parseDouble(checkin['Stress_Level'], defaultValue: 5);
                final sleep = _parseDouble(checkin['Sleep_Hours'], defaultValue: 7);

                // Calculate severity percentages
                final stressPct = ((stress - 1) / 9 * 100).clamp(0, 100).toDouble();
                final anxietyPct = (stressPct * 0.85).toDouble();
                final depressionPct = ((10 - mood) / 9 * 100).clamp(0, 100).toDouble();

                final dateLabel = _formatDate(checkin['Checkin_Date']?.toString());

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Stacked bars
                        SizedBox(
                          height: 140,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              // Depression (Purple) - top
                              _buildStackedBar(depressionPct, 100, Colors.purple, 140),
                              const SizedBox(height: 2),
                              // Anxiety (Blue) - middle
                              _buildStackedBar(anxietyPct, 100, Colors.blue, 140),
                              const SizedBox(height: 2),
                              // Stress (Orange) - bottom
                              _buildStackedBar(stressPct, 100, Colors.orange, 140),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          dateLabel,
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStackedBar(double value, double max, Color color, double maxHeight) {
    final height = (value / max * maxHeight * 0.3).clamp(4, maxHeight * 0.3).toDouble();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  // ==================== TREND ANALYSIS ====================
  Widget _buildTrendAnalysis(List<dynamic> checkins) {
    if (checkins.length < 2) return const SizedBox.shrink();

    // Calculate trends
    final latest = checkins.first;
    final previous = checkins[1];

    final latestStress = _parseDouble(latest['Stress_Level'], defaultValue: 5);
    final previousStress = _parseDouble(previous['Stress_Level'], defaultValue: 5);
    final stressChange = latestStress - previousStress;

    final latestMood = _parseDouble(latest['Mood_Score'], defaultValue: 5);
    final previousMood = _parseDouble(previous['Mood_Score'], defaultValue: 5);
    final moodChange = latestMood - previousMood;

    final latestSleep = _parseDouble(latest['Sleep_Hours'], defaultValue: 7);
    final previousSleep = _parseDouble(previous['Sleep_Hours'], defaultValue: 7);
    final sleepChange = latestSleep - previousSleep;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.indigo.shade50, Colors.teal.shade50],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.indigo.shade100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Trend Analysis (vs Previous Day)',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _buildTrendCard('Stress', stressChange, Colors.orange, true)),
              const SizedBox(width: 8),
              Expanded(child: _buildTrendCard('Mood', moodChange, Colors.green, false)),
              const SizedBox(width: 8),
              Expanded(child: _buildTrendCard('Sleep', sleepChange, Colors.indigo, false)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrendCard(String label, double change, Color color, bool isNegativeGood) {
    final isPositive = change > 0;
    final isGood = isNegativeGood ? !isPositive : isPositive;
    final arrowIcon = isPositive ? Icons.arrow_upward : Icons.arrow_downward;
    final arrowColor = isGood ? Colors.green : Colors.red;
    final changeText = change.abs().toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(arrowIcon, color: arrowColor, size: 16),
              const SizedBox(width: 4),
              Text(
                changeText,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: arrowColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isGood ? 'Improving' : 'Declining',
            style: TextStyle(
              fontSize: 10,
              color: arrowColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== DETAILED TABLE ====================
  Widget _buildDetailedTable(List<dynamic> checkins) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Detailed Comparison Table',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: MaterialStateProperty.all(Colors.teal.shade50),
              border: TableBorder.all(color: Colors.grey.shade300, width: 1),
              columns: [
                const DataColumn(label: Text('Metric', style: TextStyle(fontWeight: FontWeight.bold))),
                ...checkins.map((c) => DataColumn(
                  label: Text(
                    _formatDate(c['Checkin_Date']?.toString()),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                )).toList(),
              ],
              rows: [
                _buildDataRow('Mood', checkins, 'Mood_Score', '/10', Colors.green),
                _buildDataRow('Sleep', checkins, 'Sleep_Hours', 'h', Colors.indigo),
                _buildDataRow('Stress', checkins, 'Stress_Level', '/10', Colors.orange),
                _buildDataRow('Severity', checkins, 'Daily_Severity_Score', '%', Colors.red),
              ],
            ),
          ),
        ],
      ),
    );
  }

  DataRow _buildDataRow(String label, List<dynamic> checkins, String field, String unit, Color color) {
    return DataRow(
      cells: [
        DataCell(
          Row(
            children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        ...checkins.map((c) {
          final value = _parseDouble(c[field], defaultValue: 0);
          return DataCell(
            Text(
              '${value.toStringAsFixed(1)}$unit',
              style: TextStyle(color: color, fontWeight: FontWeight.w500),
            ),
          );
        }).toList(),
      ],
    );
  }
}

// ==================== PIE CHART PAINTER ====================
class PieSegment {
  final double percentage;
  final Color color;
  final String label;

  PieSegment(this.percentage, this.color, this.label);
}

class PieChartPainter extends CustomPainter {
  final List<PieSegment> segments;

  PieChartPainter({required this.segments});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    double startAngle = -pi / 2; // Start from top

    for (var segment in segments) {
      if (segment.percentage <= 0) continue;

      final sweepAngle = segment.percentage * 2 * pi;

      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.fill;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        paint,
      );

      // Draw border
      final borderPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        true,
        borderPaint,
      );

      startAngle += sweepAngle;
    }

    // Draw center hole for donut effect
    final holePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius * 0.4, holePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}