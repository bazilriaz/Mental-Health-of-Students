import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'dart:math' show max;
import 'dart:ui';

class SessionComparisonScreen extends StatefulWidget {
  final List<dynamic> sessionHistory;
  final String studentName;

  const SessionComparisonScreen({
    super.key,
    required this.sessionHistory,
    required this.studentName,
  });

  @override
  State<SessionComparisonScreen> createState() =>
      _SessionComparisonScreenState();
}

class _SessionComparisonScreenState
    extends State<SessionComparisonScreen> {

  final ScrollController _scrollController = ScrollController();

  @override
  Widget build(BuildContext context) {
    // Sort sessions ascending (Session 1, 2, 3...)
    final sortedSessions = List<dynamic>.from(widget.sessionHistory)
      ..sort((a, b) {
        final aNum = (a['session_number'] as num?)?.toInt() ?? 0;
        final bNum = (b['session_number'] as num?)?.toInt() ?? 0;
        return aNum.compareTo(bNum);
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Session Comparison'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Text(
              widget.studentName,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(
              '${sortedSessions.length} Sessions Analyzed',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 24),

            // Section 1: Individual Session Pie Charts
            const Text(
              'Individual Session Breakdown',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'Stress (Orange) • Anxiety (Blue) • Depression (Purple)',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),

            // Horizontal scrollable pie charts with arrow buttons
            Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_left, color: Colors.indigo),
                      onPressed: () {
                        _scrollController.animateTo(
                          (_scrollController.offset - 200).clamp(
                            0.0,
                            _scrollController.position.maxScrollExtent,
                          ),
                          duration: Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      },
                    ),
                    Expanded(
                      child: SizedBox(
                        height: 220,
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: {
                              PointerDeviceKind.touch,
                              PointerDeviceKind.mouse,
                            },
                          ),
                          child: ListView.builder(
                            controller: _scrollController,
                            scrollDirection: Axis.horizontal,
                            itemCount: sortedSessions.length,
                            itemBuilder: (context, index) {
                              final session = sortedSessions[index];
                              return _buildSessionPieCard(session);
                            },
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.arrow_right, color: Colors.indigo),
                      onPressed: () {
                        _scrollController.animateTo(
                          (_scrollController.offset + 200).clamp(
                            0.0,
                            _scrollController.position.maxScrollExtent,
                          ),
                          duration: Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.swipe_left, size: 16, color: Colors.grey.shade400),
                    const SizedBox(width: 4),
                    Text(
                      'Swipe left to see more sessions',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Section 2: Session-to-Session Comparison
            const Text(
              'Session-to-Session Comparison',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              'How each metric changed from previous session',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),

            // Comparison cards
            ..._buildComparisonCards(sortedSessions),

            const SizedBox(height: 32),

            // Section 3: Overall Trend Chart
            const Text(
              'Overall Trend',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildTrendChart(sortedSessions),

            const SizedBox(height: 32),

            // Section 4: Summary Table
            const Text(
              'Summary Table',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildSummaryTable(sortedSessions),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionPieCard(dynamic session) {
    final sessionNum = session['session_number'] as int? ?? 0;
    final stress = (session['stress_percent'] as num?)?.toDouble() ?? 0;
    final anxiety = (session['anxiety_percent'] as num?)?.toDouble() ?? 0;
    final depression = (session['depression_percent'] as num?)?.toDouble() ?? 0;
    final severity = session['severity']?.toString() ?? 'Low';

    final total = stress + anxiety + depression;
    final safeTotal = total > 0 ? total : 1;

    final sections = [
      PieChartSectionData(
        color: Colors.orange,
        value: stress,
        title: '${stress.toStringAsFixed(0)}%',
        radius: 50,
        titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
      ),
      PieChartSectionData(
        color: Colors.blue,
        value: anxiety,
        title: '${anxiety.toStringAsFixed(0)}%',
        radius: 50,
        titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
      ),
      PieChartSectionData(
        color: Colors.purple,
        value: depression,
        title: '${depression.toStringAsFixed(0)}%',
        radius: 50,
        titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    ];

    return Container(
      width: 160,
      margin: const EdgeInsets.only(right: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _getSeverityColor(severity).withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Session $sessionNum',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _getSeverityColor(severity).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _getSeverityColor(severity)),
                ),
                child: Text(
                  severity,
                  style: TextStyle(
                    fontSize: 9,
                    color: _getSeverityColor(severity),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: PieChart(
              PieChartData(
                sections: sections,
                centerSpaceRadius: 20,
                sectionsSpace: 2,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendDot(Colors.orange, 'S'),
              const SizedBox(width: 8),
              _buildLegendDot(Colors.blue, 'A'),
              const SizedBox(width: 8),
              _buildLegendDot(Colors.purple, 'D'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 2),
        Text(label, style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
      ],
    );
  }

  List<Widget> _buildComparisonCards(List<dynamic> sessions) {
    final cards = <Widget>[];

    for (int i = 1; i < sessions.length; i++) {
      final prev = sessions[i - 1];
      final curr = sessions[i];
      final prevNum = prev['session_number'] as int? ?? 0;
      final currNum = curr['session_number'] as int? ?? 0;

      final prevStress = (prev['stress_percent'] as num?)?.toDouble() ?? 0;
      final currStress = (curr['stress_percent'] as num?)?.toDouble() ?? 0;
      final stressDiff = currStress - prevStress;

      final prevAnxiety = (prev['anxiety_percent'] as num?)?.toDouble() ?? 0;
      final currAnxiety = (curr['anxiety_percent'] as num?)?.toDouble() ?? 0;
      final anxietyDiff = currAnxiety - prevAnxiety;

      final prevDepression = (prev['depression_percent'] as num?)?.toDouble() ?? 0;
      final currDepression = (curr['depression_percent'] as num?)?.toDouble() ?? 0;
      final depressionDiff = currDepression - prevDepression;

      final overallPrev = (prevStress + prevAnxiety + prevDepression) / 3;
      final overallCurr = (currStress + currAnxiety + currDepression) / 3;
      final overallDiff = overallCurr - overallPrev;

      cards.add(
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Session $prevNum → $currNum',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.indigo.shade900,
                        ),
                      ),
                    ),
                    const Spacer(),
                    _buildTrendIndicator(overallDiff, 'Overall'),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildMetricComparison(
                        'Stress',
                        prevStress,
                        currStress,
                        stressDiff,
                        Colors.orange,
                      ),
                    ),
                    Expanded(
                      child: _buildMetricComparison(
                        'Anxiety',
                        prevAnxiety,
                        currAnxiety,
                        anxietyDiff,
                        Colors.blue,
                      ),
                    ),
                    Expanded(
                      child: _buildMetricComparison(
                        'Depression',
                        prevDepression,
                        currDepression,
                        depressionDiff,
                        Colors.purple,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return cards;
  }

  Widget _buildMetricComparison(
      String label,
      double prev,
      double curr,
      double diff,
      Color color,
      ) {
    final isImproved = diff < 0;
    final arrow = diff < 0 ? '↓' : (diff > 0 ? '↑' : '→');
    final diffColor = diff < 0 ? Colors.green : (diff > 0 ? Colors.red : Colors.grey);

    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 4),
        Text(
          '${curr.toStringAsFixed(1)}%',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$arrow ${diff.abs().toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 11,
                color: diffColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        LinearProgressIndicator(
          value: curr / 100,
          backgroundColor: Colors.grey.shade200,
          valueColor: AlwaysStoppedAnimation<Color>(color),
          minHeight: 4,
        ),
      ],
    );
  }

  Widget _buildTrendIndicator(double diff, String label) {
    final isImproved = diff < 0;
    final color = isImproved ? Colors.green : (diff > 0 ? Colors.red : Colors.grey);
    final icon = isImproved ? Icons.trending_down : (diff > 0 ? Icons.trending_up : Icons.trending_flat);
    final text = isImproved ? 'Improved' : (diff > 0 ? 'Worsened' : 'Same');

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildTrendChart(List<dynamic> sessions) {
    final maxVal = sessions.fold<double>(0, (maxVal, s) {
      final stress = (s['stress_percent'] as num?)?.toDouble() ?? 0;
      final anxiety = (s['anxiety_percent'] as num?)?.toDouble() ?? 0;
      final depression = (s['depression_percent'] as num?)?.toDouble() ?? 0;
      return max(maxVal, max(stress, max(anxiety, depression)));
    });

    return Container(
      height: 200,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: sessions.asMap().entries.map((entry) {
                final index = entry.key;
                final session = entry.value;
                final sessionNum = session['session_number'] as int? ?? 0;
                final stress = (session['stress_percent'] as num?)?.toDouble() ?? 0;
                final anxiety = (session['anxiety_percent'] as num?)?.toDouble() ?? 0;
                final depression = (session['depression_percent'] as num?)?.toDouble() ?? 0;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: _buildBar(stress, maxVal, Colors.orange),
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: _buildBar(anxiety, maxVal, Colors.blue),
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: _buildBar(depression, maxVal, Colors.purple),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'S$sessionNum',
                          style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendDot(Colors.orange, 'Stress'),
              const SizedBox(width: 16),
              _buildLegendDot(Colors.blue, 'Anxiety'),
              const SizedBox(width: 16),
              _buildLegendDot(Colors.purple, 'Depression'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBar(double value, double maxVal, Color color) {
    final height = maxVal > 0 ? (value / maxVal) * 120.0 : 0.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
      ),
    );
  }

  Widget _buildSummaryTable(List<dynamic> sessions) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Table(
        border: TableBorder(
          horizontalInside: BorderSide(color: Colors.grey.shade200),
        ),
        columnWidths: const {
          0: FlexColumnWidth(1.5),
          1: FlexColumnWidth(1),
          2: FlexColumnWidth(1),
          3: FlexColumnWidth(1),
          4: FlexColumnWidth(1),
        },
        children: [
          TableRow(
            decoration: BoxDecoration(
              color: Colors.indigo.shade50,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            children: const [
              Padding(
                padding: EdgeInsets.all(12),
                child: Text('Session', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
              Padding(
                padding: EdgeInsets.all(12),
                child: Text('Stress', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.orange)),
              ),
              Padding(
                padding: EdgeInsets.all(12),
                child: Text('Anxiety', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue)),
              ),
              Padding(
                padding: EdgeInsets.all(12),
                child: Text('Depression', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.purple)),
              ),
              Padding(
                padding: EdgeInsets.all(12),
                child: Text('Severity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ],
          ),
          ...sessions.map((session) {
            final sessionNum = session['session_number'] as int? ?? 0;
            final stress = (session['stress_percent'] as num?)?.toDouble() ?? 0;
            final anxiety = (session['anxiety_percent'] as num?)?.toDouble() ?? 0;
            final depression = (session['depression_percent'] as num?)?.toDouble() ?? 0;
            final severity = session['severity']?.toString() ?? 'Low';

            return TableRow(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Session $sessionNum', style: const TextStyle(fontWeight: FontWeight.w500)),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('${stress.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 12)),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('${anxiety.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 12)),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('${depression.toStringAsFixed(1)}%', style: const TextStyle(fontSize: 12)),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _getSeverityColor(severity).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _getSeverityColor(severity)),
                    ),
                    child: Text(
                      severity,
                      style: TextStyle(
                        fontSize: 10,
                        color: _getSeverityColor(severity),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }).toList(),
        ],
      ),
    );
  }

  Color _getSeverityColor(String severity) {
    switch (severity.toLowerCase()) {
      case 'high':
        return Colors.red;
      case 'moderate':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}