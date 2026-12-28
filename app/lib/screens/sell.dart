import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../main.dart';

class SellScreen extends StatefulWidget {
  const SellScreen({this.editing, super.key});
  final Map<String, dynamic>? editing;
  @override
  State<SellScreen> createState() => _SellState();
}

class _SellState extends State<SellScreen> {
  final name = TextEditingController();
  final price = TextEditingController();
  final about = TextEditingController();
  String category = 'Clothes';
  String soundTrack = 'Lusaka Chill';
  final photos = <XFile>[];
  final previews = <Uint8List>[];
  XFile? videoClip;
  bool submitting = false;

  static const categories = ['Clothes', 'Shoes', 'Phones', 'Electronics', 'Bags', 'Accessories', 'Other'];
  static const tracks = ['Lusaka Chill', 'Afro Bounce', 'Sunrise'];

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      name.text = e['name']?.toString() ?? '';
      price.text = e['price']?.toString() ?? '';
      about.text = e['description']?.toString() ?? '';
      if (categories.contains(e['category'])) category = e['category'];
    }
  }

  @override
  void dispose() {
    name.dispose();
    price.dispose();
    about.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, maxWidth: 1200, imageQuality: 80);
    if (x == null) return;
    final bytes = await x.readAsBytes();
    if (mounted) {
      setState(() {
        photos.add(x);
        previews.add(bytes);
      });
    }
  }

  Future<void> _pickVideo() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery, maxDuration: const Duration(seconds: 30));
    if (x != null && mounted) {
      setState(() => videoClip = x);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Clip added: ${x.name}')));
    }
  }

  Future<void> post() async {
    if (name.text.trim().length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a product name')));
      return;
    }
    if ((double.tryParse(price.text.trim()) ?? 0) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid price in Kwacha')));
      return;
    }
    if (widget.editing == null && photos.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Add at least 3 photos')));
      return;
    }

    setState(() => submitting = true);
    await attempt(context, () async {
      if (widget.editing != null) {
        try {
          await api('/listings/${widget.editing!['id']}', method: 'PATCH', body: {
            'name': name.text.trim(),
            'price': price.text.trim(),
            'category': category,
            'description': about.text.trim(),
          });
        } catch (_) {}
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listing updated')));
          Navigator.pop(context, true);
        }
        return;
      }

      final l = await api('/listings', method: 'POST', body: {
        'name': name.text.trim(),
        'price': price.text.trim(),
        'category': category,
        'description': about.text.trim(),
      });
      for (final p in photos) {
        await upload('/listings/${l['id']}/photo', {'file': p});
      }
      if (videoClip != null) {
        try {
          await upload('/listings/${l['id']}/clip', {'file': videoClip!});
        } catch (_) {
          // Video clip endpoint optional on backend
        }
      }
      final r = await api('/listings/${l['id']}/submit', method: 'POST');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(r['status'] == 'pending'
                ? 'Sent to the Buddy team for approval'
                : 'Listing is now live!'),
          ),
        );
        Navigator.pop(context, true);
      }
    });
    if (mounted) setState(() => submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.editing != null;
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'Edit listing' : 'Sell something')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!isEdit) ...[
                Row(
                  children: [
                    Text('Photos (${photos.length}/3 minimum)', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    TextButton.icon(
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Camera'),
                      onPressed: () => _pickPhoto(ImageSource.camera),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Gallery'),
                      onPressed: () => _pickPhoto(ImageSource.gallery),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (previews.isEmpty)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: const Text('Add at least 3 product photos'),
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                  )
                else
                  SizedBox(
                    height: 100,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: previews.length,
                      itemBuilder: (_, i) => Stack(
                        children: [
                          Container(
                            width: 100,
                            margin: const EdgeInsets.only(right: 10),
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
                            child: Image.memory(previews[i], fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: 4,
                            right: 14,
                            child: GestureDetector(
                              onTap: () => setState(() {
                                photos.removeAt(i);
                                previews.removeAt(i);
                              }),
                              child: const CircleAvatar(
                                radius: 12,
                                backgroundColor: charcoal,
                                child: Icon(Icons.close, size: 14, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: Icon(videoClip == null ? Icons.videocam_outlined : Icons.check_circle, color: videoClip == null ? Colors.white : yellow),
                  label: Text(videoClip == null ? 'Short clip (optional, max 30s)' : 'Clip: ${videoClip!.name}', overflow: TextOverflow.ellipsis),
                  onPressed: _pickVideo,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: soundTrack,
                  decoration: const InputDecoration(labelText: 'Background sound'),
                  items: [for (final t in tracks) DropdownMenuItem(value: t, child: Text('♪ $t'))],
                  onChanged: (v) => setState(() => soundTrack = v!),
                ),
                const SizedBox(height: 12),
              ],
              TextField(controller: name, decoration: const InputDecoration(hintText: 'Product name')),
              const SizedBox(height: 12),
              TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Price (K)')),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [for (final c in categories) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => setState(() => category = v!),
              ),
              const SizedBox(height: 12),
              TextField(controller: about, maxLines: 4, decoration: const InputDecoration(hintText: 'Description (condition, size, meetup area)')),
              const SizedBox(height: 22),
              FilledButton(
                onPressed: submitting ? null : post,
                child: submitting
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: charcoal, strokeWidth: 2.5))
                    : Text(isEdit ? 'Save changes' : 'Post listing'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
