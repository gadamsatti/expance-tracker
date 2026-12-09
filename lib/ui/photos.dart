import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../models.dart';
import '../store.dart';

/// Takes or picks a photo and copies it into the app's private storage.
/// Returns the saved file path, or null if cancelled.
Future<String?> capturePhoto(BuildContext context, ImageSource source) async {
  final store = StoreScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final dir = await store.storage.attachmentsDir();
    if (dir == null) return null;
    final picked = await ImagePicker().pickImage(source: source, imageQuality: 75, maxWidth: 2000);
    if (picked == null) return null;
    final ext = p.extension(picked.path).isEmpty ? '.jpg' : p.extension(picked.path);
    final dest = p.join(dir.path, '${newId()}$ext');
    await File(picked.path).copy(dest);
    return dest;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Could not get photo: $e')));
    return null;
  }
}

/// Shows a horizontal strip of photo thumbnails with add/remove controls.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({super.key, required this.photos, this.onAdd, this.onRemove});

  final List<String> photos;
  final void Function(ImageSource source)? onAdd;
  final void Function(String path)? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 84,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          if (onAdd != null) ...[
            _AddTile(icon: Icons.photo_camera, label: 'Camera', onTap: () => onAdd!(ImageSource.camera)),
            _AddTile(icon: Icons.photo_library, label: 'Gallery', onTap: () => onAdd!(ImageSource.gallery)),
          ],
          for (final path in photos)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: () => openPhotoViewer(context, photos, photos.indexOf(path)),
                    child: Hero(
                      tag: path,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          File(path),
                          width: 84,
                          height: 84,
                          fit: BoxFit.cover,
                          cacheWidth: 250,
                          errorBuilder: (_, _, _) => Container(
                            width: 84,
                            height: 84,
                            color: scheme.surfaceContainerHighest,
                            child: const Icon(Icons.broken_image),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onRemove != null)
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () => onRemove!(path),
                        child: const CircleAvatar(
                          radius: 12,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            width: 84,
            height: 84,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: scheme.onSecondaryContainer),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(fontSize: 12, color: scheme.onSecondaryContainer)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void openPhotoViewer(BuildContext context, List<String> photos, int initial) {
  Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierColor: Colors.black,
    pageBuilder: (_, _, _) => _PhotoViewer(photos: photos, initial: initial),
    transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
  ));
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.photos, required this.initial});

  final List<String> photos;
  final int initial;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final _controller = PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1} / ${widget.photos.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.photos.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) => InteractiveViewer(
          maxScale: 5,
          child: Center(
            child: Hero(
              tag: widget.photos[i],
              child: Image.file(File(widget.photos[i]), fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}
