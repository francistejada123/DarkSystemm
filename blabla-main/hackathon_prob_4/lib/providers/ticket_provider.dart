import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../models/ticket.dart';
import '../models/user.dart';

class TicketProvider extends ChangeNotifier {
    Future<void> updateTicketDetails(String ticketId, String category, String description) async {
      try {
        await _firestore.collection('tickets').doc(ticketId).update({
          'category': category,
          'description': description,
        });
        // Add audit log
        await _firestore.collection('audit_logs').add({
          'ticketId': ticketId,
          'action': 'Details Edited',
          'newValue': 'category/description',
          'notes': 'Category: $category, Description: $description',
          'timestamp': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        rethrow;
      }
    }
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  List<Ticket> _tickets = [];
  bool _isLoading = false;

  List<Ticket> get tickets => _tickets;
  bool get isLoading => _isLoading;

  Future<List<String>> uploadAttachments(List<XFile> files) async {
    final uploadTasks = <Future<String>>[];

    for (int i = 0; i < files.length; i++) {
      final file = files[i];
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_$i';
      final ref = _storage.ref().child('attachments/$fileName');

      uploadTasks.add(file.readAsBytes().then((bytes) async {
        await ref.putData(bytes);
        return ref.getDownloadURL();
      }));
    }

    return await Future.wait(uploadTasks);
  }

  Future<String> createTicket({
    required String title,
    required String description,
    required String category,
    required bool isAnonymous,
    required List<String> attachments,
    required AppUser student,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      String ticketNumber = 'TKT-${DateTime.now().millisecondsSinceEpoch}';
      String assignedTo = _getDepartmentForCategory(category);

      Map<String, dynamic> ticketData = {
        'ticketNumber': ticketNumber,
        'studentId': student.id,
        'studentName': isAnonymous ? 'Anonymous' : student.name,
        'studentEmail': isAnonymous ? '' : student.email,
        'title': title,
        'description': description,
        'category': category,
        'status': 'submitted',
        'assignedTo': assignedTo,
        'priority': 'medium',
        'isAnonymous': isAnonymous,
        'attachments': attachments,
        'submittedAt': FieldValue.serverTimestamp(),
      };

      final doc = await _firestore.collection('tickets').add(ticketData);
      return doc.id;
    } catch (e) {
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateTicketAttachments(String ticketId, List<String> attachments) async {
    await _firestore.collection('tickets').doc(ticketId).update({
      'attachments': attachments,
    });
  }

  String _getDepartmentForCategory(String category) {
    switch (category) {
      case 'Academic':
        return 'academic';
      case 'Financial':
        return 'financial';
      case 'Welfare':
        return 'welfare';
      default:
        return 'academic';
    }
  }

  Stream<List<Ticket>> studentTicketsStream(String studentId) {
    return _firestore
        .collection('tickets')
        .where('studentId', isEqualTo: studentId)
        .snapshots()
        .map((snapshot) {
      final tickets = snapshot.docs
          .map((doc) => Ticket.fromMap(doc.id, doc.data()))
          .toList();
      tickets.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
      return tickets;
    });
  }

  Stream<List<Ticket>> allTicketsStream() {
    return _firestore
        .collection('tickets')
        .orderBy('submittedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Ticket.fromMap(doc.id, doc.data()))
            .toList());
  }

  Stream<List<Ticket>> departmentTicketsStream(String department) {
    return _firestore
        .collection('tickets')
        .where('assignedTo', isEqualTo: department)
        .snapshots()
        .map((snapshot) {
      final tickets = snapshot.docs
          .map((doc) => Ticket.fromMap(doc.id, doc.data()))
          .toList();
      tickets.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
      return tickets;
    });
  }

  Stream<List<Ticket>> resolvedTicketsStream() {
    return _firestore
        .collection('tickets')
        .where('status', isEqualTo: 'resolved')
        .snapshots()
        .map((snapshot) {
      final tickets = snapshot.docs
          .map((doc) => Ticket.fromMap(doc.id, doc.data()))
          .toList();
      // Sort by resolvedAt descending in Dart to avoid Firestore composite index
      tickets.sort((a, b) {
        final aDate = a.resolvedAt ?? DateTime(1970);
        final bDate = b.resolvedAt ?? DateTime(1970);
        return bDate.compareTo(aDate);
      });
      return tickets;
    });
  }

  Stream<List<Ticket>> escalatedTicketsStream() {
    return _firestore
        .collection('tickets')
        .where('status', isEqualTo: 'escalated')
        .snapshots()
        .map((snapshot) {
      final tickets = snapshot.docs
          .map((doc) => Ticket.fromMap(doc.id, doc.data()))
          .toList();
      // Sort by escalatedAt descending in Dart to avoid Firestore composite index
      tickets.sort((a, b) {
        final aDate = a.escalatedAt ?? DateTime(1970);
        final bDate = b.escalatedAt ?? DateTime(1970);
        return bDate.compareTo(aDate);
      });
      return tickets;
    });
  }

  Future<void> fetchStudentTickets(String studentId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final snapshot = await _firestore
          .collection('tickets')
          .where('studentId', isEqualTo: studentId)
          .get();

      _tickets = snapshot.docs
          .map((doc) => Ticket.fromMap(doc.id, doc.data()))
          .toList();

      _tickets.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateTicketStatus(
      String ticketId, String newStatus, String? notes) async {
    try {
      final Map<String, dynamic> updates = {
        'status': newStatus,
        '${newStatus}At': FieldValue.serverTimestamp(),
      };

      if (newStatus == 'resolved' && notes != null && notes.isNotEmpty) {
        updates['resolution'] = notes;
      }

      await _firestore.collection('tickets').doc(ticketId).update(updates);

      // Add audit log
      await _firestore.collection('audit_logs').add({
        'ticketId': ticketId,
        'action': 'Status Changed',
        'newValue': newStatus,
        'notes': notes ?? '',
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      rethrow;
    }
  }
}
