import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';  // Add intl: ^0.19.0 to pubspec.yaml

class PastResultsScreen extends StatefulWidget {
  final String aridNo;
  final String studentName;

  const PastResultsScreen({
    super.key,
    required this.aridNo,
    required this.studentName,
  });

  @override
  State<PastResultsScreen> createState() => _PastResultsScreenState();
}

class _PastResultsScreenState extends State<PastResultsScreen> {
  List<dynamic> _history = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final response = await http.get(
        Uri.parse('http://localhost:5000/api/results/history/${widget.aridNo}'),
      );

      final data = json.decode(response.body);

      if (data['success'] == true) {
        setState(() {
          _history = data['history'] ?? [];
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMessage = data['message'] ?? 'No history found';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Color _getLevelColor(String level) {
    switch (level) {
      case 'Low':
        return Colors.green;
      case 'Moderate':
        return Colors.orange;
      case 'High':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getLevelIcon(String level) {
    switch (level) {
      case 'Low':
        return Icons.sentiment_satisfied;
      case 'Moderate':
        return Icons.sentiment_neutral;
      case 'High':
        return Icons.sentiment_dissatisfied;
      default:
        return Icons.help;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assessment History'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() => _isLoading = true);
              _loadHistory();
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.history, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _isLoading = true;
                  _errorMessage = null;
                });
                _loadHistory();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : _history.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.assignment, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text(
              'No past assessments found',
              style: TextStyle(fontSize: 18, color: Colors.grey),
            ),
            SizedBox(height: 8),
            Text(
              'Complete your first screening to see results here',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _history.length,
        itemBuilder: (context, index) {
          final item = _history[index];
          return _buildHistoryCard(item, index + 1);
        },
      ),
    );
  }

  Widget _buildHistoryCard(dynamic item, int index) {
    final level = item['overall_level'] ?? 'Unknown';
    final score = item['overall_score'] ?? 0;
    final reasons = item['reasons'] as List<dynamic>? ?? [];
    final dateStr = item['date'] ?? 'Unknown date';

    final color = _getLevelColor(level);

    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3), width: 2),
        ),
        child: ExpansionTile(
          leading: CircleAvatar(
            backgroundColor: color,
            child: Icon(_getLevelIcon(level), color: Colors.white),
          ),
          title: Text(
            'Assessment #$index',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          subtitle: Text(dateStr, style: TextStyle(color: Colors.grey.shade600)),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Overall Score
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Risk Level:',
                        style: TextStyle(fontSize: 16),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          level,
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Score
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Overall Score:', style: TextStyle(fontSize: 16)),
                      Text(
                        '$score%',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Reasons
                  if (reasons.isNotEmpty) ...[
                    const Text(
                      'Identified Factors:',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: reasons.map((reason) {
                        return Chip(
                          label: Text(reason.toString()),
                          backgroundColor: Colors.indigo.shade50,
                          avatar: const Icon(Icons.flag, size: 18, color: Colors.indigo),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // View Details Button (optional)
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      onPressed: () {
                        // Could navigate to detailed view
                        _showDetailsDialog(item);
                      },
                      icon: const Icon(Icons.visibility),
                      label: const Text('View Full Details'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDetailsDialog(dynamic item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Assessment Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Date: ${item['date']}'),
              Text('Overall Risk: ${item['overall_level']}'),
              Text('Score: ${item['overall_score']}%'),
              const SizedBox(height: 16),
              const Text('Contributing Factors:', style: TextStyle(fontWeight: FontWeight.bold)),
              ...(item['reasons'] as List<dynamic>).map((r) => Text('• $r')).toList(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}