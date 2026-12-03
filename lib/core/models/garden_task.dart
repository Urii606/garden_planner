import 'package:cloud_firestore/cloud_firestore.dart';

class GardenTask {
  const GardenTask({
    required this.id,
    required this.title,
    required this.type,
    this.plantId,
    this.dueAt,
    this.done = false,
    this.place = '',
  });
  final String id;
  final String title;
  final String type;
  final String? plantId;
  final DateTime? dueAt;
  final bool done;
  final String place;

  factory GardenTask.fromFirestore(String id, Map<String, dynamic> data) =>
      GardenTask(
        id: id,
        title: data['title'] as String,
        type: data['type'] as String,
        plantId: data['plantId'] as String?,
        dueAt: (data['dueAt'] as Timestamp?)?.toDate(),
        done: data['done'] as bool? ?? false,
        place: data['place'] as String? ?? '',
      );
  Map<String, dynamic> toFirestore() => {
    'title': title,
    'type': type,
    'plantId': plantId,
    'dueAt': dueAt == null ? null : Timestamp.fromDate(dueAt!),
    'done': done,
    'place': place,
  };
}
