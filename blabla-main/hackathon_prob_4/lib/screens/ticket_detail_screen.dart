import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import '../models/ticket.dart';
import '../models/ticket_comment.dart';
import '../providers/auth_provider.dart';
import '../providers/ticket_provider.dart';
import '../services/ai_chatbot_service.dart';

class TicketDetailScreen extends StatefulWidget {
  final Ticket ticket;

  const TicketDetailScreen({super.key, required this.ticket});

  @override
  State<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends State<TicketDetailScreen> {
  final _feedbackController = TextEditingController();
  final _resolutionController = TextEditingController();
  final _firestore = FirebaseFirestore.instance;
  bool _isAddingFeedback = false;
  bool _isProcessing = false;
  bool _showDescriptionDetails = false;
  // Removed AI response toggle for students

  @override
  void initState() {
    super.initState();
    _feedbackController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    _resolutionController.dispose();
    super.dispose();
  }

  Future<void> _updateStatus(String newStatus, {String? notes}) async {
    setState(() => _isProcessing = true);

    try {
      final ticketProvider = Provider.of<TicketProvider>(context, listen: false);
      await ticketProvider.updateTicketStatus(widget.ticket.id, newStatus, notes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status updated to $newStatus'),
            backgroundColor: Colors.green,
          ),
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
      if (mounted) setState(() => _isProcessing = false);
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

  bool _isRelatedContent(String text) {
    final normalized = text.toLowerCase();
    return normalized.contains('exam') || normalized.contains('quiz') ||
        normalized.contains('assignment') || normalized.contains('project') ||
        normalized.contains('attendance') || normalized.contains('permission') ||
        normalized.contains('absence') || normalized.contains('test') ||
        normalized.contains('grade') || normalized.contains('failed') ||
        normalized.contains('review') || normalized.contains('academic') ||
        normalized.contains('welfare') || normalized.contains('counseling') ||
        normalized.contains('mental') || normalized.contains('stress') ||
        normalized.contains('anxiety') || normalized.contains('bullying') ||
        normalized.contains('harassment') || normalized.contains('abuse') ||
        normalized.contains('personal') || normalized.contains('family') ||
        normalized.contains('relationship') || normalized.contains('emergency') ||
        normalized.contains('financial') || normalized.contains('tuition') ||
        normalized.contains('fee') || normalized.contains('payment') ||
        normalized.contains('scholarship') || normalized.contains('grant') ||
        normalized.contains('aid') || normalized.contains('budget') ||
        normalized.contains('money') || normalized.contains('expense') ||
        normalized.contains('loan') || normalized.contains('debt') ||
        normalized.contains('borrow');
  }

  Future<void> _addFeedback() async {
    if (_feedbackController.text.trim().isEmpty) return;

    setState(() => _isAddingFeedback = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.currentUser;

      if (user == null) throw Exception('Not logged in');

      final comment = TicketComment(
        id: '',
        ticketId: widget.ticket.id,
        userId: user.id,
        userName: user.name,
        userRole: user.role,
        message: _feedbackController.text.trim(),
        createdAt: DateTime.now(),
        isAiResponse: false,
      );

      await _firestore.collection('ticket_comments').add(comment.toMap());

      // If admin, also generate and save AI response
      if (user.role == 'admin') {
        final aiResponse = await AiChatbotService.generateResponse(
          _feedbackController.text.trim(),
          widget.ticket.description,
        );
        final aiComment = TicketComment(
          id: '',
          ticketId: widget.ticket.id,
          userId: 'ai',
          userName: 'AI Assistant',
          userRole: 'ai',
          message: aiResponse,
          createdAt: DateTime.now(),
          isAiResponse: true,
        );
        await _firestore.collection('ticket_comments').add(aiComment.toMap());
      }

      _feedbackController.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('✅ Feedback added!'),
              backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isAddingFeedback = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final isAdmin = authProvider.currentUser?.role == 'admin';
    final isDescriptionRelated = _isRelatedContent(widget.ticket.description);
    final isFeedbackRelated = _feedbackController.text.trim().isEmpty ||
        _isRelatedContent(_feedbackController.text);
    final shouldShowWarning = !isDescriptionRelated ||
        (_feedbackController.text.trim().isNotEmpty && !isFeedbackRelated);
    final isRelatedContent = isDescriptionRelated && isFeedbackRelated;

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
                    const Text('Status Timeline',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    _buildTimelineItem(
                        'Submitted', widget.ticket.submittedAt, true),
                    _buildTimelineItem('Routed', widget.ticket.submittedAt,
                        widget.ticket.status != 'submitted'),
                    _buildTimelineItem(
                        'Read',
                        widget.ticket.readAt,
                        widget.ticket.status != 'submitted' &&
                            widget.ticket.status != 'routed'),
                    _buildTimelineItem(
                        'Screened',
                        widget.ticket.screenedAt,
                        widget.ticket.status == 'screened' ||
                            widget.ticket.status == 'resolved' ||
                            widget.ticket.status == 'escalated'),
                    _buildTimelineItem('Resolved', widget.ticket.resolvedAt,
                        widget.ticket.status == 'resolved'),
                    if (widget.ticket.status == 'escalated')
                      _buildTimelineItem(
                          'Escalated', widget.ticket.escalatedAt, true,
                          isError: true),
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
                    const Text('Ticket Details',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    _buildDetailRow('Title', widget.ticket.title),
                    _buildDetailRow('Category', widget.ticket.category),
                    _buildDetailRow(
                        'Status', widget.ticket.status.toUpperCase()),
                    _buildDetailRow('Assigned To', widget.ticket.assignedTo),
                    _buildDetailRow('Priority', widget.ticket.priority),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () {
                        setState(() =>
                            _showDescriptionDetails = !_showDescriptionDetails);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.blue.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: const Text('Description',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14)),
                                ),
                                Icon(_showDescriptionDetails
                                    ? Icons.expand_less
                                    : Icons.expand_more),
                              ],
                            ),
                            if (_showDescriptionDetails)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(widget.ticket.description),
                              ),
                            if (!_showDescriptionDetails)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  widget.ticket.description.length > 100
                                      ? '${widget.ticket.description.substring(0, 100)}...'
                                      : widget.ticket.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.ticket.resolution.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Resolution',
                          style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.green)),
                      const SizedBox(height: 4),
                      Text(widget.ticket.resolution),
                    ],
                    if (widget.ticket.escalationReason.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const Text('Escalation Reason',
                          style: TextStyle(
                              fontWeight: FontWeight.w500, color: Colors.red)),
                      const SizedBox(height: 4),
                      Text(widget.ticket.escalationReason),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Admin Action Buttons
            if (isAdmin && widget.ticket.status != 'resolved')
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Actions',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          if (widget.ticket.status == 'routed')
                            ElevatedButton.icon(
                              onPressed:
                                  _isProcessing ? null : () => _updateStatus('read'),
                              icon: const Icon(Icons.mark_email_read),
                              label: const Text('Mark as Read'),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.cyan),
                            ),
                          if (widget.ticket.status == 'read')
                            ElevatedButton.icon(
                              onPressed: _isProcessing
                                  ? null
                                  : () => _updateStatus('screened'),
                              icon: const Icon(Icons.verified),
                              label: const Text('Screen Ticket'),
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.purple),
                            ),
                          if (widget.ticket.status == 'screened' || widget.ticket.status == 'escalated' || widget.ticket.status == 'pending')
                            Row(
                              children: [
                                ElevatedButton.icon(
                                  onPressed: _isProcessing ? null : _showResolutionDialog,
                                  icon: const Icon(Icons.check_circle),
                                  label: const Text('Resolve'),
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.green),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  onPressed: _isProcessing ? null : () => _updateStatus('escalated'),
                                  icon: const Icon(Icons.warning),
                                  label: const Text('Escalate'),
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.red),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 16),

            // Admin/AI Feedback Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Admin/AI Feedback',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),

                    // Only admin can add feedback
                    if (isAdmin && widget.ticket.status != 'resolved' && widget.ticket.status != 'escalated') ...[
                      TextField(
                        controller: _feedbackController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: 'Add feedback for the student...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade50,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _isAddingFeedback ? null : _addFeedback,
                          icon: const Icon(Icons.send),
                          label: Text(_isAddingFeedback
                              ? 'Sending...'
                              : 'Send Feedback'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Feedback List
                    StreamBuilder<QuerySnapshot>(
                      stream: _firestore
                          .collection('ticket_comments')
                          .where('ticketId', isEqualTo: widget.ticket.id)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Center(
                              child: Text('Error:  24{snapshot.error}'));
                        }
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final comments = snapshot.data!.docs
                            .map((doc) => TicketComment.fromMap(
                                doc.id, doc.data() as Map<String, dynamic>))
                            .toList()
                          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

                        if (comments.isEmpty) {
                          return Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Text(
                                'No feedback yet.',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                          );
                        }

                        return Column(
                          children: [
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: comments.length,
                              itemBuilder: (context, index) {
                                final comment = comments[index];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: comment.isAiResponse
                                          ? Colors.purple.shade50
                                          : Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: comment.isAiResponse
                                            ? Colors.purple.shade200
                                            : Colors.grey.shade300,
                                      ),
                                    ),
                                    padding: const EdgeInsets.all(12),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Text(
                                                        comment.userName,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding: const EdgeInsets
                                                            .symmetric(
                                                            horizontal: 6,
                                                            vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              comment.isAiResponse
                                                                  ? Colors.purple
                                                                  : Colors.blue,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                  4),
                                                        ),
                                                        child: Text(
                                                          comment.isAiResponse
                                                              ? 'AI'
                                                              : comment.userRole
                                                                  .toUpperCase(),
                                                          style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    _formatDate(comment.createdAt),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.grey.shade600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(comment.message),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            // Student action buttons after feedback
                            if (!isAdmin && widget.ticket.status != 'resolved' && widget.ticket.status != 'escalated')
                              Padding(
                                padding: const EdgeInsets.only(top: 24.0),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: _isProcessing ? null : () => _updateStatus('resolved'),
                                      icon: const Icon(Icons.check_circle),
                                      label: const Text('Mark as Resolved'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    ElevatedButton.icon(
                                      onPressed: _isProcessing ? null : () => _updateStatus('escalated'),
                                      icon: const Icon(Icons.warning),
                                      label: const Text('Escalate'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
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

  Widget _buildTimelineItem(String title, DateTime? date, bool isCompleted,
      {bool isError = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isCompleted
                  ? (isError ? Colors.red : Colors.green)
                  : Colors.grey.shade300,
            ),
            child: Icon(
              isCompleted
                  ? (isError ? Icons.warning : Icons.check)
                  : Icons.schedule,
              size: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: isCompleted ? Colors.black : Colors.grey)),
                if (date != null)
                  Text(
                    _formatDate(date),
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
          SizedBox(
              width: 100,
              child: Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.w500, color: Colors.grey))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.month}/${date.day}/${date.year} at ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
