import 'package:cloud_firestore/cloud_firestore.dart';

class Plant {
  const Plant({
    required this.id,
    required this.name,
    this.species = '',
    this.quantity = 1,
    this.plotId,
    this.plantedAt,
    this.photoUrl,
    this.photoPath,
    this.legacyData,
  });
  final String id;
  final String name;
  final String species;
  final int quantity;
  final String? plotId;
  final DateTime? plantedAt;
  final String? photoUrl;
  final String? photoPath;
  final Map<String, dynamic>? legacyData;

  factory Plant.fromFirestore(String id, Map<String, dynamic> data) => Plant(
    id: id,
    name: data['name'] as String,
    species: data['species'] as String? ?? '',
    quantity: (data['quantity'] as num?)?.toInt() ?? 1,
    plotId: data['plotId'] as String?,
    plantedAt: (data['plantedAt'] as Timestamp?)?.toDate(),
    photoUrl: data['photoUrl'] as String?,
    photoPath: data['photoPath'] as String?,
    legacyData: (data['legacyData'] as Map?)?.cast<String, dynamic>(),
  );
  Map<String, dynamic> toFirestore() => {
    'name': name,
    'species': species,
    'quantity': quantity,
    'plotId': plotId,
    'plantedAt': plantedAt == null ? null : Timestamp.fromDate(plantedAt!),
    'photoUrl': photoUrl,
    'photoPath': photoPath,
    if (legacyData != null) 'legacyData': legacyData,
  };
}
