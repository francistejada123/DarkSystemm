import 'package:cloud_firestore/cloud_firestore.dart';
import 'notification_service.dart';

class TicketService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Run this every hour using a cron job or Cloud Function
  Future<void> checkSLAViolations() async {
    final DateTime now = DateTime.now();
    final DateTime twoDaysAgo = now.subtract(const Duration(days: 2));
    final DateTime fiveDaysAgo = now.subtract(const Duration(days: 5));

    // Check for tickets not read within 2 days
    final QuerySnapshot unreadTicketsSnapshot = await _firestore
        .collection('tickets')
        .where('status', isEqualTo: 'routed')
        .get();

    final unreadTickets = unreadTicketsSnapshot.docs.where((doc) {
      final submittedAt = doc['submittedAt'];
      if (submittedAt is Timestamp) {
        return submittedAt.toDate().isBefore(twoDaysAgo);
      }
      return false;
    });

    for (final doc in unreadTickets) {
      await _escalateTicket(doc.id, 'No read within 2 days (SLA violation)');
    }

    // Check for tickets not screened within 5 days
    final QuerySnapshot unscreenedTicketsSnapshot = await _firestore
        .collection('tickets')
        .where('status', isEqualTo: 'read')
        .get();

    final unscreenedTickets = unscreenedTicketsSnapshot.docs.where((doc) {
      final readAt = doc['readAt'];
      if (readAt is Timestamp) {
        return readAt.toDate().isBefore(fiveDaysAgo);
      }
      return false;
    });

    for (final doc in unscreenedTickets) {
      await _escalateTicket(
          doc.id, 'No screening within 5 days (SLA violation)');
    }
  }

  Future<void> _escalateTicket(String ticketId, String reason) async {
    await _firestore.collection('tickets').doc(ticketId).update({
      'status': 'escalated',
      'escalatedAt': FieldValue.serverTimestamp(),
      'escalationReason': reason,
    });

    // Add audit log
    await _firestore.collection('audit_logs').add({
      'ticketId': ticketId,
      'action': 'Escalated (SLA Violation)',
      'newValue': 'escalated',
      'notes': reason,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // Notify admin
    await NotificationService.showNotification(
      title: 'SLA Violation Alert',
      body: 'Ticket #$ticketId: $reason',
    );
  }

  // Get metrics for admin dashboard
  Future<Map<String, dynamic>> getMetrics() async {
    final tickets = await _firestore.collection('tickets').get();

    int total = tickets.docs.length;
    int resolved = tickets.docs.where((d) => d['status'] == 'resolved').length;
    int escalated =
        tickets.docs.where((d) => d['status'] == 'escalated').length;
    int pending = total - resolved - escalated;

    // Calculate average response time
    double totalResponseHours = 0;
    int countWithRead = 0;

    for (final doc in tickets.docs) {
      final data = doc.data();
      if (data['readAt'] != null && data['submittedAt'] != null) {
        final submitted = (data['submittedAt'] as Timestamp).toDate();
        final read = (data['readAt'] as Timestamp).toDate();
        totalResponseHours += read.difference(submitted).inHours;
        countWithRead++;
      }
    }

    final avgResponseTime =
        countWithRead > 0 ? totalResponseHours / countWithRead : 0;
    final escalationRate = total > 0 ? (escalated / total) * 100 : 0;

    return {
      'total': total,
      'resolved': resolved,
      'escalated': escalated,
      'pending': pending,
      'avgResponseTime': avgResponseTime,
      'escalationRate': escalationRate,
    };
  }

  // Get audit trail for a ticket
  Stream<List<Map<String, dynamic>>> getAuditTrail(String ticketId) {
    return _firestore
        .collection('audit_logs')
        .where('ticketId', isEqualTo: ticketId)
        .snapshots()
        .map((snapshot) {
      final logs = snapshot.docs.map((doc) => doc.data()).toList();
      logs.sort((a, b) {
        final aTs = a['timestamp'];
        final bTs = b['timestamp'];
        if (aTs is Timestamp && bTs is Timestamp) {
          return aTs.compareTo(bTs);
        }
        return 0;
      });
      return logs;
    });
  }
}
