import 'package:cloud_firestore/cloud_firestore.dart';

class Ticket {
  final String id;
  final String ticketNumber;
  final String studentId;
  final String studentName;
  final String studentEmail;
  final String title;
  final String description;
  final String category;
  final String status;
  final String assignedTo;
  final String priority;
  final bool isAnonymous;
  final List<String> attachments;
  final DateTime submittedAt;
  final DateTime? readAt;
  final DateTime? screenedAt;
  final DateTime? resolvedAt;
  final DateTime? escalatedAt;
  final String escalationReason;
  final String resolution;

  Ticket({
    required this.id,
    required this.ticketNumber,
    required this.studentId,
    required this.studentName,
    required this.studentEmail,
    required this.title,
    required this.description,
    required this.category,
    required this.status,
    required this.assignedTo,
    required this.priority,
    required this.isAnonymous,
    required this.attachments,
    required this.submittedAt,
    this.readAt,
    this.screenedAt,
    this.resolvedAt,
    this.escalatedAt,
    this.escalationReason = '',
    this.resolution = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'ticketNumber': ticketNumber,
      'studentId': studentId,
      'studentName': isAnonymous ? 'Anonymous' : studentName,
      'studentEmail': isAnonymous ? '' : studentEmail,
      'title': title,
      'description': description,
      'category': category,
      'status': status,
      'assignedTo': assignedTo,
      'priority': priority,
      'isAnonymous': isAnonymous,
      'attachments': attachments,
      'submittedAt': submittedAt,
      'readAt': readAt,
      'screenedAt': screenedAt,
      'resolvedAt': resolvedAt,
      'escalatedAt': escalatedAt,
      'escalationReason': escalationReason,
      'resolution': resolution,
    };
  }

  static DateTime? _toDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  factory Ticket.fromMap(String id, Map<String, dynamic> map) {
    return Ticket(
      id: id,
      ticketNumber: map['ticketNumber'] ?? '',
      studentId: map['studentId'] ?? '',
      studentName: map['studentName'] ?? '',
      studentEmail: map['studentEmail'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      category: map['category'] ?? '',
      status: map['status'] ?? 'submitted',
      assignedTo: map['assignedTo'] ?? '',
      priority: map['priority'] ?? 'medium',
      isAnonymous: map['isAnonymous'] ?? false,
      attachments: List<String>.from(map['attachments'] ?? []),
      submittedAt: _toDateTime(map['submittedAt']) ?? DateTime.now(),
      readAt: _toDateTime(map['readAt']),
      screenedAt: _toDateTime(map['screenedAt']),
      resolvedAt: _toDateTime(map['resolvedAt']),
      escalatedAt: _toDateTime(map['escalatedAt']),
      escalationReason: map['escalationReason'] ?? '',
      resolution: map['resolution'] ?? '',
    );
  }
}

class AuditLog {
  final String id;
  final String ticketId;
  final String action;
  final String oldValue;
  final String newValue;
  final String performedBy;
  final String performedByRole;
  final DateTime timestamp;
  final String notes;

  AuditLog({
    required this.id,
    required this.ticketId,
    required this.action,
    required this.oldValue,
    required this.newValue,
    required this.performedBy,
    required this.performedByRole,
    required this.timestamp,
    this.notes = '',
  });
}