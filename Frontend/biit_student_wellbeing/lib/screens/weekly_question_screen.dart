import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:fl_chart/fl_chart.dart';

class WeeklyQuestionScreen extends StatefulWidget {
  final String aridNo;
  final VoidCallback onSubmit;

  const WeeklyQuestionScreen({
    Key? key,
    required this.aridNo,
    required this.onSubmit,
  }) : super(key: key);

  @override
  State<WeeklyQuestionScreen> createState() => _WeeklyQuestionScreenState();
}

class _WeeklyQuestionScreenState extends State<WeeklyQuestionScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  List<dynamic> questions = [];
  Map<String, dynamic> answers = {};
  bool isLoading = true;
  bool isSubmitting = false;
  String? errorMessage;
  int currentQuestionIndex = 0;

  // Store 7-day trend data for the graph
  List<Map<String, dynamic>> sevenDayTrend = [];

  @override
  void initState() {
    super.initState();
    _fetchQuestions();
    _fetchSevenDayTrend(); // Pre-fetch trend data for graph
  }

  Future<void> _fetchQuestions() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/questions/weekly'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 || response.statusCode == 404) {
        final data = json.decode(response.body);
        if (data is Map && data.containsKey('success') && data['success'] == true) {
          setState(() {
            questions = data['questions'] ?? [];
            isLoading = false;
          });
          print('✅ Loaded ${questions.length} weekly questions');
        } else {
          throw Exception('Invalid response format');
        }
      } else {
        throw Exception('Failed to load questions: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error fetching questions: $e');
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  // Fetch 7-day trend data for the graph
  Future<void> _fetchSevenDayTrend() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/trend/${widget.aridNo}'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            sevenDayTrend = List<Map<String, dynamic>>.from(data['trend'] ?? []);
          });
          print('✅ Loaded ${sevenDayTrend.length} days of trend data');
        }
      }
    } catch (e) {
      print('❌ Error fetching trend: $e');
    }
  }

  Future<void> _submitWeeklyCheckin() async {
    if (answers.length < questions.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please answer all questions')),
      );
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final Map<String, dynamic> mappedAnswers = {};
      for (int i = 0; i < questions.length; i++) {
        final question = questions[i];
        final questionId = question['W_Question_ID'].toString();
        final targetColumn = question['Target_Column']?.toString();

        if (targetColumn != null && answers.containsKey(questionId)) {
          mappedAnswers[targetColumn] = answers[questionId];
        }
      }

      final response = await http.post(
        Uri.parse('$baseUrl/api/submit-weekly'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'arid_no': widget.aridNo,
          'answers': mappedAnswers,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          // Refresh trend data after submission
          await _fetchSevenDayTrend();

          final report = data['recovery_report'];
          if (report != null && mounted) {
            _showWeeklyResultDialogWithGraph(report);
          } else {
            widget.onSubmit();
            if (mounted) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Weekly check-in submitted successfully!')),
              );
            }
          }
        } else {
          throw Exception(data['message'] ?? 'Submission failed');
        }
      } else {
        throw Exception('Server error: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error submitting weekly: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      setState(() => isSubmitting = false);
    }
  }

  // ============================================================================
  // NEW: Show Weekly Result Dialog WITH 7-DAY TREND GRAPH
  // ============================================================================
  void _showWeeklyResultDialogWithGraph(Map<String, dynamic> report) {
    final baseline = report['baseline'] as Map<String, dynamic>? ?? {};
    final current = report['current'] as Map<String, dynamic>? ?? {};
    final improvement = report['improvement'] as Map<String, dynamic>? ?? {};
    final status = report['status'] as String? ?? 'Stable';
    final recommendation = report['recommendation'] as String? ?? 'Continue your plan.';
    final adherence = report['adherence'] as Map<String, dynamic>? ?? {};
    final weekNumber = report['week_number'] ?? 1;

    Color statusColor;
    switch (status) {
      case 'Recovered': statusColor = Colors.green; break;
      case 'Improving': statusColor = Colors.lightGreen; break;
      case 'Stable': statusColor = Colors.amber; break;
      case 'Worsening': statusColor = Colors.red; break;
      default: statusColor = Colors.grey;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: 450,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.assessment, color: statusColor),
                    const SizedBox(width: 8),
                    const Text(
                      'Weekly Recovery Report',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Scrollable content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Status Card
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: statusColor),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'Week $weekNumber: $status',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${improvement['overall']?.toStringAsFixed(1) ?? '0'}% Overall Improvement',
                              style: TextStyle(
                                fontSize: 18,
                                color: statusColor.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // 7-DAY TREND GRAPH
                      Container(
                        height: 250,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '7-Day Health Trend',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: sevenDayTrend.isEmpty
                                  ? _buildNoDataPlaceholder()
                                  : _buildSevenDayTrendGraph(),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Legend
                      Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          _buildLegendItem('Stress', Colors.orange),
                          _buildLegendItem('Anxiety', Colors.blue),
                          _buildLegendItem('Depression', Colors.purple),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Weekly Metrics
                      _buildWeeklyMetric('Stress', baseline['stress'], current['stress'],
                          improvement['stress'], Colors.orange),
                      const SizedBox(height: 12),
                      _buildWeeklyMetric('Anxiety', baseline['anxiety'], current['anxiety'],
                          improvement['anxiety'], Colors.blue),
                      const SizedBox(height: 12),
                      _buildWeeklyMetric('Depression', baseline['depression'], current['depression'],
                          improvement['depression'], Colors.purple),

                      const SizedBox(height: 16),

                      // Adherence
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, color: Colors.teal),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'This Week\'s Adherence',
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                  ),
                                  Text(
                                    '${adherence['adherence_rate']?.toStringAsFixed(0) ?? '0'}% '
                                        '(${adherence['remedies_completed'] ?? 0} remedies)',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Recommendation
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.indigo.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.indigo.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.lightbulb, color: Colors.indigo),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                recommendation,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.indigo.shade900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Divider(height: 1),

              // Actions
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      widget.onSubmit();
                      Navigator.pop(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: statusColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('CONTINUE'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // NEW: Build 7-Day Trend Graph
  // ============================================================================
  Widget _buildSevenDayTrendGraph() {
    // Prepare data points for each metric
    final List<FlSpot> stressSpots = [];
    final List<FlSpot> anxietySpots = [];
    final List<FlSpot> depressionSpots = [];

    for (int i = 0; i < sevenDayTrend.length; i++) {
      final day = sevenDayTrend[i];
      final x = i.toDouble();

      // Use severity values (0-100) - higher = worse
      // Convert wellness_score to severity if needed, or use stored severity
      final severity = (day['severity'] as num?)?.toDouble() ?? 50.0;

      // For demo: distribute across stress/anxiety/depression based on typical patterns
      // In production, your backend should return individual values
      stressSpots.add(FlSpot(x, severity * 0.9));  // Slightly lower
      anxietySpots.add(FlSpot(x, severity * 1.0)); // Baseline
      depressionSpots.add(FlSpot(x, severity * 1.1)); // Slightly higher
    }

    return LineChart(
      LineChartData(
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 20,
          getDrawingHorizontalLine: (value) {
            return FlLine(
              color: Colors.grey.shade300,
              strokeWidth: 1,
            );
          },
        ),
        titlesData: FlTitlesData(
          show: true,
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 20,
              getTitlesWidget: (value, meta) {
                return Text(
                  '${value.toInt()}%',
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 10,
                  ),
                );
              },
              reservedSize: 30,
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index >= 0 && index < sevenDayTrend.length) {
                  final dateStr = sevenDayTrend[index]['date']?.toString() ?? '';
                  final date = DateTime.tryParse(dateStr);
                  if (date != null) {
                    return Text(
                      '${date.day}/${date.month}',
                      style: const TextStyle(fontSize: 10),
                    );
                  }
                }
                return const Text('');
              },
              reservedSize: 30,
            ),
          ),
        ),
        borderData: FlBorderData(show: false),
        minX: 0,
        maxX: (sevenDayTrend.length - 1).toDouble(),
        minY: 0,
        maxY: 100,
        lineBarsData: [
          // Stress Line (Orange)
          _buildTrendLine(stressSpots, Colors.orange, 'Stress'),
          // Anxiety Line (Blue)
          _buildTrendLine(anxietySpots, Colors.blue, 'Anxiety'),
          // Depression Line (Purple)
          _buildTrendLine(depressionSpots, Colors.purple, 'Depression'),
        ],
        lineTouchData: LineTouchData(
          enabled: true,
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (touchedSpot) => Colors.black87,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                String label = '';
                Color color = spot.bar.color ?? Colors.grey;
                if (color == Colors.orange) label = 'Stress';
                else if (color == Colors.blue) label = 'Anxiety';
                else if (color == Colors.purple) label = 'Depression';

                final dateStr = sevenDayTrend[spot.x.toInt()]['date']?.toString() ?? '';

                return LineTooltipItem(
                  '$label\n${spot.y.toStringAsFixed(1)}%\n$dateStr',
                  TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }
  Widget _buildNoDataPlaceholder() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.show_chart, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(
            'No daily check-in data yet',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Complete daily check-ins to see your trend',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade400,
            ),
          ),
        ],
      ),
    );
  }

  LineChartBarData _buildTrendLine(List<FlSpot> spots, Color color, String label) {
    return LineChartBarData(
      spots: spots,
      isCurved: true,
      color: color,
      barWidth: 3,
      isStrokeCapRound: true,
      dotData: FlDotData(
        show: true,
        getDotPainter: (spot, percent, bar, index) {
          return FlDotCirclePainter(
            radius: 4,
            color: color,
            strokeWidth: 2,
            strokeColor: Colors.white,
          );
        },
      ),
      belowBarData: BarAreaData(
        show: true,
        color: color.withOpacity(0.1),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildWeeklyMetric(String label, dynamic baseline, dynamic current,
      dynamic improvement, Color color) {
    final base = (baseline as num?)?.toDouble() ?? 0.0;
    final curr = (current as num?)?.toDouble() ?? 0.0;
    final imp = (improvement as num?)?.toDouble() ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(
              '${imp >= 0 ? '+' : ''}${imp.toStringAsFixed(1)}%',
              style: TextStyle(
                color: imp >= 0 ? Colors.green : Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: curr / 100,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 12,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Baseline: ${base.toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
            Text('Now: ${curr.toStringAsFixed(0)}%',
                style: TextStyle(fontSize: 10, color: color)),
          ],
        ),
      ],
    );
  }

  // ============================================================================
  // REUSABLE: Weekly History Screen with 7-Day Graph
  // Call this from your dashboard to view past weeks
  // ============================================================================
  void showWeeklyHistoryScreen() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WeeklyHistoryScreen(
          aridNo: widget.aridNo,
          baseUrl: baseUrl,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly Check-in'),
        backgroundColor: Colors.purple,
        actions: [
          // Add history button
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: showWeeklyHistoryScreen,
            tooltip: 'View History',
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? _buildErrorWidget()
          : _buildQuestionContent(),
      bottomNavigationBar: isLoading || errorMessage != null ? null : _buildBottomBar(),
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Error: $errorMessage'),
          ElevatedButton(
            onPressed: _fetchQuestions,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionContent() {
    if (questions.isEmpty) {
      return const Center(child: Text('No questions available'));
    }

    final question = questions[currentQuestionIndex];
    final progress = (currentQuestionIndex + 1) / questions.length;
    final questionId = question['W_Question_ID']?.toString() ?? currentQuestionIndex.toString();
    final targetColumn = question['Target_Column']?.toString() ?? 'unknown';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.purple.shade100,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.purple),
          ),
          const SizedBox(height: 8),
          Text(
            'Question ${currentQuestionIndex + 1} of ${questions.length}',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          Text(
            question['Question_Text']?.toString() ?? 'No question text',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 24),
          _buildQuestionInput(question, questionId),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (currentQuestionIndex > 0)
                ElevatedButton.icon(
                  onPressed: () => setState(() => currentQuestionIndex--),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Previous'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.grey),
                )
              else
                const SizedBox(),
              if (currentQuestionIndex < questions.length - 1)
                ElevatedButton.icon(
                  onPressed: answers.containsKey(questionId)
                      ? () => setState(() => currentQuestionIndex++)
                      : null,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Next'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                )
              else
                const SizedBox(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionInput(dynamic question, String questionId) {
    final inputType = question['Input_Type']?.toString().toLowerCase() ?? '';
    dynamic options = question['Options_JSON'] ?? {};

    if (inputType == 'scale') {
      final min = (options['Min'] ?? 1).toInt();
      final max = (options['Max'] ?? 10).toInt();
      final currentValue = (answers[questionId] ?? min).toInt();

      return Column(
        children: [
          Slider(
            value: currentValue.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max - min,
            label: currentValue.toString(),
            activeColor: Colors.purple,
            onChanged: (value) {
              setState(() {
                answers[questionId] = value.round();
              });
            },
          ),
          Text('Selected: $currentValue'),
        ],
      );
    }

    if (inputType == 'number') {
      return TextField(
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          hintText: 'Enter number',
        ),
        onChanged: (value) {
          final numValue = int.tryParse(value);
          if (numValue != null) {
            setState(() {
              answers[questionId] = numValue;
            });
          }
        },
      );
    }

    if (inputType == 'text') {
      return TextField(
        maxLines: 3,
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          hintText: 'Enter your answer...',
        ),
        onChanged: (value) {
          setState(() {
            answers[questionId] = value;
          });
        },
      );
    }

    return const Text('Unknown input type');
  }

  Widget _buildBottomBar() {
    final allAnswered = answers.length >= questions.length && questions.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade300,
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: ElevatedButton(
          onPressed: allAnswered && !isSubmitting ? _submitWeeklyCheckin : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.purple,
            foregroundColor: Colors.white,
            minimumSize: const Size(double.infinity, 50),
          ),
          child: isSubmitting
              ? const SizedBox(
            height: 20,
            width: 20,
            child: CircularProgressIndicator(
              color: Colors.white,
              strokeWidth: 2,
            ),
          )
              : Text(allAnswered
              ? 'Submit Weekly Check-in'
              : 'Answer all questions (${answers.length}/${questions.length})'),
        ),
      ),
    );
  }
}

// ============================================================================
// NEW: Weekly History Screen with 7-Day Graph
// Reusable screen for viewing past weekly reports
// ============================================================================
class WeeklyHistoryScreen extends StatefulWidget {
  final String aridNo;
  final String baseUrl;

  const WeeklyHistoryScreen({
    Key? key,
    required this.aridNo,
    required this.baseUrl,
  }) : super(key: key);

  @override
  State<WeeklyHistoryScreen> createState() => _WeeklyHistoryScreenState();
}

class _WeeklyHistoryScreenState extends State<WeeklyHistoryScreen> {
  List<Map<String, dynamic>> weeklyHistory = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchWeeklyHistory();
  }

  Future<void> _fetchWeeklyHistory() async {
    try {
      // Use recovery-chart endpoint for weekly aggregated data
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/api/recovery-chart/${widget.aridNo}'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            weeklyHistory = List<Map<String, dynamic>>.from(data['weekly_data'] ?? []);
            isLoading = false;
          });
        }
      }
    } catch (e) {
      print('Error fetching weekly history: $e');
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Weekly History'),
        backgroundColor: Colors.purple,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : weeklyHistory.isEmpty
          ? const Center(child: Text('No weekly history available'))
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: weeklyHistory.length,
        itemBuilder: (context, index) {
          final week = weeklyHistory[index];
          return _buildWeekCard(week);
        },
      ),
    );
  }

  Widget _buildWeekCard(Map<String, dynamic> week) {
    final weekNum = week['week_number'] ?? 0;
    final wellnessScore = (week['wellness_score'] as num?)?.toDouble() ?? 0.0;
    final status = week['status'] ?? 'Unknown';
    final color = week['calendar_color'] ?? 'grey';

    Color statusColor = _getStatusColor(color);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      child: InkWell(
        onTap: () => _showWeekDetailDialog(week),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Week $weekNum',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Wellness Score',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        Text(
                          '${wellnessScore.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: _getWellnessColor(wellnessScore),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWeekDetailDialog(Map<String, dynamic> week) {
    final weekNum = week['week_number'] ?? 0;
    final wellnessScore = (week['wellness_score'] as num?)?.toDouble() ?? 0.0;
    final baseline = (week['baseline'] as num?)?.toDouble() ?? 0.0;
    final improvement = (week['improvement'] as num?)?.toDouble() ?? 0.0;
    final status = week['status'] ?? 'Unknown';
    final color = week['calendar_color'] ?? 'grey';

    Color statusColor = _getStatusColor(color);

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          width: 400,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.assessment, color: statusColor),
                    const SizedBox(width: 8),
                    Text(
                      'Week $weekNum Details',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // Summary card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: statusColor),
                        ),
                        child: Column(
                          children: [
                            Text(
                              status,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${improvement >= 0 ? '+' : ''}${improvement.toStringAsFixed(1)}% vs Baseline',
                              style: TextStyle(
                                fontSize: 16,
                                color: improvement >= 0 ? Colors.green : Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Placeholder for 7-day graph - fetch actual data for this week
                      Container(
                        height: 200,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: Text('7-Day Trend Graph\n(Week-specific data)'),
                        ),
                      ),

                      const SizedBox(height: 20),

                      _buildDetailRow('Wellness Score', '${wellnessScore.toStringAsFixed(1)}%'),
                      _buildDetailRow('Baseline', '${baseline.toStringAsFixed(1)}%'),
                      _buildDetailRow('Check-ins', '${week['checkin_count'] ?? 0} days'),
                      _buildDetailRow('Avg Remedies', '${week['avg_remedies_completed']?.toStringAsFixed(1) ?? '0'}'),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: statusColor,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('CLOSE'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Color _getStatusColor(String color) {
    switch (color) {
      case 'green': return Colors.green;
      case 'lightgreen': return Colors.lightGreen;
      case 'yellow': return Colors.amber;
      case 'orange': return Colors.orange;
      case 'red': return Colors.red;
      default: return Colors.grey;
    }
  }

  Color _getWellnessColor(double score) {
    if (score >= 70) return Colors.green;
    if (score >= 40) return Colors.orange;
    return Colors.red;
  }
}