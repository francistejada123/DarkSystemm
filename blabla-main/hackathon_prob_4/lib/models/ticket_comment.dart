class TicketComment {
  final String id;
  final String ticketId;
  final String userId;
  final String userName;
  final String userRole;
  final String message;
  final DateTime createdAt;
  final bool isAiResponse;

  TicketComment({
    required this.id,
    required this.ticketId,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.message,
    required this.createdAt,
    this.isAiResponse = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'ticketId': ticketId,
      'userId': userId,
      'userName': userName,
      'userRole': userRole,
      'message': message,
      'createdAt': createdAt,
      'isAiResponse': isAiResponse,
    };
  }

  factory TicketComment.fromMap(String id, Map<String, dynamic> map) {
    return TicketComment(
      id: id,
      ticketId: map['ticketId'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? 'Unknown',
      userRole: map['userRole'] ?? 'user',
      message: map['message'] ?? '',
      createdAt: map['createdAt'] is DateTime
          ? map['createdAt']
          : DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now(),
      isAiResponse: map['isAiResponse'] ?? false,
    );
  }
}
