import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/ticket.dart';
import '../utils/download_helper.dart';
import 'ticket_detail_screen.dart';
import 'api_key_settings_screen.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  String _selectedFilter = 'all';
  String _selectedCategory = 'all';
  String _selectedDepartment = 'all';
  final List<String> _categories = ['all', 'Academic', 'Financial', 'Welfare'];
  final List<String> _departments = ['all', 'academic', 'financial', 'welfare'];
  // Remove old metrics state and loading logic, use StreamBuilder instead

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ApiKeySettingsScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final authProvider = Provider.of<AuthProvider>(context, listen: false);
              await authProvider.signOut();
              if (!mounted) return;
              Navigator.pushReplacementNamed(context, '/login');
            },
            tooltip: 'Logout',
          ),
        ],
      ),
      body: Column(
        children: [
          // Real-time Metrics Cards
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('tickets').snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final tickets = snapshot.data!.docs;
              int total = tickets.length;
              int resolved = tickets.where((d) => d['status'] == 'resolved').length;
              int escalated = tickets.where((d) => d['status'] == 'escalated').length;
              double avgResponseTime = 0;
              int countWithRead = 0;
              for (var doc in tickets) {
                final data = doc.data() as Map<String, dynamic>;
                if (data['readAt'] != null && data['submittedAt'] != null) {
                  final submitted = (data['submittedAt'] as Timestamp).toDate();
                  final read = (data['readAt'] as Timestamp).toDate();
                  avgResponseTime += read.difference(submitted).inHours;
                  countWithRead++;
                }
              }
              avgResponseTime = countWithRead > 0 ? avgResponseTime / countWithRead : 0;
              double escalationRate = total > 0 ? (escalated / total) * 100 : 0;
              return SizedBox(
                height: 260,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: GridView.count(
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    childAspectRatio: 1.5,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    children: [
                      _buildMetricCard('Total Tickets', total, Colors.blue),
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, '/resolved_tickets'),
                        child: _buildMetricCard('Resolved', resolved, Colors.green),
                      ),
                      _buildMetricCard('Pending', total - resolved - escalated, Colors.orange),
                      GestureDetector(
                        onTap: () => Navigator.pushNamed(context, '/escalated_tickets'),
                        child: _buildMetricCard('Escalated', escalated, Colors.red),
                      ),
                      _buildMetricCard('Avg Response Time', '${avgResponseTime.toStringAsFixed(1)} hrs', Colors.purple),
                      _buildMetricCard('Escalation Rate', '${escalationRate.toStringAsFixed(1)}%', escalationRate > 10 ? Colors.red : Colors.green),
                    ],
                  ),
                ),
              );
            },
          ),

                // Filter Tabs
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Row(
                    children: [
                      _buildFilterChip('All', 'all'),
                      const SizedBox(width: 8),
                      _buildFilterChip('Pending', 'pending'),
                      const SizedBox(width: 8),
                      _buildFilterChip('Resolved', 'resolved'),
                      const SizedBox(width: 8),
                      _buildFilterChip('Escalated', 'escalated'),
                    ],
                  ),
                ),

                // Report Filters and Export
                Container(
                  width: double.infinity,
                  color: Colors.blue.shade50,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: const Text(
                    'Export current list by Category or Department using CSV or PDF',
                    style: TextStyle(fontSize: 14, color: Colors.black87),
                  ),
                ),
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('tickets')
                        .orderBy('submittedAt', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      var tickets = snapshot.data!.docs
                          .map((doc) => Ticket.fromMap(
                              doc.id, doc.data() as Map<String, dynamic>))
                          .toList();

                      if (_selectedFilter != 'all') {
                        tickets = tickets.where((t) {
                          if (_selectedFilter == 'pending') {
                            return t.status != 'resolved' &&
                                t.status != 'escalated';
                          } else if (_selectedFilter == 'resolved') {
                            return t.status == 'resolved';
                          } else if (_selectedFilter == 'escalated') {
                            return t.status == 'escalated';
                          }
                          return true;
                        }).toList();
                      }

                      if (_selectedCategory != 'all') {
                        tickets = tickets
                            .where((t) => t.category == _selectedCategory)
                            .toList();
                      }

                      if (_selectedDepartment != 'all') {
                        tickets = tickets
                            .where((t) =>
                                t.assignedTo.toLowerCase() ==
                                _selectedDepartment)
                            .toList();
                      }

                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _buildDropdown<String>(
                                    label: 'Category',
                                    value: _selectedCategory,
                                    items: _categories,
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(
                                            () => _selectedCategory = value);
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildDropdown<String>(
                                    label: 'Department',
                                    value: _selectedDepartment,
                                    items: _departments,
                                    onChanged: (value) {
                                      if (value != null) {
                                        setState(
                                            () => _selectedDepartment = value);
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  onPressed: tickets.isEmpty
                                      ? null
                                      : () => _exportCsv(tickets),
                                  icon: const Icon(Icons.file_download),
                                  label: const Text('CSV'),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: tickets.isEmpty
                                      ? null
                                      : () => _exportPdf(tickets),
                                  icon: const Icon(Icons.picture_as_pdf),
                                  label: const Text('PDF'),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: tickets.isEmpty
                                ? Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.inbox,
                                            size: 80,
                                            color: Colors.grey.shade400),
                                        const SizedBox(height: 16),
                                        Text('No tickets',
                                            style: TextStyle(
                                                color: Colors.grey.shade600)),
                                      ],
                                    ),
                                  )
                                : ListView.builder(
                                    padding: const EdgeInsets.all(12),
                                    itemCount: tickets.length,
                                    itemBuilder: (context, index) {
                                      final ticket = tickets[index];
                                      return Card(
                                        margin:
                                            const EdgeInsets.only(bottom: 12),
                                        elevation: 2,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: InkWell(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    TicketDetailScreen(
                                                        ticket: ticket),
                                              ),
                                            );
                                          },
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    _buildStatusBadge(
                                                        ticket.status),
                                                    const SizedBox(width: 8),
                                                    _buildCategoryBadge(
                                                        ticket.category),
                                                    const Spacer(),
                                                    Text(
                                                      ticket.ticketNumber,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Colors
                                                            .grey.shade600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),
                                                Text(
                                                  ticket.title,
                                                  style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  ticket.description,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      color:
                                                          Colors.grey.shade600),
                                                ),
                                                const SizedBox(height: 8),
                                                Row(
                                                  children: [
                                                    Icon(Icons.person,
                                                        size: 14,
                                                        color: Colors
                                                            .grey.shade500),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      ticket.isAnonymous
                                                          ? 'Anonymous'
                                                          : ticket.studentName,
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          color: Colors
                                                              .grey.shade600),
                                                    ),
                                                    const SizedBox(width: 16),
                                                    Icon(Icons.access_time,
                                                        size: 14,
                                                        color: Colors
                                                            .grey.shade500),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      _formatDate(
                                                          ticket.submittedAt),
                                                      style: TextStyle(
                                                          fontSize: 12,
                                                          color: Colors
                                                              .grey.shade600),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildMetricCard(String title, dynamic value, Color color) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color, color.withValues(alpha: 0.7)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value.toString(),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white70,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    return FilterChip(
      label: Text(label),
      selected: _selectedFilter == value,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = selected ? value : 'all';
        });
      },
      selectedColor: Colors.blue.shade100,
      checkmarkColor: Colors.blue,
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String text;
    switch (status) {
      case 'submitted':
        color = Colors.orange;
        text = 'SUBMITTED';
        break;
      case 'routed':
        color = Colors.blue;
        text = 'ROUTED';
        break;
      case 'read':
        color = Colors.cyan;
        text = 'READ';
        break;
      case 'screened':
        color = Colors.purple;
        text = 'SCREENED';
        break;
      case 'resolved':
        color = Colors.green;
        text = 'RESOLVED';
        break;
      case 'escalated':
        color = Colors.red;
        text = 'ESCALATED';
        break;
      default:
        color = Colors.grey;
        text = status.toUpperCase();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildCategoryBadge(String category) {
    Color color;
    switch (category) {
      case 'Academic':
        color = Colors.blue.shade300;
        break;
      case 'Financial':
        color = Colors.green.shade300;
        break;
      case 'Welfare':
        color = Colors.orange.shade300;
        break;
      default:
        color = Colors.grey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        category,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildDropdown<T>({
    required String label,
    required T value,
    required List<T> items,
    required ValueChanged<T?> onChanged,
  }) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          items: items.map((item) {
            return DropdownMenuItem<T>(
              value: item,
              child: Text(item.toString().toUpperCase()),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Future<void> _exportCsv(List<Ticket> tickets) async {
    final csv = _generateCsv(tickets);
    final bytes = Uint8List.fromList(utf8.encode(csv));
    await downloadFile(
        'concern_report_${DateTime.now().millisecondsSinceEpoch}.csv',
        bytes,
        'text/csv');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV export ready to download')),
      );
    }
  }

  Future<void> _exportPdf(List<Ticket> tickets) async {
    final pdf = pw.Document();

    final headers = [
      'Ticket #',
      'Category',
      'Department',
      'Status',
      'Student',
      'Submitted',
      'Escalated',
    ];

    final data = tickets.map((ticket) {
      return [
        ticket.ticketNumber,
        ticket.category,
        ticket.assignedTo,
        ticket.status,
        ticket.isAnonymous ? 'Anonymous' : ticket.studentName,
        _formatDate(ticket.submittedAt),
        ticket.escalatedAt != null ? _formatDate(ticket.escalatedAt!) : '-',
      ];
    }).toList();

    pdf.addPage(
      pw.MultiPage(
        build: (context) => [
          pw.Header(
              level: 0,
              child:
                  pw.Text('Concern Report', style: pw.TextStyle(fontSize: 24))),
          pw.SizedBox(height: 12),
          pw.Paragraph(
              text:
                  'Category: ${_selectedCategory == 'all' ? 'All' : _selectedCategory}'),
          pw.Paragraph(
              text:
                  'Department: ${_selectedDepartment == 'all' ? 'All' : _selectedDepartment}'),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: data,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellAlignment: pw.Alignment.centerLeft,
            headerDecoration: pw.BoxDecoration(color: PdfColors.grey300),
            cellHeight: 20,
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerLeft,
              5: pw.Alignment.centerLeft,
              6: pw.Alignment.centerLeft,
            },
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    await downloadFile(
        'concern_report_${DateTime.now().millisecondsSinceEpoch}.pdf',
        Uint8List.fromList(bytes),
        'application/pdf');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PDF export ready to download')),
      );
    }
  }

  String _generateCsv(List<Ticket> tickets) {
    final rows = <List<String>>[
      [
        'Ticket #',
        'Category',
        'Department',
        'Status',
        'Student',
        'Submitted',
        'Escalated'
      ],
      ...tickets.map((ticket) => [
            ticket.ticketNumber,
            ticket.category,
            ticket.assignedTo,
            ticket.status,
            ticket.isAnonymous ? 'Anonymous' : ticket.studentName,
            _formatDate(ticket.submittedAt),
            ticket.escalatedAt != null ? _formatDate(ticket.escalatedAt!) : '-',
          ]),
    ];

    return rows.map((row) {
      return row.map((cell) {
        final escaped = cell.replaceAll('"', '""');
        return '"$escaped"';
      }).join(',');
    }).join('\n');
  }

  String _formatDate(DateTime date) {
    return '${date.month}/${date.day}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
