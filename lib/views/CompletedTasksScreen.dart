
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';

class CompletedTasksScreen extends StatefulWidget {
  const CompletedTasksScreen({super.key});

  @override
  State<CompletedTasksScreen> createState() => _CompletedTasksScreenState();
}

class _CompletedTasksScreenState extends State<CompletedTasksScreen> {
  List<Map<String, dynamic>> completedTasks = [];
  bool isLoading = true;
  String? errorMessage;
  String? selectedMonth;
  String? selectedYear;
  List<String> months = [
    'All',
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  List<String> years = ['All'] + List.generate(10, (index) => (DateTime.now().year - index).toString());

  @override
  void initState() {
    super.initState();
    selectedMonth = 'All';
    selectedYear = 'All';
    fetchCompletedTasks();
  }

  Future<void> fetchCompletedTasks() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    String? empId = prefs.getString("employeeID");

    if (empId == null || empId.isEmpty) {
      setState(() {
        errorMessage = "Employee ID not found";
        isLoading = false;
      });
      return;
    }

    final url = "http://10.176.21.109:4000/api/assigned-jobs/$empId";
    debugPrint("🔍 Fetching completed tasks for Emp ID: $empId");
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {"Accept": "application/json"},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint("API Response: $data");
        if (data["success"] && data["job"] != null) {
          var tasks = List<Map<String, dynamic>>.from(data["job"])
              .where((job) => job["status"]?.toLowerCase() == "completed")
              .toList();
          debugPrint("Completed tasks before filter: ${tasks.length}");
          for (var task in tasks) {
            debugPrint("Task part_number: ${task['part_number']}");
          }
          if (selectedMonth != 'All' || selectedYear != 'All') {
            tasks = tasks.where((job) => _matchesFilter(job)).toList();
          }
          debugPrint("Filtered completed tasks: ${tasks.length}");
          setState(() {
            completedTasks = tasks;
            isLoading = false;
          });
        } else {
          throw Exception(data["message"] ?? "No completed tasks found");
        }
      } else {
        throw Exception("HTTP ${response.statusCode}: ${response.reasonPhrase}");
      }
    } catch (e) {
      debugPrint("Error: $e");
      setState(() {
        errorMessage = e.toString();
        isLoading = false;
      });
    }
  }

  Future<Map<String, dynamic>?> fetchJobDetails(String controlNumber, dynamic jobId) async {
    final url = "http://10.176.21.109:4000/api/job-details/$controlNumber/$jobId?ts=${DateTime.now().millisecondsSinceEpoch}";
    debugPrint("🔍 Fetching job details from: $url");
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {"Accept": "application/json"},
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        debugPrint("Job Details Response: $data");
        if (data["success"] && data["job_details"] != null) {
          final jobDetails = Map<String, dynamic>.from(data["job_details"]);
          return jobDetails;
        } else {
          throw Exception(data["message"] ?? "No job details found");
        }
      } else {
        throw Exception("HTTP ${response.statusCode}: ${response.reasonPhrase}");
      }
    } catch (e) {
      debugPrint("Error fetching job details: $e");
      return null;
    }
  }

  bool _matchesFilter(Map<String, dynamic> job) {
    if (job["actual_end_date"] == null) return false;
    try {
      final date = DateTime.parse(job["actual_end_date"]).toLocal();
      final monthName = months[date.month];
      final yearMatch = selectedYear == 'All' || date.year.toString() == selectedYear;
      final monthMatch = selectedMonth == 'All' || monthName == selectedMonth;
      return monthMatch && yearMatch;
    } catch (e) {
      debugPrint("Filter error: $e");
      return false;
    }
  }

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) {
      debugPrint("⚠ Date string is null or empty");
      return 'N/A';
    }
    try {
      DateTime date;
      if (dateString.contains('Z')) {
        date = DateTime.parse(dateString).toLocal();
      } else if (dateString.contains('.')) {
        date = DateTime.parse(dateString.replaceFirst(RegExp(r'\+\d{2}:\d{2}$'), '')).toLocal();
      } else {
        date = DateTime.parse(dateString).toLocal();
      }
      return DateFormat('d MMM yyyy, h:mm a').format(date);
    } catch (e) {
      debugPrint("⚠ Error parsing date: $dateString, Error: $e");
      return 'Invalid Date';
    }
  }

  String _formatPartNumber(dynamic partNumber) {
    if (partNumber == null) return 'N/A';
    if (partNumber is String) return partNumber;
    if (partNumber is List) return partNumber.join(', ');
    if (partNumber is int) return partNumber.toString();
    return 'Unknown';
  }

  String _formatNames(dynamic names) {
    if (names == null) return 'N/A';
    if (names is List) return names.join(', ');
    return names.toString();
  }

  String _formatValue(dynamic value) {
    debugPrint("🔍 Formatting value: $value, Type: ${value.runtimeType}");
    if (value == null) return 'N/A';
    if (value is String) return value.isEmpty ? 'N/A' : value;
    if (value is int || value is double) return value.toString();
    if (value is List) return value.join(', ');
    return value.toString();
  }

  void openDocument(String? docPath) async {
    if (docPath == null || docPath.isEmpty) {
      debugPrint("❌ Document path is empty.");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No document available")),
      );
      return;
    }

    const String baseUrl = "http://10.176.21.109:4000";
    final String cleanedPath = docPath.replaceAll('\\', '/').replaceFirst(RegExp(r'^/'), '');
    final String fullUrl = "$baseUrl/$cleanedPath";

    debugPrint("📂 Downloading document from: $fullUrl");

    try {
      final response = await http.get(Uri.parse(fullUrl));

      if (response.statusCode == 200) {
        final directory = await getApplicationDocumentsDirectory();
        final fileName = cleanedPath.split('/').last;
        final filePath = "${directory.path}/$fileName";
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);

        debugPrint("✅ Document downloaded: $filePath");

        final result = await OpenFile.open(filePath);
        debugPrint("📖 OpenFile result: ${result.message}");

        if (result.type != ResultType.done) {
          debugPrint("⚠ OpenFile failed: ${result.message}");
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Failed to open document: ${result.message}")),
          );
        }
      } else {
        debugPrint("❌ Failed to download document: ${response.statusCode}");
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Failed to download document")),
        );
      }
    } catch (e) {
      debugPrint("❌ Error opening document: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error opening document: $e")),
      );
    }
  }

  Future<Map<String, dynamic>> _getEmployeeSpecificDetails(Map<String, dynamic> task) async {
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final String? empId = prefs.getString("employeeID");
  debugPrint("🔍 Logged-in Employee ID: $empId");

  final employeeDetails = (task['employee_task_details'] as List<dynamic>?)?.firstWhere(
    (detail) => detail['employee_id'].toString() == empId,
    orElse: () => null,
  );

  if (employeeDetails != null) {
    debugPrint("🔍 Found employee-specific details: $employeeDetails");

    return {
      ...task,
      'actual_start_date': employeeDetails['actual_start_date'],
      'actual_end_date': employeeDetails['actual_end_date'],
      'total_working_days': employeeDetails['total_working_days'], // ✅ Already stored in DB
    };
  }

  debugPrint("⚠ No employee-specific details found for $empId");
  return task;
}


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        title: const Text("Completed Tasks", style: TextStyle(fontWeight: FontWeight.w500)),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Filter Tasks",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedMonth,
                        decoration: InputDecoration(
                          labelText: "Month",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          filled: true,
                          fillColor: Colors.grey[50],
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: months.map((month) => DropdownMenuItem(
                          value: month,
                          child: Text(month),
                        )).toList(),
                        onChanged: (value) {
                          setState(() {
                            selectedMonth = value;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: selectedYear,
                        decoration: InputDecoration(
                          labelText: "Year",
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                          filled: true,
                          fillColor: Colors.grey[50],
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        items: years.map((year) => DropdownMenuItem(
                          value: year,
                          child: Text(year),
                        )).toList(),
                        onChanged: (value) {
                          setState(() {
                            selectedYear = value;
                          });
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: fetchCompletedTasks,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[600],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      elevation: 0,
                    ),
                    child: const Text("Apply Filter", style: TextStyle(fontWeight: FontWeight.w500)),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text("Loading tasks...", style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }
    
    if (errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, color: Colors.red[300], size: 48),
              const SizedBox(height: 16),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: fetchCompletedTasks,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[600],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text("Retry"),
              ),
            ],
          ),
        ),
      );
    }
    
    if (completedTasks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.task_alt, color: Colors.grey, size: 48),
              SizedBox(height: 16),
              Text(
                "No completed tasks found",
                style: TextStyle(fontSize: 16, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: completedTasks.length,
      itemBuilder: (context, index) {
        final task = completedTasks[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        "Control No: ${_formatValue(task['control_number'])}",
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        "COMPLETED",
                        style: TextStyle(
                          color: Colors.green[700],
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildInfoRow("Part Number", _formatPartNumber(task['part_number'])),
                const SizedBox(height: 6),
                _buildInfoRow("Completed", _formatDate(task['actual_end_date'])),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _showTaskDetailsDialog(context, task),
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text("View Details"),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.blue[600],
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: TextStyle(color: Colors.grey[600], fontSize: 14),
          ),
        ),
        const Text(": ", style: TextStyle(color: Colors.grey)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  void _showTaskDetailsDialog(BuildContext context, Map<String, dynamic> task) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text("Loading details..."),
            ],
          ),
        );
      },
    );

    final jobDetails = await fetchJobDetails(
      _formatValue(task['control_number']),
      _formatValue(task['id']),
    );

    Navigator.of(context).pop();

    final mergedTask = await _getEmployeeSpecificDetails({
      ...task,
      if (jobDetails != null) ...jobDetails,
    });

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Task Details",
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildStatusIndicator(mergedTask),
                  const SizedBox(height: 16),
                  _buildJobInfoCard(mergedTask),
                  const SizedBox(height: 16),
                  _buildPartsCard(mergedTask),
                  if (mergedTask['doc_upload_path'] != null && mergedTask['doc_upload_path'].isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => openDocument(mergedTask['doc_upload_path']),
                            icon: const Icon(Icons.file_present_outlined, size: 18),
                            label: const Text("View Document"),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue[600],
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        );
      },
    );
  }

  Widget _buildStatusIndicator(Map<String, dynamic> task) {
    final status = task["status"]?.toString().toLowerCase() ?? "unknown";
    final color = {
      "completed": Colors.green,
      "on hold": Colors.orange,
      "ongoing": Colors.blue,
    }[status] ?? Colors.grey;

    return Row(
      children: [
        Icon(_getStatusIcon(status), color: color, size: 20),
        const SizedBox(width: 8),
        Text(
          status.toUpperCase(),
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  IconData _getStatusIcon(String status) {
    return {
      "completed": Icons.check_circle,
      "on hold": Icons.pause_circle,
      "ongoing": Icons.autorenew,
    }[status] ?? Icons.help_outline;
  }

  Widget _buildJobInfoCard(Map<String, dynamic> task) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
children: [
  _buildDetailRow("Control Number", _formatValue(task['control_number']), Icons.numbers),
  _buildDetailRow("Work Order Number", _formatValue(task['work_order_number']), Icons.receipt),
  _buildDetailRow("Project Code", _formatValue(task['project_code']), Icons.code),
  _buildDetailRow("Product Description", _formatValue(task['product_description']), Icons.description), 
  _buildDetailRow("Material Used", _formatValue(task['material_detail']), Icons.inventory), 
  _buildDetailRow("Assigned Employees", _formatNames(task['employee_names']), Icons.people),
  _buildDetailRow("Start Date", _formatDate(task['start_date']), Icons.calendar_today),
  _buildDetailRow("End Date", _formatDate(task['end_date']), Icons.calendar_today),
  _buildDetailRow("Actual Start Date", _formatDate(task['actual_start_date']), Icons.play_circle_outline),
  _buildDetailRow("Actual End Date", _formatDate(task['actual_end_date']), Icons.check_circle_outline),
  _buildDetailRow("Group", _formatValue(task['group_section']), Icons.group),
  _buildDetailRow("Priority", _formatValue(task['priority']), Icons.priority_high),
  _buildDetailRow("Total Working Days", _formatValue(task['total_working_days']), Icons.work),
  if (task['hold_start_date'] != null)
    _buildDetailRow("On Hold Since", _formatDate(task['hold_start_date']), Icons.pause_circle_outline),
],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String? value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                Text(value ?? "N/A", style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartsCard(Map<String, dynamic> task) {
    final parts = task['part_details'] ?? [];
    if (parts.isEmpty) return const SizedBox();

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Part Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...parts.map((part) => Column(
              children: [
                _buildDetailRow("Part Number", _formatValue(part['part_number']), Icons.confirmation_number),
                _buildDetailRow("Description", _formatValue(part['description']), Icons.description),
                _buildDetailRow("Quantity", _formatValue(part['quantity']), Icons.format_list_numbered),
                const Divider(),
              ],
            )),
          ],
        ),
      ),
    );
  }
}

String _formatTrades(List<dynamic>? employeeDetails) {
  if (employeeDetails == null) return 'N/A';
  final tradeSet = employeeDetails
      .map((e) => e['trade_name'])
      .where((trade) => trade != null && trade.toString().isNotEmpty)
      .toSet(); // Use set to avoid duplicates
  return tradeSet.isEmpty ? 'N/A' : tradeSet.join(', ');
}
