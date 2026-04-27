import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/ticket_provider.dart';
import '../models/ticket.dart';

class StaffDashboard extends StatefulWidget {
  const StaffDashboard({super.key});

  @override
  State<StaffDashboard> createState() => _StaffDashboardState();
}

class _StaffDashboardState extends State<StaffDashboard> {
  String _selectedFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final department = authProvider.currentUser?.department ?? 'academic';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Staff Dashboard'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final navigator = Navigator.of(context);
              await authProvider.signOut();
              if (!mounted) return;
              navigator.pushReplacementNamed('/login');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter tabs
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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

          // Tickets list
          Expanded(
            child: StreamBuilder<List<Ticket>>(
              stream: _getTicketsStream(department),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                var tickets = snapshot.data!;
                if (_selectedFilter != 'all') {
                  tickets = tickets.where((t) {
                    if (_selectedFilter == 'pending') {
                      return t.status != 'resolved' && t.status != 'escalated';
                    } else if (_selectedFilter == 'resolved') {
                      return t.status == 'resolved';
                    } else if (_selectedFilter == 'escalated') {
                      return t.status == 'escalated';
                    }
                    return true;
                  }).toList();
                }

                if (tickets.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox, size: 80, color: Colors.grey.shade400),
                        const SizedBox(height: 16),
                        Text('No tickets', style: TextStyle(color: Colors.grey.shade600)),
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
                            MaterialPageRoute(
                              builder: (_) => StaffTicketDetailScreen(ticket: ticket),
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
                                  Icon(Icons.person, size: 14, color: Colors.grey.shade500),
                                  const SizedBox(width: 4),
                                  Text(
                                    ticket.isAnonymous ? 'Anonymous' : ticket.studentName,
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                  ),
                                  const SizedBox(width: 16),
                                  Icon(Icons.access_time, size: 14, color: Colors.grey.shade500),
                                  const SizedBox(width: 4),
                                  Text(
                                    _formatDate(ticket.submittedAt),
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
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
          ),
        ],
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

  Stream<List<Ticket>> _getTicketsStream(String department) {
    final ticketProvider = Provider.of<TicketProvider>(context, listen: false);
    return ticketProvider.departmentTicketsStream(department);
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

// Staff Ticket Detail Screen with action buttons
class StaffTicketDetailScreen extends StatefulWidget {
  final Ticket ticket;
  const StaffTicketDetailScreen({super.key, required this.ticket});

  @override
  State<StaffTicketDetailScreen> createState() => _StaffTicketDetailScreenState();
}

class _StaffTicketDetailScreenState extends State<StaffTicketDetailScreen> {
  final _resolutionController = TextEditingController();
  bool _isProcessing = false;

  Future<void> _updateStatus(String newStatus, {String? notes}) async {
    setState(() => _isProcessing = true);

    try {
      final ticketProvider = Provider.of<TicketProvider>(context, listen: false);
      await ticketProvider.updateTicketStatus(widget.ticket.id, newStatus, notes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status updated to $newStatus'), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _showResolutionDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Resolve Concern'),
        content: TextField(
          controller: _resolutionController,
          decoration: const InputDecoration(
            labelText: 'Resolution Notes',
            hintText: 'Describe how this concern was resolved...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Resolve'),
          ),
        ],
      ),
    );

    if (result == true && _resolutionController.text.isNotEmpty) {
      await _updateStatus('resolved', notes: _resolutionController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.ticket.ticketNumber),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Timeline
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Status Timeline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    _buildTimelineItem('Submitted', widget.ticket.submittedAt, true),
                    _buildTimelineItem('Routed', widget.ticket.submittedAt, widget.ticket.status != 'submitted'),
                    _buildTimelineItem('Read', widget.ticket.readAt, widget.ticket.status != 'submitted' && widget.ticket.status != 'routed'),
                    _buildTimelineItem('Screened', widget.ticket.screenedAt,
                        widget.ticket.status == 'screened' || widget.ticket.status == 'resolved' || widget.ticket.status == 'escalated'),
                    _buildTimelineItem('Resolved', widget.ticket.resolvedAt, widget.ticket.status == 'resolved'),
                    if (widget.ticket.status == 'escalated')
                      _buildTimelineItem('Escalated', widget.ticket.escalatedAt, true, isError: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Ticket Details
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Ticket Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    _buildDetailRow('Student', widget.ticket.isAnonymous ? 'Anonymous' : widget.ticket.studentName),
                    _buildDetailRow('Title', widget.ticket.title),
                    _buildDetailRow('Category', widget.ticket.category),
                    _buildDetailRow('Status', widget.ticket.status.toUpperCase()),
                    const SizedBox(height: 12),
                    const Text('Description', style: TextStyle(fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    Text(widget.ticket.description),
                    if (widget.ticket.resolution.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Resolution', style: TextStyle(fontWeight: FontWeight.w500, color: Colors.green)),
                      const SizedBox(height: 4),
                      Text(widget.ticket.resolution),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Action Buttons (only for pending tickets)
            if (widget.ticket.status != 'resolved' && widget.ticket.status != 'escalated')
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Actions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          if (widget.ticket.status == 'routed')
                            ElevatedButton.icon(
                              onPressed: _isProcessing ? null : () => _updateStatus('read'),
                              icon: const Icon(Icons.mark_email_read),
                              label: const Text('Mark as Read'),
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.cyan),
                            ),
                          if (widget.ticket.status == 'read')
                            ElevatedButton.icon(
                              onPressed: _isProcessing ? null : () => _updateStatus('screened'),
                              icon: const Icon(Icons.verified),
                              label: const Text('Screen Ticket'),
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.purple),
                            ),
                          if (widget.ticket.status == 'screened')
                            ElevatedButton.icon(
                              onPressed: _isProcessing ? null : _showResolutionDialog,
                              icon: const Icon(Icons.check_circle),
                              label: const Text('Resolve'),
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineItem(String title, DateTime? date, bool isCompleted, {bool isError = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isCompleted ? (isError ? Colors.red : Colors.green) : Colors.grey.shade300,
            ),
            child: Icon(
              isCompleted ? (isError ? Icons.warning : Icons.check) : Icons.schedule,
              size: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w500, color: isCompleted ? Colors.black : Colors.grey)),
                if (date != null)
                  Text(
                    _formatDateTime(date),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w500, color: Colors.grey))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime date) {
    return '${date.month}/${date.day}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}