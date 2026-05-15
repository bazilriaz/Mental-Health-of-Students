import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class ManageProfessionalsScreen extends StatefulWidget {
  final String? advisorId;

  const ManageProfessionalsScreen({
    super.key,
    this.advisorId,
  });

  @override
  State<ManageProfessionalsScreen> createState() => _ManageProfessionalsScreenState();
}

class _ManageProfessionalsScreenState extends State<ManageProfessionalsScreen> {
  final String baseUrl = 'http://127.0.0.1:5000';

  // Role-aware API prefix
  String get _apiPrefix => widget.advisorId != null ? '/api/advisor' : '/api/admin';

  List<dynamic> professionals = [];
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProfessionals();
  }

  Future<void> _loadProfessionals() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });
    try {
      final response = await http.get(
        Uri.parse('$baseUrl$_apiPrefix/professionals'),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['success'] == true) {
          setState(() {
            professionals = data['professionals'] ?? [];
            isLoading = false;
          });
        } else {
          setState(() {
            errorMessage = data['error'] ?? 'Failed to load';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Mental Health Professionals'),
        backgroundColor: Colors.purple,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadProfessionals,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : errorMessage != null
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(errorMessage!),
            ElevatedButton(
              onPressed: _loadProfessionals,
              child: const Text('Retry'),
            ),
          ],
        ),
      )
          : professionals.isEmpty
          ? Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.psychology, size: 64, color: Colors.grey),
            const Text('No professionals found'),
            ElevatedButton.icon(
              onPressed: () => _showAddDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Add Professional'),
            ),
          ],
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: professionals.length,
        itemBuilder: (context, index) {
          final p = professionals[index];
          return _buildCard(p);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
        backgroundColor: Colors.purple,
      ),
    );
  }

  Widget _buildCard(dynamic p) {
    final name = p['Full_Name'] ?? 'Unknown';
    final designation = p['Designation'] ?? 'N/A';
    final specialization = p['Specialization'] ?? 'N/A';
    final email = p['Email'] ?? 'N/A';
    final contact = p['Contact_Number'] ?? 'N/A';
    final clinicName = p['Clinic_Name'] ?? 'N/A';
    final clinicAddress = p['Clinic_Address'] ?? 'N/A';
    final hours = p['Available_Hours'] ?? 'N/A';
    final isActive = p['Is_Active'] == true || p['Is_Active'] == 1;
    final id = p['Professional_ID'] ?? 0;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: isActive ? Colors.purple.shade100 : Colors.grey.shade200,
          child: Icon(Icons.psychology, color: isActive ? Colors.purple : Colors.grey),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('$designation • $specialization'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit, color: Colors.orange),
              onPressed: () => _showEditDialog(p),
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => _deleteProfessional(id, name),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow(Icons.email, 'Email', email),
                _buildInfoRow(Icons.phone, 'Contact', contact),
                _buildInfoRow(Icons.local_hospital, 'Clinic', clinicName),
                _buildInfoRow(Icons.location_on, 'Address', clinicAddress),
                _buildInfoRow(Icons.schedule, 'Hours', hours),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _showEditDialog(p),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit'),
                    ),
                    TextButton.icon(
                      onPressed: () => _toggleActive(id, p),
                      icon: Icon(isActive ? Icons.cancel : Icons.check_circle, size: 18),
                      label: Text(isActive ? 'Deactivate' : 'Activate'),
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

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 8),
          Text('$label: ', style: const TextStyle(fontWeight: FontWeight.w600)),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Future<void> _showAddDialog() async {
    final nameCtrl = TextEditingController();
    final desigCtrl = TextEditingController();
    final specCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final clinicCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final hoursCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Professional'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name *')),
              TextField(controller: desigCtrl, decoration: const InputDecoration(labelText: 'Designation *')),
              TextField(controller: specCtrl, decoration: const InputDecoration(labelText: 'Specialization *')),
              TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email *')),
              TextField(controller: contactCtrl, decoration: const InputDecoration(labelText: 'Contact *')),
              TextField(controller: clinicCtrl, decoration: const InputDecoration(labelText: 'Clinic Name *')),
              TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Clinic Address *')),
              TextField(controller: hoursCtrl, decoration: const InputDecoration(labelText: 'Available Hours *')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _addProfessional({
                'Full_Name': nameCtrl.text,
                'Designation': desigCtrl.text,
                'Specialization': specCtrl.text,
                'Email': emailCtrl.text,
                'Contact_Number': contactCtrl.text,
                'Clinic_Name': clinicCtrl.text,
                'Clinic_Address': addressCtrl.text,
                'Available_Hours': hoursCtrl.text,
                'Is_Active': true,
              });
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditDialog(dynamic p) async {
    final id = p['Professional_ID'] ?? 0;
    final nameCtrl = TextEditingController(text: p['Full_Name'] ?? '');
    final desigCtrl = TextEditingController(text: p['Designation'] ?? '');
    final specCtrl = TextEditingController(text: p['Specialization'] ?? '');
    final emailCtrl = TextEditingController(text: p['Email'] ?? '');
    final contactCtrl = TextEditingController(text: p['Contact_Number'] ?? '');
    final clinicCtrl = TextEditingController(text: p['Clinic_Name'] ?? '');
    final addressCtrl = TextEditingController(text: p['Clinic_Address'] ?? '');
    final hoursCtrl = TextEditingController(text: p['Available_Hours'] ?? '');
    bool isActive = p['Is_Active'] == true || p['Is_Active'] == 1;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Edit Professional'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                TextField(controller: desigCtrl, decoration: const InputDecoration(labelText: 'Designation')),
                TextField(controller: specCtrl, decoration: const InputDecoration(labelText: 'Specialization')),
                TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
                TextField(controller: contactCtrl, decoration: const InputDecoration(labelText: 'Contact')),
                TextField(controller: clinicCtrl, decoration: const InputDecoration(labelText: 'Clinic Name')),
                TextField(controller: addressCtrl, decoration: const InputDecoration(labelText: 'Clinic Address')),
                TextField(controller: hoursCtrl, decoration: const InputDecoration(labelText: 'Available Hours')),
                SwitchListTile(
                  title: const Text('Active'),
                  value: isActive,
                  onChanged: (v) => setState(() => isActive = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _updateProfessional(id, {
                  'Full_Name': nameCtrl.text,
                  'Designation': desigCtrl.text,
                  'Specialization': specCtrl.text,
                  'Email': emailCtrl.text,
                  'Contact_Number': contactCtrl.text,
                  'Clinic_Name': clinicCtrl.text,
                  'Clinic_Address': addressCtrl.text,
                  'Available_Hours': hoursCtrl.text,
                  'Is_Active': isActive,
                });
              },
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addProfessional(Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl$_apiPrefix/professionals'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(data),
      );
      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Added successfully'), backgroundColor: Colors.green),
        );
        _loadProfessionals();
      } else {
        final d = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(d['message'] ?? 'Failed')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _updateProfessional(int id, Map<String, dynamic> data) async {
    try {
      final response = await http.put(
        Uri.parse('$baseUrl$_apiPrefix/professionals/$id'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode(data),
      );
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ Updated'), backgroundColor: Colors.green),
        );
        _loadProfessionals();
      } else {
        final d = json.decode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(d['message'] ?? 'Failed')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _toggleActive(int id, dynamic p) async {
    final isActive = p['Is_Active'] == true || p['Is_Active'] == 1;
    await _updateProfessional(id, {
      'Full_Name': p['Full_Name'] ?? '',
      'Designation': p['Designation'] ?? '',
      'Specialization': p['Specialization'] ?? '',
      'Email': p['Email'] ?? '',
      'Contact_Number': p['Contact_Number'] ?? '',
      'Clinic_Name': p['Clinic_Name'] ?? '',
      'Clinic_Address': p['Clinic_Address'] ?? '',
      'Available_Hours': p['Available_Hours'] ?? '',
      'Is_Active': !isActive,
    });
  }

  Future<void> _deleteProfessional(int id, String name) async {
    // ✅ FIXED: Declare confirm variable properly
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete?'),
        content: Text('Delete $name?'),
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
          Uri.parse('$baseUrl$_apiPrefix/professionals/$id'),
        );
        if (response.statusCode == 200) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('🗑️ Deleted'), backgroundColor: Colors.green),
          );
          _loadProfessionals();
        } else {
          final d = json.decode(response.body);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(d['message'] ?? 'Failed')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }
}