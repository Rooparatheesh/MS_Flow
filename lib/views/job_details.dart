import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';

class JobDetailsScreen extends StatefulWidget {
  final int controlNumber;
  final int jobId;
  final VoidCallback? onJobCompleted;

  const JobDetailsScreen({super.key, required this.controlNumber, required this.jobId, this.onJobCompleted});

  @override
  State<JobDetailsScreen> createState() => _JobDetailsScreenState();
}

class _JobDetailsScreenState extends State<JobDetailsScreen> {
  Map<String, dynamic>? jobDetails;
  String? taskStatus;
  bool isLoading = true;
  bool isUpdating = false;
  String? errorMessage;
  int retryCount = 0;
  static const int maxRetries = 3;

  @override
  void initState() {
    super.initState();
    debugPrint("Initializing JobDetailsScreen with jobId: ${widget.jobId}, controlNumber: ${widget.controlNumber}");
    fetchData();
  }

  Future<void> fetchData() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      await Future.wait([
        fetchJobDetails(),
        fetchTaskStatus(),
      ]);
    } catch (e) {
      if (retryCount < maxRetries) {
        debugPrint("Retrying fetchData, attempt ${retryCount + 1}/$maxRetries");
        retryCount++;
        await Future.delayed(const Duration(milliseconds: 500));
        return fetchData();
      } else {
        setState(() {
          errorMessage = "Failed to fetch data after $maxRetries attempts: $e";
          isLoading = false;
        });
      }
    }
  }

  Future<void> fetchTaskStatus() async {
    final url = "http://10.176.21.109:4000/api/task-status/${widget.jobId}";

    try {
      debugPrint("Fetching task status from: $url");
      final response = await http.get(
        Uri.parse(url),
        headers: {"Accept": "application/json"},
      ).timeout(const Duration(seconds: 10));

      debugPrint("Task status API response status code: ${response.statusCode}");
      if (response.statusCode == 200) {
        if (!response.headers['content-type']!.contains('application/json')) {
          throw Exception("Server returned non-JSON response");
        }
        final data = jsonDecode(response.body);
        debugPrint("Task status API response: ${jsonEncode(data)}");
        if (data["success"] == true && data["data"] != null) {
          setState(() {
            taskStatus = data["data"]["status"]?.toString().toLowerCase() ?? "not started";
            jobDetails?["status"] = taskStatus;
            jobDetails?["hold_start_date"] = data["data"]["hold_start_date"];
            jobDetails?["hold_reason"] = data["data"]["hold_reason"];
            debugPrint("Normalized task status: $taskStatus");
            isLoading = false;
          });
        } else {
          throw Exception(data["message"] ?? "No task status found");
        }
      } else {
        throw Exception("HTTP ${response.statusCode}: ${response.reasonPhrase}");
      }
    } catch (e) {
      debugPrint("Error fetching task status: $e");
      setState(() {
        errorMessage = errorMessage ?? e.toString();
      });
      rethrow;
    }
  }

  Future<void> fetchJobDetails() async {
    final url = "http://10.176.21.109:4000/api/job-details/${widget.controlNumber}/${widget.jobId}";

    try {
      debugPrint("Fetching job details from: $url");
      final response = await http.get(
        Uri.parse(url),
        headers: {"Accept": "application/json"},
      ).timeout(const Duration(seconds: 10));

      debugPrint("Job details API response status code: ${response.statusCode}");
      if (response.statusCode == 200) {
        if (!response.headers['content-type']!.contains('application/json')) {
          throw Exception("Server returned non-JSON response");
        }
        final data = jsonDecode(response.body);
        debugPrint("Job details API response: ${jsonEncode(data)}");
        if (data["success"] == true && data["job_details"] != null) {
          setState(() {
            jobDetails = data["job_details"];
            jobDetails!["status"] = taskStatus ?? jobDetails!["status"]?.toString().toLowerCase() ?? "not started";
            debugPrint("Normalized job status: ${jobDetails!["status"]}");
            isLoading = false;
            retryCount = 0; // Reset retry count on success
          });
        } else {
          throw Exception(data["message"] ?? "No job details found");
        }
      } else {
        throw Exception("HTTP ${response.statusCode}: ${response.reasonPhrase}");
      }
    } catch (e) {
      debugPrint("Error fetching job details: $e");
      setState(() {
        errorMessage = errorMessage ?? e.toString();
        isLoading = false;
      });
      rethrow;
    }
  }

  Future<void> updateMaterialDetail(int jobId, String? materialDetail) async {
    try {
      debugPrint("Updating material detail for jobId: $jobId, material: $materialDetail");
      final response = await http.post(
        Uri.parse("http://10.176.21.109:4000/update-material-detail"),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
        },
        body: jsonEncode({
          "id": jobId,
          "material_detail": materialDetail,
        }),
      ).timeout(const Duration(seconds: 10));

      if (!response.headers['content-type']!.contains('application/json')) {
        throw Exception("Server returned non-JSON response: ${response.statusCode}");
      }

      final responseData = jsonDecode(response.body);
      debugPrint("Update material response: ${jsonEncode(responseData)}");
      if (response.statusCode != 200 || responseData["success"] != true) {
        throw Exception(responseData["message"] ?? "Failed to update material detail");
      }
    } catch (e) {
      debugPrint("Error updating material detail: $e");
      rethrow;
    }
  }

  Future<void> updateJobStatus(String status, {String? reason}) async {
    if (jobDetails == null || jobDetails?["status"] == status) {
      debugPrint("Skipping status update: jobDetails is null or status unchanged ($status)");
      return;
    }

    setState(() => isUpdating = true);

    try {
      debugPrint("Updating job status for jobId: ${widget.jobId} to status: $status, reason: $reason");
      final response = await http.post(
        Uri.parse("http://10.176.21.109:4000/update-job-status"),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
        },
        body: jsonEncode({
          "id": widget.jobId,
          "status": status,
          "reason": reason,
        }),
      ).timeout(const Duration(seconds: 10));

      if (!response.headers['content-type']!.contains('application/json')) {
        throw Exception("Server returned non-JSON response: ${response.statusCode} ${response.reasonPhrase}");
      }

      final responseData = jsonDecode(response.body);
      debugPrint("Update job status response: ${jsonEncode(responseData)}");
      if (response.statusCode == 200 && responseData["success"] == true) {
        setState(() {
          jobDetails?["status"] = status;
          taskStatus = status;
          if (status == "ongoing") {
            jobDetails?["actual_start_date"] = responseData["actual_start_date"] ?? jobDetails?["actual_start_date"];
            jobDetails?["hold_start_date"] = null;
            jobDetails?["hold_reason"] = null;
          } else if (status == "on hold") {
            jobDetails?["hold_start_date"] = responseData["hold_start_date"];
            jobDetails?["hold_reason"] = responseData["hold_reason"];
          } else if (status == "completed") {
            jobDetails?["actual_end_date"] = responseData["actual_end_date"];
            jobDetails?["total_working_days"] = responseData["total_working_days"];
            jobDetails?["hold_start_date"] = null;
            jobDetails?["hold_reason"] = null;
          }
        });

        // Force refresh to ensure latest data
        await fetchData();
        if (status == "ongoing" && jobDetails?["actual_start_date"] == null) {
          debugPrint("Warning: actual_start_date is still null after update to ongoing");
          _showErrorSnackbar("Failed to fetch updated start date. Please try again.");
        } else {
          _showSuccessSnackbar(responseData["message"] ?? "Job status updated to $status!");
          if (status == "completed") {
            widget.onJobCompleted?.call();
            if (mounted) Navigator.pop(context, true);
          }
        }
      } else {
        throw Exception(responseData["message"] ?? "Update failed: HTTP ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error updating job status: $e");
      _showErrorSnackbar("Failed to update job status: $e");
    } finally {
      if (mounted) setState(() => isUpdating = false);
    }
  }

  void _showSuccessSnackbar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showErrorSnackbar(String error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    debugPrint("Building JobDetailsScreen, jobDetails: ${jobDetails != null}, taskStatus: $taskStatus, isLoading: $isLoading, errorMessage: $errorMessage");
    return Scaffold(
      appBar: AppBar(
        title: const Text("Job Details"),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              retryCount = 0; // Reset retries on manual refresh
              fetchData();
            },
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (isLoading) return _buildLoadingView();
    if (errorMessage != null) return _buildErrorView();
    if (jobDetails == null || taskStatus == null) return _buildNoDataView();
    return _buildJobDetailsView();
  }

  Widget _buildLoadingView() {
    return const Center(child: CircularProgressIndicator());
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text(errorMessage!, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              retryCount = 0; // Reset retries on manual retry
              fetchData();
            },
            child: const Text("Retry"),
          ),
        ],
      ),
    );
  }

  Widget _buildNoDataView() {
    return const Center(child: Text("No job data available"));
  }

  Widget _buildJobDetailsView() {
    final status = taskStatus!;
    final isCompleted = status == "completed";
    debugPrint("Building job details view with status: $status, isCompleted: $isCompleted");

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildJobInfoCard(),
          const SizedBox(height: 16),
          _buildPartsCard(),
          if (!isCompleted) _buildActionButtons(status),
        ],
      ),
    );
  }

  Widget _buildJobInfoCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildStatusIndicator(),
            const SizedBox(height: 16),
            _buildDetailRow("Control Number", jobDetails!['control_number']?.toString(), Icons.numbers),
            _buildDetailRow("Work Order Number", jobDetails?['work_order_number']?.toString(), Icons.receipt),
            _buildDetailRow("Project Code", jobDetails?['project_code']?.toString(), Icons.code),
            _buildDetailRow("Product Description", jobDetails?['product_description']?.toString(), Icons.description),
            _buildDetailRow("Assigned Employees", _formatNames(jobDetails?['employee_names']), Icons.people),
            _buildDetailRow("Start Date", _formatDateTime(jobDetails?['start_date']), Icons.calendar_today),
            _buildDetailRow("End Date", _formatDateTime(jobDetails?['end_date']), Icons.calendar_today),
            _buildDetailRow("Actual Start Date", _formatDateTime(jobDetails?['actual_start_date']), Icons.play_circle_outline),
            _buildDetailRow("Actual End Date", _formatDateTime(jobDetails?['actual_end_date']), Icons.check_circle_outline),
            _buildDetailRow("Group", jobDetails?['group_section'], Icons.group),
            _buildDetailRow("Priority", jobDetails?['priority'], Icons.priority_high),
            if (jobDetails?['hold_start_date'] != null)
              _buildDetailRow("On Hold Since", _formatDateTime(jobDetails?['hold_start_date']), Icons.pause_circle_outline),
            if (jobDetails?['hold_reason'] != null)
              _buildDetailRow("Hold Reason", jobDetails?['hold_reason'], Icons.info),
            if (jobDetails?['total_working_days'] != null)
              _buildDetailRow("Total Working Days", jobDetails?['total_working_days'].toString(), Icons.work),
            if (jobDetails?['material_detail'] != null)
              _buildDetailRow("Material Details", jobDetails?['material_detail'], Icons.inventory),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicator() {
    final status = taskStatus!;
    final color = {
      "completed": Colors.green,
      "ongoing": Colors.blue,
      "on hold": Colors.orange,
      "not started": Colors.grey,
    }[status] ?? Colors.grey;

    return Row(
      children: [
        Icon(_getStatusIcon(status), color: color, size: 28),
        const SizedBox(width: 8),
        Text(
          "Status: ${status.toUpperCase()}",
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ],
    );
  }

  IconData _getStatusIcon(String status) {
    return {
      "completed": Icons.check_circle,
      "ongoing": Icons.autorenew,
      "on hold": Icons.pause_circle,
      "not started": Icons.hourglass_empty,
    }[status] ?? Icons.help_outline;
  }

  Widget _buildPartsCard() {
    final parts = jobDetails?['part_details'] ?? [];
    if (parts.isEmpty) return const SizedBox();

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("Part Details", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            ...parts.map((part) => Column(
              children: [
                _buildDetailRow("Part Number", part['part_number'], Icons.confirmation_number),
                _buildDetailRow("Description", part['description'], Icons.description),
                _buildDetailRow("Quantity", part['quantity']?.toString(), Icons.format_list_numbered),
                const Divider(),
              ],
            )),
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

  Widget _buildActionButtons(String status) {
    debugPrint("Building action buttons for status: '$status'");
    debugPrint("Status comparisons: not started=${status == 'not started'}, completed=${status == 'completed'}, ongoing=${status == 'ongoing'}, on hold=${status == 'on hold'}");

    final buttons = <Widget>[];
    if (status == "not started") {
      // buttons.add(
      //   _buildActionButton(
      //     "Accept",
      //     Icons.check_circle_outline,
      //     Colors.blue,
      //     () => updateJobStatus("ongoing"),
      //   ),
      // );
    } else if (status == "ongoing") {
      buttons.add(
        _buildActionButton(
          "Complete",
          Icons.check,
          Colors.green,
          _showCompleteDialog,
        ),
      );
      buttons.add(
        _buildActionButton(
          "Hold",
          Icons.pause,
          Colors.orange,
          _showHoldDialog,
        ),
      );
    } 

    debugPrint("Rendering ${buttons.length} action buttons");
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: buttons,
      ),
    );
  }

  Widget _buildActionButton(String text, IconData icon, Color color, VoidCallback onPressed) {
    return ElevatedButton.icon(
      onPressed: isUpdating ? null : onPressed,
      icon: Icon(icon, size: 20),
      label: Text(text),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }

  void _showCompleteDialog() {
    final materialController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Complete Job"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Enter material used:"),
              const SizedBox(height: 16),
              TextField(
                controller: materialController,
                decoration: const InputDecoration(
                  labelText: "Material Used",
                  border: OutlineInputBorder(),
                  hintText: "Enter materials used for this job",
                ),
                maxLines: 4,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _showRemarkDialog(materialController.text.trim());
            },
            child: const Text("Submit"),
          ),
        ],
      ),
    );
  }

  void _showRemarkDialog(String materialDetail) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Complete Job"),
        content: const Text("Any work remark you want to add?"),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                if (materialDetail.isNotEmpty) {
                  await updateMaterialDetail(widget.jobId, materialDetail);
                }
                await updateJobStatus("completed");
              } catch (e) {
                // Error already handled in updateMaterialDetail or updateJobStatus
              }
            },
            child: const Text("No"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _showWorkRemarkDialog(materialDetail);
            },
            child: const Text("Yes"),
          ),
        ],
      ),
    );
  }

  void _showWorkRemarkDialog(String materialDetail) {
    final remarkController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Enter Work Remarks"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text("Enter work remarks:"),
              const SizedBox(height: 16),
              TextField(
                controller: remarkController,
                decoration: const InputDecoration(
                  labelText: "Work Remarks",
                  border: OutlineInputBorder(),
                  hintText: "Enter additional remarks for this job",
                ),
                maxLines: 4,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              final remark = remarkController.text.trim().isNotEmpty ? remarkController.text.trim() : null;
              try {
                if (materialDetail.isNotEmpty) {
                  final combinedDetail = remark != null ? "$materialDetail\nRemarks: $remark" : materialDetail;
                  await updateMaterialDetail(widget.jobId, combinedDetail);
                } else if (remark != null) {
                  await updateMaterialDetail(widget.jobId, "Remarks: $remark");
                }
                await updateJobStatus("completed");
              } catch (e) {
                // Error already handled in updateMaterialDetail or updateJobStatus
              }
            },
            child: const Text("Confirm"),
          ),
        ],
      ),
    );
  }

  void _showHoldDialog() {
    String? selectedReason;
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text("Put Job On Hold"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text("Select reason:", style: TextStyle(fontWeight: FontWeight.bold)),
                  ...["High Priority", "Incomplete", "Unavailable", "Waiting for Parts", "Quality Issue", "Other"]
                      .map((reason) => RadioListTile<String>(
                            title: Text(reason),
                            value: reason,
                            groupValue: selectedReason,
                            onChanged: (value) => setState(() => selectedReason = value),
                          )),
                  const SizedBox(height: 16),
                  TextField(
                    controller: controller,
                    decoration: const InputDecoration(
                      labelText: "Additional comments",
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: selectedReason == null
                    ? null
                    : () {
                        final reason = controller.text.isEmpty
                            ? selectedReason!
                            : "${selectedReason!}: ${controller.text}";
                        Navigator.pop(context);
                        updateJobStatus("on hold", reason: reason);
                      },
                child: const Text("Confirm"),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatNames(String? names) {
    if (names == null || names.trim().isEmpty) return 'Not Assigned';
    List<String> nameList = names.split(',').map((e) => e.trim()).toList();
    return nameList.join(', ');
  }

  String _formatDateTime(dynamic dateTime) {
    if (dateTime == null) return 'N/A';
    try {
      final dt = DateTime.parse(dateTime.toString()).toLocal();
      return DateFormat('dd-MM-yyyy hh:mm a').format(dt);
    } catch (e) {
      return 'N/A';
    }
  }
}