import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../providers/ticket_provider.dart';
import '../providers/auth_provider.dart';
import '../models/ticket.dart';
import '../utils/download_helper.dart';
import 'ticket_detail_screen.dart';

class MyTicketsScreen extends StatelessWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ticketProvider = Provider.of<TicketProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Concerns'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final authProvider = Provider.of<AuthProvider>(context, listen: false);
              await authProvider.signOut();
              if (!context.mounted) return;
              Navigator.pushReplacementNamed(context, '/login');
            },
            tooltip: 'Logout',
          ),
        ],
      ),
      body: StreamBuilder<List<Ticket>>(
        stream: ticketProvider.studentTicketsStream(authProvider.currentUser!.id),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final tickets = snapshot.data!;
          if (tickets.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text('No concerns yet', style: TextStyle(color: Colors.grey.shade600)),
                  const SizedBox(height: 8),
                  const Text('Tap + to submit your first concern'),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: tickets.length,
            itemBuilder: (context, index) {
              final ticket = tickets[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => TicketDetailScreen(ticket: ticket)),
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
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          ticket.title,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                            Icon(Icons.access_time, size: 14, color: Colors.grey.shade500),
                            const SizedBox(width: 4),
                            Text(
                              _formatDate(ticket.submittedAt),
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                            ),
                            const Spacer(),
                            if (ticket.status == 'resolved' || ticket.status == 'escalated')
                              IconButton(
                                icon: const Icon(Icons.file_download),
                                tooltip: 'Export',
                                onPressed: () => _showExportDialog(context, ticket),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.pushNamed(context, '/submit');
        },
        backgroundColor: Colors.blue,
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showExportDialog(BuildContext context, Ticket ticket) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export Concern'),
        content: const Text('Choose your preferred export format:'),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _exportSingleTicketCsv(context, ticket);
            },
            icon: const Icon(Icons.file_download, color: Colors.green),
            label: const Text('CSV'),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _exportSingleTicketPdf(context, ticket);
            },
            icon: const Icon(Icons.picture_as_pdf, color: Colors.red),
            label: const Text('PDF'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportSingleTicketCsv(BuildContext context, Ticket ticket) async {
    final csv = _ticketToCsv(ticket);
    final bytes = Uint8List.fromList(utf8.encode(csv));
    await downloadFile('ticket_${ticket.ticketNumber}.csv', bytes, 'text/csv');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket exported as CSV')),
      );
    }
  }

  Future<void> _exportSingleTicketPdf(BuildContext context, Ticket ticket) async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (pw.Context context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Ticket Details', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 12),
            pw.Text('Ticket Number: ${ticket.ticketNumber}'),
            pw.Text('Title: ${ticket.title}'),
            pw.Text('Description: ${ticket.description}'),
            pw.Text('Category: ${ticket.category}'),
            pw.Text('Status: ${ticket.status}'),
            pw.Text('Submitted At: ${_formatDate(ticket.submittedAt)}'),
            pw.Text('Resolution: ${ticket.resolution}'),
            pw.Text('Escalation Reason: ${ticket.escalationReason}'),
          ],
        ),
      ),
    );
    final bytes = await pdf.save();
    await downloadFile('ticket_${ticket.ticketNumber}.pdf', Uint8List.fromList(bytes), 'application/pdf');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket exported as PDF')),
      );
    }
  }

  String _ticketToCsv(Ticket ticket) {
    final fields = [
      'Ticket Number', 'Title', 'Description', 'Category', 'Status', 'Submitted At', 'Resolution', 'Escalation Reason'
    ];
    final values = [
      ticket.ticketNumber,
      ticket.title,
      ticket.description.replaceAll('\n', ' '),
      ticket.category,
      ticket.status,
      _formatDate(ticket.submittedAt),
      ticket.resolution,
      ticket.escalationReason,
    ];
    return fields.join(',') + '\n' + values.map((v) => '"${v.replaceAll('"', '""')}"').join(',');
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String text;
    switch (status) {
      case 'submitted': color = Colors.orange; text = 'SUBMITTED'; break;
      case 'routed': color = Colors.blue; text = 'ROUTED'; break;
      case 'read': color = Colors.cyan; text = 'READ'; break;
      case 'screened': color = Colors.purple; text = 'SCREENED'; break;
      case 'resolved': color = Colors.green; text = 'RESOLVED'; break;
      case 'escalated': color = Colors.red; text = 'ESCALATED'; break;
      default: color = Colors.grey; text = status.toUpperCase();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
    );
  }

  Widget _buildCategoryBadge(String category) {
    Color color;
    switch (category) {
      case 'Academic': color = Colors.blue.shade300; break;
      case 'Financial': color = Colors.green.shade300; break;
      case 'Welfare': color = Colors.orange.shade300; break;
      default: color = Colors.grey;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Text(category, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.month}/${date.day}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}

