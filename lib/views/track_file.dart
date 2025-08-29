import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:intl/intl.dart';


class FileTrackingScreen extends StatefulWidget {
  const FileTrackingScreen({super.key});

  @override
  State<FileTrackingScreen> createState() => _FileTrackingScreenState();
}

class _FileTrackingScreenState extends State<FileTrackingScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>>? _jobDetails;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        shadowColor: Colors.black12,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Color(0xFF1E293B), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'File Tracking',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 20,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: const Color(0xFFE2E8F0),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search Section
            _buildSearchSection(),
            const SizedBox(height: 24),
            
            // Content Section
            _buildContentSection(),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchSection() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            child: const Icon(
              Icons.search_rounded,
              color: Color(0xFF64748B),
              size: 20,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              style: const TextStyle(
                fontSize: 16,
                color: Color(0xFF1E293B),
                fontWeight: FontWeight.w500,
              ),
              decoration: const InputDecoration(
                hintText: 'Enter control number...',
                hintStyle: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 16,
                  fontWeight: FontWeight.w400,
                ),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 16),
              ),
              onSubmitted: (value) => _performSearch(value),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close_rounded, color: Color(0xFF94A3B8), size: 20),
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _jobDetails = null;
                  _errorMessage = null;
                });
              },
            ),
          Container(
            margin: const EdgeInsets.only(right: 4),
            child: Material(
              color: const Color(0xFF3B82F6),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: () => _performSearch(_searchController.text),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  child: const Icon(
                    Icons.search_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContentSection() {
    if (_isLoading) {
      return _buildLoadingState();
    } else if (_errorMessage != null) {
      return _buildErrorState();
    } else if (_jobDetails != null && _jobDetails!.isNotEmpty) {
      return _buildJobDetails();
    } else {
      return _buildEmptyState();
    }
  }

  Widget _buildLoadingState() {
    return Container(
      padding: const EdgeInsets.all(48),
      child: const Column(
        children: [
          CircularProgressIndicator(
            strokeWidth: 3,
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B82F6)),
          ),
          SizedBox(height: 16),
          Text(
            'Searching...',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFDC2626),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              _errorMessage!,
              style: const TextStyle(
                color: Color(0xFFDC2626),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(48),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.folder_open_rounded,
              size: 48,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Ready to Track',
            style: TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Enter a control number above to start tracking your file',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 16,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
  // 🧩 Add this method inside the class
  String _formatDateTime(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return 'N/A';
    try {
      final date = DateTime.parse(dateStr);
      final formatter = DateFormat('dd-MM-yyyy • hh:mm a');
      return formatter.format(date);
    } catch (e) {
      return dateStr; // fallback if parsing fails
    }
  }
  Widget _buildJobDetails() {
    if (_jobDetails == null || _jobDetails!.isEmpty) {
      return _buildEmptyState();
    }

    final firstJob = _jobDetails![0];
    final partDetailsRaw = firstJob['part_details'];
    final partDetails = partDetailsRaw is List ? partDetailsRaw : [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Job Overview Card
        _buildJobOverviewCard(firstJob),
        const SizedBox(height: 24),

        // Part Details Section
        if (partDetails.isNotEmpty) ...[
          _buildSectionHeader('Part Details', Icons.inventory_2_outlined),
          const SizedBox(height: 12),
          ...partDetails.map((part) => _buildPartCard(part)),
          const SizedBox(height: 24),
        ],

        // Timeline Section
        _buildSectionHeader('Task Timeline', Icons.timeline_outlined),
        const SizedBox(height: 12),
        _buildTimeline(),
      ],
    );
  }

  Widget _buildJobOverviewCard(Map<String, dynamic> job) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Control Number Header
          RichText(
            text: TextSpan(
              children: [
                const TextSpan(
                  text: 'Control No: ',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                TextSpan(
                  text: '${job['control_number']}',
                  style: const TextStyle(
                    color: Color(0xFFE11D48),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (job['product_description'] != null) ...[
            const SizedBox(height: 8),
            Text(
              '${job['product_description']}',
              style: const TextStyle(
                color: Color(0xFF475569),
                fontSize: 16,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 20),
          
          // Job Details Grid
          Column(
            children: [
              _buildDetailRow(
                'Work Order',
                job['work_order_number'] ?? 'N/A',
                Icons.work_outline_rounded,
              ),
              _buildDetailRow(
                'Project Code',
                job['project_code'] ?? 'N/A',
                Icons.code_rounded,
              ),
              _buildDetailRow(
                'Group Section',
                job['group_section'] ?? 'N/A',
                Icons.group_work_outlined,
              ),
              _buildDetailRow(
                'Priority',
                job['priority'] ?? 'N/A',
                Icons.flag_outlined,
                isLast: true,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon, {bool isLast = false}) {
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 16,
              color: const Color(0xFF475569),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            '$label:',
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF3B82F6).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: const Color(0xFF3B82F6),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }

  Widget _buildPartCard(Map<String, dynamic> part) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoRow('Part Number:', part['part_number'] ?? 'N/A'),
          _buildInfoRow('Quantity:', part['quantity']?.toString() ?? 'N/A'),
          _buildInfoRow('Description:', part['description'] ?? 'N/A', isLast: true),
        ],
      ),
    );
  }

 Widget _buildTimeline() {
  return Column(
    children: _jobDetails!.asMap().entries.map((entry) {
      final index = entry.key;
      final job = entry.value;
      return _buildTimelineItem(
        name: job['employee_name'] ?? 'Unknown',
        position: job['trade_name'] ?? 'TBD',
        status: job['status'] ?? 'N/A',
        statusColor: _getStatusColor(job['status']),
        startDate: _formatDateTime(job['actual_start_date'] ?? job['start_date']),
        endDate: _formatDateTime(job['actual_end_date']),
        duration: job['total_working_days'] != null
            ? '${job['total_working_days']} days'
            : 'N/A',
        materialDetail: job['material_detail'] ?? 'N/A',
        isFirst: index == 0,
        isLast: index == _jobDetails!.length - 1,
        isCompleted: job['actual_end_date'] != null,
      );
    }).toList(),
  );
}

  Widget _buildTimelineItem({
    required String name,
    required String position,
    required String status,
    required Color statusColor,
    required String startDate,
    required String endDate,
    required String duration,
    required String materialDetail,
    required bool isFirst,
    required bool isLast,
    required bool isCompleted,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline indicator
          Column(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: isCompleted ? const Color(0xFF10B981) : const Color(0xFF3B82F6),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: (isCompleted ? const Color(0xFF10B981) : const Color(0xFF3B82F6))
                          .withOpacity(0.3),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(
                  isCompleted ? Icons.check_rounded : Icons.schedule_rounded,
                  color: Colors.white,
                  size: 12,
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 120,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xFFE2E8F0),
                        const Color(0xFFE2E8F0).withOpacity(0.3),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 16),
          
          // Content Card
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Employee Header
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFF3B82F6),
                              Color(0xFF1D4ED8),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            if (position.isNotEmpty)
                              Text(
                                position,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF64748B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ),
                      // Status Badge
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: statusColor.withOpacity(0.3)),
                        ),
                        child: Text(
                          status,
                          style: TextStyle(
                            fontSize: 12,
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Details
                  _buildInfoRow('Material Detail:', materialDetail),
                   if (startDate != 'N/A') 
                  _buildInfoRow('Started On:', startDate),
                   if (endDate != 'N/A') 
                  _buildInfoRow('Completed On:', endDate),
                   if (duration != 'N/A')
                  _buildInfoRow('Duration:', duration, isLast: true),

                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isLast = false}) {
    return Container(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String? status) {
    switch (status?.toUpperCase()) {
      case 'APPROVED':
      case 'COMPLETED':
        return const Color(0xFF10B981);
      case 'REVIEWED':
        return const Color(0xFFF59E0B);
      case 'INITIATED':
      case 'RECEIVED':
        return const Color(0xFF3B82F6);
      default:
        return const Color(0xFF6B7280);
    }
  }

  Future<void> _performSearch(String controlNumber) async {
    if (controlNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter a control number to search'),
          backgroundColor: const Color(0xFF3B82F6),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _jobDetails = null;
    });

    try {
      // Step 1: Check if control number exists
      final existsResponse = await http.get(
        Uri.parse('http://10.176.21.109:4000/api/control-number-exists/$controlNumber'),
      );
      if (existsResponse.statusCode == 200) {
        final existsData = json.decode(existsResponse.body);
        if (!existsData['exists']) {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Control number not found';
          });
          return;
        }
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Error checking control number: ${existsResponse.statusCode}';
        });
        return;
      }

      // Step 2: Fetch job details
      final jobResponse = await http.get(
        Uri.parse('http://10.176.21.109:4000/api/job-details/$controlNumber'),
      );

      if (jobResponse.statusCode == 200) {
        final jobData = json.decode(jobResponse.body);
        if (jobData['success']) {
          List<Map<String, dynamic>> jobDetailsList;
          if (jobData['job_details'] is List) {
            jobDetailsList = (jobData['job_details'] as List<dynamic>)
                .whereType<Map>()
                .cast<Map<String, dynamic>>()
                .toList();
          } else if (jobData['job_details'] is Map) {
            jobDetailsList = [jobData['job_details'] as Map<String, dynamic>];
          } else {
            setState(() {
              _isLoading = false;
              _errorMessage = 'Invalid job details format';
            });
            return;
          }

          if (jobDetailsList.isNotEmpty) {
            jobDetailsList.sort((a, b) {
              final dateA = a['actual_end_date']?.toString() ?? a['end_date']?.toString() ?? '';
              final dateB = b['actual_end_date']?.toString() ?? b['end_date']?.toString() ?? '';
              return dateB.compareTo(dateA);
            });
            setState(() {
              _jobDetails = jobDetailsList;
              _isLoading = false;
            });
          } else {
            setState(() {
              _isLoading = false;
              _errorMessage = 'No job details found';
            });
          }
        } else {
          setState(() {
            _isLoading = false;
            _errorMessage = jobData['message'] ?? 'Failed to fetch job details';
          });
        }
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Error fetching job details: ${jobResponse.statusCode}';
        });
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Network error: $e';
      });
    }
  }
}

