import 'package:cloud_firestore/cloud_firestore.dart';

class Conversation {
  const Conversation({
    required this.id,
    required this.listingId,
    required this.listingTitle,
    required this.listingPhoto,
    required this.sellerId,
    required this.sellerName,
    required this.buyerId,
    required this.buyerName,
    required this.lastMessage,
    required this.updatedAt,
  });

  factory Conversation.fromMap(String id, Map<String, dynamic> data) =>
      Conversation(
        id: id,
        listingId: _string(data['listingId']),
        listingTitle: _string(data['listingTitle'], 'Listing'),
        listingPhoto: _string(data['listingPhoto']),
        sellerId: _string(data['sellerId']),
        sellerName: _string(data['sellerName'], 'Student'),
        buyerId: _string(data['buyerId']),
        buyerName: _string(data['buyerName'], 'Student'),
        lastMessage: _string(data['lastMessage']),
        updatedAt: _date(data['updatedAt']),
      );

  final String id;
  final String listingId;
  final String listingTitle;
  final String listingPhoto;
  final String sellerId;
  final String sellerName;
  final String buyerId;
  final String buyerName;
  final String lastMessage;
  final DateTime updatedAt;

  String otherName(String userId) =>
      userId == sellerId ? buyerName : sellerName;

  Map<String, dynamic> toMap() => {
    'listingId': listingId,
    'listingTitle': listingTitle,
    'listingPhoto': listingPhoto,
    'sellerId': sellerId,
    'sellerName': sellerName,
    'buyerId': buyerId,
    'buyerName': buyerName,
    'participantIds': [buyerId, sellerId],
    'lastMessage': lastMessage,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    required this.sentAt,
  });

  factory ChatMessage.fromMap(String id, Map<String, dynamic> data) =>
      ChatMessage(
        id: id,
        senderId: _string(data['senderId']),
        text: _string(data['text']),
        sentAt: _date(data['sentAt']),
      );

  final String id;
  final String senderId;
  final String text;
  final DateTime sentAt;

  String get time {
    final hour = sentAt.hour.toString().padLeft(2, '0');
    final minute = sentAt.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Map<String, dynamic> toMap() => {
    'senderId': senderId,
    'text': text,
    'sentAt': Timestamp.fromDate(sentAt),
  };
}

String _string(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

DateTime _date(Object? value) => value is Timestamp
    ? value.toDate()
    : DateTime.fromMillisecondsSinceEpoch(0);
