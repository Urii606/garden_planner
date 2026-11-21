import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/plant.dart';
import '../providers/garden_state.dart';
import '../repositories/photo_repository.dart';
import '../repositories/supabase_photo_repository.dart';

/// Displays Firebase photos or renews private Supabase signed URLs from their
/// durable photoPath. Requires the same GardenState provider as the editor.
class PlantPhoto extends StatefulWidget {
  const PlantPhoto({
    super.key,
    required this.plant,
    this.repository,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  final Plant plant;
  final PhotoRepository? repository;
  final BoxFit fit;
  final Widget? placeholder;

  @override
  State<PlantPhoto> createState() => _PlantPhotoState();
}

class _PlantPhotoState extends State<PlantPhoto> {
  String? _userId;
  Object? _lookupKey;
  Future<String?>? _url;
  Timer? _refresh;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _userId = Provider.of<GardenState>(context).userId;
    _load();
  }

  @override
  void didUpdateWidget(covariant PlantPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    _load();
  }

  void _load({bool force = false}) {
    final repository = widget.repository ?? configuredPhotoRepository();
    final plant = widget.plant;
    final key = (
      _userId,
      plant.id,
      plant.photoPath,
      plant.photoUrl,
      repository,
    );
    if (!force && key == _lookupKey) return;
    _lookupKey = key;
    _refresh?.cancel();
    final userId = _userId;
    final path = plant.photoPath;
    if (userId == null) {
      _url = Future.value(null);
    } else if (path != null && path.startsWith('supabase:')) {
      final resolver = repository is PhotoUrlResolver
          ? repository as PhotoUrlResolver
          : null;
      if (resolver != null && resolver.canResolve(path)) {
        _url = resolver.resolveUrl(userId, plant.id, path);
        _refresh = Timer(resolver.refreshInterval, _reload);
      } else {
        _url = Future.value(null);
      }
    } else {
      _url = Future.value(plant.photoUrl);
    }
  }

  void _reload() {
    if (mounted) setState(() => _load(force: true));
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    key: ValueKey(_lookupKey),
    future: _url,
    builder: (context, snapshot) {
      final url = snapshot.data;
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      if (snapshot.hasError) {
        return Center(
          child: IconButton(
            tooltip: 'Оновити фото',
            onPressed: _reload,
            icon: const Icon(Icons.broken_image_outlined),
          ),
        );
      }
      if (url == null || url.isEmpty) {
        return widget.placeholder ?? const Icon(Icons.local_florist_outlined);
      }
      return Image.network(
        url,
        fit: widget.fit,
        semanticLabel: 'Фото ${widget.plant.name}',
        errorBuilder: (context, error, stack) => Center(
          child: IconButton(
            tooltip: 'Оновити фото',
            onPressed: _reload,
            icon: const Icon(Icons.broken_image_outlined),
          ),
        ),
      );
    },
  );
}
