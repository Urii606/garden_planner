class Plot {
  const Plot({required this.id, required this.name, this.description = ''});
  final String id;
  final String name;
  final String description;

  factory Plot.fromFirestore(String id, Map<String, dynamic> data) => Plot(
    id: id,
    name: data['name'] as String,
    description: data['description'] as String? ?? '',
  );
  Map<String, dynamic> toFirestore() => {
    'name': name,
    'description': description,
  };
}
