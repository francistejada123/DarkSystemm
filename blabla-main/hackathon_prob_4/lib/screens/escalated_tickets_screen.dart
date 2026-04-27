import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/ticket.dart';
import '../utils/download_helper.dart';
import 'ticket_detail_screen.dart';

class EscalatedTicketsScreen extends StatefulWidget {
  const EscalatedTicketsScreen({super.key});

  @override
  State<EscalatedTicketsScreen> createState() => _EscalatedTicketsScreenState();
}

class _EscalatedTicketsScreenState extends State<EscalatedTicketsScreen> {
  String _selectedCategory = 'all';
  final List<String> _categories = ['all', 'Academic', 'Financial', 'Welfare'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escalated Concerns'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Filter & Export
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.red.shade50,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'All escalated concerns exported by Category using CSV or PDF',
                  style: TextStyle(fontSize: 14, color: Colors.black87),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildDropdown<String>(
                        label: 'Category',
                        value: _selectedCategory,
                        items: _categories,
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedCategory = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => _exportCurrentList('csv'),
                      icon: const Icon(Icons.file_download),
                      label: const Text('CSV'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () => _exportCurrentList('pdf'),
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('PDF'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('tickets')
                  .where('status', isEqualTo: 'escalated')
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

                // Sort by escalatedAt descending in Dart to avoid Firestore composite index
                tickets.sort((a, b) {
                  final aDate = a.escalatedAt ?? DateTime(1970);
                  final bDate = b.escalatedAt ?? DateTime(1970);
                  return bDate.compareTo(aDate);
                });

                if (_selectedCategory != 'all') {
                  tickets = tickets
                      .where((t) => t.category == _selectedCategory)
                      .toList();
                }

                if (tickets.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.warning,
                            size: 80, color: Colors.red.shade300),
                        const SizedBox(height: 16),
                        Text('No escalated concerns',
                            style: TextStyle(color: Colors.grey.shade600)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: tickets.length,
                  itemBuilder: (context, index) {
                    final ticket = tickets[index];
                    return _buildTicketCard(ticket);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketCard(Ticket ticket) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TicketDetailScreen(ticket: ticket),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildStatusBadge(ticket.status),
                  const SizedBox(width: 8),
                  _buildCategoryBadge(ticket.category),
                  const Spacer(),
                  Text(
                    ticket.ticketNumber,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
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
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.grey.shade600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.person,
                      size: 14, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(
                    ticket.isAnonymous ? 'Anonymous' : ticket.studentName,
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(width: 16),
                  Icon(Icons.access_time,
                      size: 14, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(
                    _formatDate(ticket.submittedAt),
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
              if (ticket.escalationReason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    'Reason: ${ticket.escalationReason}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.red.shade800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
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

  Future<List<Ticket>> _getCurrentTickets() async {
    final snapshot = await FirebaseFirestore.instance
        .collection('tickets')
        .where('status', isEqualTo: 'escalated')
        .get();

    var tickets = snapshot.docs
        .map((doc) => Ticket.fromMap(doc.id, doc.data()))
        .toList();

    // Sort by escalatedAt descending in Dart to avoid Firestore composite index
    tickets.sort((a, b) {
      final aDate = a.escalatedAt ?? DateTime(1970);
      final bDate = b.escalatedAt ?? DateTime(1970);
      return bDate.compareTo(aDate);
    });

    if (_selectedCategory != 'all') {
      tickets = tickets.where((t) => t.category == _selectedCategory).toList();
    }
    return tickets;
  }

  Future<void> _exportCurrentList(String format) async {
    final tickets = await _getCurrentTickets();
    if (tickets.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No escalated concerns to export')),
        );
      }
      return;
    }

    if (format == 'csv') {
      final csv = _generateCsv(tickets);
      final bytes = Uint8List.fromList(utf8.encode(csv));
      await downloadFile(
        'escalated_concerns_${DateTime.now().millisecondsSinceEpoch}.csv',
        bytes,
        'text/csv',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('CSV export ready to download')),
        );
      }
    } else {
      final pdf = pw.Document();
      final headers = [
        'Ticket #',
        'Category',
        'Department',
        'Status',
        'Student',
        'Submitted',
        'Escalated At',
        'Escalation Reason',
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
          ticket.escalationReason,
        ];
      }).toList();

      pdf.addPage(
        pw.MultiPage(
          build: (context) => [
            pw.Header(
                level: 0,
                child: pw.Text('Escalated Concerns Report',
                    style: pw.TextStyle(fontSize: 24))),
            pw.SizedBox(height: 12),
            pw.Paragraph(
                text:
                    'Category: ${_selectedCategory == 'all' ? 'All' : _selectedCategory}'),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headers: headers,
              data: data,
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              cellAlignment: pw.Alignment.centerLeft,
              headerDecoration:
                  pw.BoxDecoration(color: PdfColors.red100),
              cellHeight: 20,
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.centerLeft,
                5: pw.Alignment.centerLeft,
                6: pw.Alignment.centerLeft,
                7: pw.Alignment.centerLeft,
              },
            ),
          ],
        ),
      );

      final bytes = await pdf.save();
      await downloadFile(
        'escalated_concerns_${DateTime.now().millisecondsSinceEpoch}.pdf',
        Uint8List.fromList(bytes),
        'application/pdf',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF export ready to download')),
        );
      }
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
        'Escalated At',
        'Escalation Reason',
      ],
      ...tickets.map((ticket) => [
            ticket.ticketNumber,
            ticket.category,
            ticket.assignedTo,
            ticket.status,
            ticket.isAnonymous ? 'Anonymous' : ticket.studentName,
            _formatDate(ticket.submittedAt),
            ticket.escalatedAt != null ? _formatDate(ticket.escalatedAt!) : '-',
            ticket.escalationReason,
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
