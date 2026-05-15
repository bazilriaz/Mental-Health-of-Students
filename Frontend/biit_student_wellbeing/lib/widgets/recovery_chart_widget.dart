import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class RecoveryChartWidget extends StatefulWidget {
  final String aridNo;
  final String baseUrl;
  final VoidCallback? onRefreshRequested; // ✅ ADD THIS
  const RecoveryChartWidget({
    Key? key,
    required this.aridNo,
    required this.baseUrl,
    this.onRefreshRequested,
  }) : super(key: key);

  @override
  State<RecoveryChartWidget> createState() => _RecoveryChartWidgetState();
}

class _RecoveryChartWidgetState extends State<RecoveryChartWidget> {
  List<dynamic> weeklyData = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }
  // ✅ ADD THIS: didUpdateWidget to handle refresh requests
  @override
  void didUpdateWidget(covariant RecoveryChartWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.aridNo != oldWidget.aridNo) {
      _fetchData();
    }
  }

  // ✅ ADD THIS: public refresh method
  void refresh() {
    _fetchData();
  }

  Future<void> _fetchData() async {
    if (widget.aridNo == 'Unknown') {
      setState(() => isLoading = false);
      return;
    }

    try {
      final response = await http.get(
        Uri.parse('${widget.baseUrl}/api/recovery-chart/${widget.aridNo}'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            weeklyData = data['weekly_data'] ?? [];
            isLoading = false;
          });
        }
      }
    } catch (e) {
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return _buildSkeleton();
    }

    if (weeklyData.isEmpty) {
      return const SizedBox.shrink();
    }

    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.trending_up, size: 16, color: Colors.green.shade600),
                    const SizedBox(width: 6),
                    const Text(
                      'Recovery Trend',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${weeklyData.length}w',
                    style: TextStyle(fontSize: 10, color: Colors.green.shade700, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // ✅ FIXED: Use LayoutBuilder to get actual constraints
            LayoutBuilder(
              builder: (context, constraints) {
                // ✅ FIXED: Use actual width from constraints, not infinite
                final width = constraints.maxWidth;
                final height = 100.0;

                return SizedBox(
                  height: height,
                  width: width,
                  child: CustomPaint(
                    size: Size(width, height), // ✅ BOUNDED SIZE
                    painter: _RecoveryPainter(weeklyData),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            // Baseline indicator
            Row(
              children: [
                Container(width: 8, height: 2, color: Colors.red.shade300),
                const SizedBox(width: 4),
                Text('Baseline (Session)', style: TextStyle(fontSize: 9, color: Colors.grey.shade600)),
                const Spacer(),
                Container(width: 8, height: 2, color: Colors.green),
                const SizedBox(width: 4),
                Text('Current', style: TextStyle(fontSize: 9, color: Colors.grey.shade600)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeleton() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        height: 140,
        padding: const EdgeInsets.all(12),
        child: const Center(
          child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      ),
    );
  }
}

class _RecoveryPainter extends CustomPainter {
  final List<dynamic> data;
  _RecoveryPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    // ✅ SAFETY CHECK: Ensure size is valid
    if (data.isEmpty || size.width <= 0 || size.height <= 0 || size.width.isInfinite || size.height.isInfinite) {
      return;
    }

    final padding = const EdgeInsets.only(left: 20, right: 8, top: 10, bottom: 20);
    final chartW = size.width - padding.horizontal;
    final chartH = size.height - padding.vertical;

    // ✅ SAFETY CHECK: Ensure chart dimensions are valid
    if (chartW <= 0 || chartH <= 0) return;

    // Grid lines
    final gridPaint = Paint()..color = Colors.grey.shade100..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final y = padding.top + (chartH * i / 4);
      // ✅ SAFETY CHECK: Ensure y is valid
      if (y.isNaN || y.isInfinite) continue;
      canvas.drawLine(Offset(padding.left, y), Offset(size.width - padding.right, y), gridPaint);
    }

    // Baseline (from session) - horizontal dashed line
    final baseline = (data.first['baseline'] as num?)?.toDouble() ?? 50;
    final baselineY = padding.top + chartH - (chartH * baseline / 100);

    // ✅ SAFETY CHECK: Ensure baselineY is valid
    if (baselineY.isNaN || baselineY.isInfinite) return;

    final dashPaint = Paint()
      ..color = Colors.red.shade200
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    // Draw dashed baseline
    const dashWidth = 5;
    const dashSpace = 3;
    double startX = padding.left;
    while (startX < size.width - padding.right) {
      canvas.drawLine(
        Offset(startX, baselineY),
        Offset(startX + dashWidth, baselineY),
        dashPaint,
      );
      startX += dashWidth + dashSpace;
    }

    // Recovery line
    final linePaint = Paint()
      ..color = Colors.green.shade500
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final fillPaint = Paint()
      ..color = Colors.green.shade100.withOpacity(0.3)
      ..style = PaintingStyle.fill;

    final points = <Offset>[];
    for (int i = 0; i < data.length; i++) {
      final x = padding.left + (chartW * i / (data.length - 1));
      final score = (data[i]['wellness_score'] as num?)?.toDouble() ?? baseline;
      final y = padding.top + chartH - (chartH * score / 100);

      // ✅ SAFETY CHECK: Ensure coordinates are valid
      if (x.isNaN || x.isInfinite || y.isNaN || y.isInfinite) continue;

      points.add(Offset(x, y));
    }

    // Fill area
    if (points.length > 1) {
      final path = Path();
      path.moveTo(points.first.dx, padding.top + chartH);
      for (final p in points) path.lineTo(p.dx, p.dy);
      path.lineTo(points.last.dx, padding.top + chartH);
      path.close();
      canvas.drawPath(path, fillPaint);
    }

    // Draw line
    if (points.length > 1) {
      final path = Path();
      path.moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        final prev = points[i - 1];
        final curr = points[i];
        final mid = Offset((prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2);
        path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
        path.quadraticBezierTo(mid.dx, mid.dy, curr.dx, curr.dy);
      }
      canvas.drawPath(path, linePaint);
    }

    // Draw points
    final dotPaint = Paint()..color = Colors.green.shade600;
    for (int i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 3, dotPaint);
      canvas.drawCircle(points[i], 1.5, Paint()..color = Colors.white);

      // Week label
      final text = TextPainter(
        text: TextSpan(
          text: 'W${i + 1}',
          style: TextStyle(fontSize: 8, color: Colors.grey.shade500),
        ),
        textDirection: TextDirection.ltr,
      );
      text.layout();
      text.paint(canvas, Offset(points[i].dx - text.width / 2, padding.top + chartH + 2));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}