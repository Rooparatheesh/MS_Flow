import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'package:sign_up/views/ViewLeaveScreen.dart';

class AddLeaveScreen extends StatefulWidget {
  final String? employeeId;
  final String? employeeName;
  
  const AddLeaveScreen({
    super.key, 
    this.employeeId, 
    this.employeeName
  });

  @override
  _AddLeaveScreenState createState() => _AddLeaveScreenState();
}

class _AddLeaveScreenState extends State<AddLeaveScreen> {
  String? employeeId;
  String? employeeName;
  int? selectedLeaveType;
  String? halfDayPeriod;
  DateTime? startDate;
  DateTime? endDate;
  String reason = "";
  List<Map<String, dynamic>> leaveTypes = [];
  bool isLoading = false;

  final TextEditingController _startDateController = TextEditingController();
  final TextEditingController _endDateController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _loadEmployeeDetails();
    _fetchLeaveTypes();
  }

  @override
  void dispose() {
    _startDateController.dispose();
    _endDateController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _loadEmployeeDetails() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      setState(() {
        // Use widget parameters first, then fall back to SharedPreferences
        employeeId = widget.employeeId ?? prefs.getString("employeeID");
        employeeName = widget.employeeName ?? prefs.getString("employeeName");
      });
    } catch (e) {
      debugPrint("Error loading employee details: $e");
      _showSnackBar("Error loading employee details", isError: true);
    }
  }

  Future<void> _fetchLeaveTypes() async {
    setState(() => isLoading = true);
    
    try {
      final response = await http.get(
        Uri.parse('http://10.176.21.109:4000/api/leave_master'),
        headers: {'Content-Type': 'application/json'},
      );
      
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          leaveTypes = data.cast<Map<String, dynamic>>();
        });
      } else {
        throw Exception("Failed to load leave types: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error fetching leave types: $e");
      _showSnackBar("Failed to load leave types", isError: true);
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime now = DateTime.now();
    final DateTime initialDate = isStartDate 
        ? (startDate ?? now) 
        : (endDate ?? startDate ?? now);
    
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900), // Enable all past dates from year 1900
      lastDate: DateTime(now.year + 10), // Allow dates up to 10 years in the future
    );

    if (picked != null) {
      setState(() {
        if (isStartDate) {
          startDate = picked;
          _startDateController.text = _formatDate(picked);
          
          // Auto-adjust end date if it's before start date
          if (endDate != null && endDate!.isBefore(startDate!)) {
            endDate = startDate;
            _endDateController.text = _formatDate(startDate!);
          }
        } else {
          // Ensure end date is not before start date
          if (startDate != null && picked.isBefore(startDate!)) {
            _showSnackBar("End date cannot be before start date", isError: true);
            return;
          }
          endDate = picked;
          _endDateController.text = _formatDate(picked);
        }
      });
    }
  }

  String _formatDate(DateTime date) {
    return "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}";
  }

  bool get isHalfDayLeave {
    if (selectedLeaveType == null || leaveTypes.isEmpty) return false;
    
    try {
      final selectedType = leaveTypes.firstWhere(
        (type) => type['id'] == selectedLeaveType,
        orElse: () => <String, dynamic>{},
      );
      return selectedType['leave_type']?.toString().toLowerCase() == 'half day' ||
             selectedType['leave_type']?.toString().toLowerCase() == 'half';
    } catch (e) {
      debugPrint("Error checking half day leave: $e");
      return false;
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red[600] : Colors.green[600],
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<void> _submitLeaveRequest() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (employeeId == null || employeeName == null) {
      _showSnackBar("Employee details not found", isError: true);
      return;
    }

    if (startDate == null || endDate == null) {
      _showSnackBar("Please select start and end dates", isError: true);
      return;
    }

    if (isHalfDayLeave && halfDayPeriod == null) {
      _showSnackBar("Please select AM or PM for half day leave", isError: true);
      return;
    }

    setState(() => isLoading = true);

    try {
      final Map<String, dynamic> requestData = {
        "emp_id": employeeId,
        "emp_name": employeeName,
        "leave_type": selectedLeaveType,
        "start_date": startDate!.toIso8601String(),
        "end_date": endDate!.toIso8601String(),
        "reason": _reasonController.text.trim(),
      };

      // Add half day period only if it's a half day leave
      if (isHalfDayLeave && halfDayPeriod != null) {
        requestData["half_day_period"] = halfDayPeriod;
      }

      final response = await http.post(
        Uri.parse('http://10.176.21.109:4000/api/leaverequests'),
        headers: {"Content-Type": "application/json"},
        body: json.encode(requestData),
      );

      final responseData = json.decode(response.body);
      
      if (response.statusCode == 201 || response.statusCode == 200) {
        _showSnackBar(responseData['message'] ?? 'Leave request submitted successfully');
        Navigator.pop(context, true); // Return true to indicate success
      } else {
        _showSnackBar(
          responseData['message'] ?? 'Failed to submit leave request', 
          isError: true
        );
      }
    } catch (e) {
      debugPrint("Error submitting leave request: $e");
      _showSnackBar("Network error. Please try again.", isError: true);
    } finally {
      setState(() => isLoading = false);
    }
  }

  void _resetHalfDayPeriod() {
    if (!isHalfDayLeave) {
      halfDayPeriod = null;
    }
  }

void _navigateToViewLeave() {
  if (employeeId != null) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ViewLeaveScreen(employeeId: employeeId!),
      ),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Employee ID not found")),
    );
  }
}


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        title: const Text(
          "Leave Request", 
          style: TextStyle(fontWeight: FontWeight.w600)
        ),
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: TextButton.icon(
              onPressed: _navigateToViewLeave,
              icon: Icon(Icons.visibility, color: Colors.blue[600], size: 20),
              label: Text(
                "View Leave",
                style: TextStyle(color: Colors.blue[600], fontWeight: FontWeight.w600, fontSize: 14),
              ),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ),
        ],
      ),
      body: isLoading && leaveTypes.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Employee Info Card
                    _buildEmployeeInfoCard(),
                    
                    const SizedBox(height: 24),

                    // Leave Type Dropdown
                    _buildLeaveTypeDropdown(),

                    const SizedBox(height: 16),

                    // Half Day Period Dropdown (conditionally shown)
                    if (isHalfDayLeave) ...[
                      _buildHalfDayPeriodDropdown(),
                      const SizedBox(height: 16),
                    ],

                    // Date Selection Row
                    _buildDateSelectionRow(),

                    const SizedBox(height: 16),

                    // Reason Input
                    _buildReasonInput(),

                    const SizedBox(height: 32),

                    // Submit Button
                    _buildSubmitButton(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildEmployeeInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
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
      child: Row(
        children: [
          Icon(Icons.person_outline, color: Colors.blue[600], size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Employee',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  employeeName ?? 'Loading...',
                  style: const TextStyle(
                    fontSize: 16, 
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeaveTypeDropdown() {
    return DropdownButtonFormField<int>(
      decoration: InputDecoration(
        labelText: "Leave Type",
        prefixIcon: Icon(Icons.event_note, color: Colors.blue[600]),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.blue[600]!),
        ),
        filled: true,
        fillColor: Colors.white,
      ),
      value: selectedLeaveType,
      items: leaveTypes.map((type) {
        return DropdownMenuItem<int>(
          value: type['id'],
          child: Text(
            type['leave_type']?.toString() ?? 'Unknown',
            style: const TextStyle(fontSize: 16),
          ),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          selectedLeaveType = value;
          _resetHalfDayPeriod();
        });
      },
      validator: (value) => value == null ? "Please select a leave type" : null,
    );
  }

  Widget _buildHalfDayPeriodDropdown() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      child: DropdownButtonFormField<String>(
        decoration: InputDecoration(
          labelText: "Half Day Period",
          prefixIcon: Icon(Icons.schedule, color: Colors.orange[600]),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey[300]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.orange[600]!),
          ),
          filled: true,
          fillColor: Colors.orange[50],
        ),
        value: halfDayPeriod,
        items: const [
          DropdownMenuItem<String>(
            value: 'AM',
            child: Text('Morning (AM)', style: TextStyle(fontSize: 16)),
          ),
          DropdownMenuItem<String>(
            value: 'PM',
            child: Text('Afternoon (PM)', style: TextStyle(fontSize: 16)),
          ),
        ],
        onChanged: (value) => setState(() => halfDayPeriod = value),
        validator: (value) {
          if (isHalfDayLeave && value == null) {
            return "Please select AM or PM for half day leave";
          }
          return null;
        },
      ),
    );
  }

  Widget _buildDateSelectionRow() {
    return Row(
      children: [
        Expanded(
          child: TextFormField(
            controller: _startDateController,
            decoration: InputDecoration(
              labelText: "From Date",
              prefixIcon: Icon(Icons.calendar_today, color: Colors.green[600]),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.green[600]!),
              ),
              filled: true,
              fillColor: Colors.white,
            ),
            readOnly: true,
            onTap: () => _selectDate(context, true),
            validator: (value) => 
                value?.isEmpty ?? true ? "Please select start date" : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            controller: _endDateController,
            decoration: InputDecoration(
              labelText: "To Date",
              prefixIcon: Icon(Icons.calendar_today, color: Colors.red[600]),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.red[600]!),
              ),
              filled: true,
              fillColor: Colors.white,
            ),
            readOnly: true,
            onTap: () => _selectDate(context, false),
            validator: (value) => 
                value?.isEmpty ?? true ? "Please select end date" : null,
          ),
        ),
      ],
    );
  }

  Widget _buildReasonInput() {
    return TextFormField(
      controller: _reasonController,
      decoration: InputDecoration(
        labelText: "Reason for Leave",
        prefixIcon: Icon(Icons.edit_note, color: Colors.purple[600]),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.purple[600]!),
        ),
        filled: true,
        fillColor: Colors.white,
        alignLabelWithHint: true,
      ),
      maxLines: 3,
      maxLength: 200,
      onChanged: (value) => reason = value,
      validator: (value) => 
          value?.trim().isEmpty ?? true ? "Please enter reason for leave" : null,
    );
  }

  Widget _buildSubmitButton() {
    return ElevatedButton(
      onPressed: isLoading ? null : _submitLeaveRequest,
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blue[600],
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 2,
        shadowColor: Colors.blue.withOpacity(0.3),
      ),
      child: isLoading
          ? const SizedBox(
              height: 20,
              width: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          : const Text(
              "Submit Leave Request",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
    );
  }
}