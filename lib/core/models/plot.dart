class Plot {
  const Plot({
    required this.id,
    required this.name,
    this.description = '',
    this.legacyData,
  });
  final String id;
  final String name;
  final String description;
  final Map<String, dynamic>? legacyData;

  factory Plot.fromFirestore(String id, Map<String, dynamic> data) => Plot(
    id: id,
    name: data['name'] as String,
    description: data['description'] as String? ?? '',
    legacyData: (data['legacyData'] as Map?)?.cast<String, dynamic>(),
  );
  Map<String, dynamic> toFirestore() => {
    'name': name,
    'description': description,
    if (legacyData != null) 'legacyData': legacyData,
  };
}
