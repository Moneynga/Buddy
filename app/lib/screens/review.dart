import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../widgets.dart';

class ReviewQueue extends StatefulWidget {
  const ReviewQueue({this.mode = 'all', super.key});
  /// 'all' | 'ids' | 'listings'
  final String mode;
  @override
  State<ReviewQueue> createState() => _ReviewState();
}

class _ReviewState extends State<ReviewQueue> {
  Map queue = {'ids': [], 'listings': []};
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (mounted) setState(() { loading = true; error = null; });
    try {
      final r = await api('/admin/queue');
      if (mounted) setState(() { queue = r; loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }

  void _zoomImage(String url, String title) {
    showDialog(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: charcoal,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 600),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppBar(
                title: Text(title),
                automaticallyImplyLeading: false,
                actions: [IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(c))],
              ),
              Expanded(
                child: InteractiveViewer(
                  child: Image.network(
                    '$base$url',
                    headers: {'Authorization': 'Bearer $token'},
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Center(child: Text('Could not load image')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buttons(String path) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Approve'),
            onPressed: () => attempt(context, () async {
              await api('$path/approve', method: 'POST');
              await load();
            }),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.redAccent),
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Reject'),
            onPressed: () => attempt(context, () async {
              await api('$path/reject', method: 'POST');
              await load();
            }),
          ),
        ],
      );

  Widget photos(List urls, String label) => SizedBox(
        height: 180,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (var i = 0; i < urls.length; i++)
              GestureDetector(
                onTap: () => _zoomImage(urls[i].toString(), '$label (${i + 1})'),
                child: Container(
                  width: 180,
                  margin: const EdgeInsets.only(right: 10),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Image.network(
                    '$base${urls[i]}',
                    headers: {'Authorization': 'Bearer $token'},
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.white38)),
                  ),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (loading) return const BuddyLoadingState(message: 'Loading review queue...');
    if (error != null) return BuddyErrorState(message: error!, onRetry: load);

    final ids = widget.mode == 'listings' ? [] : (queue['ids'] as List? ?? []);
    final listings = widget.mode == 'ids' ? [] : (queue['listings'] as List? ?? []);

    if (ids.isEmpty && listings.isEmpty) {
      return BuddyEmptyState(
        icon: Icons.verified_outlined,
        title: 'Queue is clear',
        subtitle: 'No pending verifications or flagged listings right now.',
        action: OutlinedButton.icon(onPressed: load, icon: const Icon(Icons.refresh), label: const Text('Refresh')),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final v in ids)
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.badge_outlined, color: yellow),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('ID Verification: @${v['username']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      ),
                      buttons('/admin/verification/${v['id']}'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Tap any photo to zoom (Selfie & NRC)', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  const SizedBox(height: 8),
                  photos(['/admin/verification/${v['id']}/selfie', '/admin/verification/${v['id']}/nrc'], 'ID ${v['username']}'),
                ],
              ),
            ),
          ),
        for (final l in listings)
          Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.inventory_2_outlined, color: yellow),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${l['name']} • K${l['price']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                            Text(
                              [l['status'], ...l['flags'], ...l['reports']].join(' • '),
                              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      buttons('/admin/listings/${l['id']}'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  photos(l['photos'] ?? [], l['name']?.toString() ?? 'Listing'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
