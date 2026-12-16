import 'listing.dart';

class VisitRequest {
  const VisitRequest({
    required this.id,
    required this.listingId,
    required this.studentId,
    required this.landlordId,
    required this.status,
    this.listingTitle = '',
    this.studentName = '',
    this.preferredDate = '',
    this.preferredTime = '',
    this.note = '',
    this.createdAt,
  });

  final String id;
  final String listingId;
  final String studentId;
  final String landlordId;
  final String status;
  final String listingTitle;
  final String studentName;
  final String preferredDate;
  final String preferredTime;
  final String note;
  final DateTime? createdAt;

  factory VisitRequest.fromMap(String id, Map<String, dynamic> data) {
    return VisitRequest(
      id: id,
      listingId: (data['listingId'] ?? '').toString(),
      studentId: (data['studentId'] ?? '').toString(),
      landlordId: (data['landlordId'] ?? '').toString(),
      status: (data['status'] ?? 'pending').toString(),
      listingTitle: (data['listingTitle'] ?? '').toString(),
      studentName: (data['studentName'] ?? '').toString(),
      preferredDate: (data['preferredDate'] ?? '').toString(),
      preferredTime: (data['preferredTime'] ?? '').toString(),
      note: (data['note'] ?? '').toString(),
      createdAt: readDate(data['createdAt']),
    );
  }
}

class Review {
  const Review({
    required this.id,
    required this.listingId,
    required this.studentId,
    required this.studentName,
    required this.rating,
    required this.text,
    this.status = 'active',
    this.createdAt,
  });

  final String id;
  final String listingId;
  final String studentId;
  final String studentName;
  final double rating;
  final String text;
  final String status;
  final DateTime? createdAt;

  factory Review.fromMap(String id, Map<String, dynamic> data) {
    return Review(
      id: id,
      listingId: (data['listingId'] ?? '').toString(),
      studentId: (data['studentId'] ?? '').toString(),
      studentName: (data['studentName'] ?? 'Student').toString(),
      rating: readDouble(data['rating']),
      text: (data['text'] ?? '').toString(),
      status: (data['status'] ?? 'active').toString(),
      createdAt: readDate(data['createdAt']),
    );
  }
}
