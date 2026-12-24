/// Request payload for `POST /api/v1/notifications/send`.
class SendNotificationRequestModel {
  final String receiverUuid;
  final String title;
  final String message;
  final Map<String, dynamic>? additionalData;
  final String? image;

  const SendNotificationRequestModel({
    required this.receiverUuid,
    required this.title,
    required this.message,
    this.additionalData,
    this.image,
  });

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'receiver_uuid': receiverUuid,
      'title': title,
      'message': message,
      if (additionalData != null && additionalData!.isNotEmpty)
        'additional_data': additionalData,
      if (image != null && image!.trim().isNotEmpty) 'image': image!.trim(),
    };
  }
}
