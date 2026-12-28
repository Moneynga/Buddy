import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../widgets.dart';
import 'chat.dart';
import 'clips.dart';
import 'shop.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen(this.product, {super.key});
  final Map<String, dynamic> product;

  @override
  State<ProductScreen> createState() => _ProductState();
}

class _ProductState extends State<ProductScreen> {
  final PageController _pages = PageController();
  int _pageIndex = 0;
  List<String> _photos = [];
  bool _loadingDetails = false;

  @override
  void initState() {
    super.initState();
    _initPhotos();
    _loadDetails();
  }

  void _initPhotos() {
    final p = widget.product;
    final list = <String>[];
    if (p['photos'] is List) {
      for (final item in p['photos']) {
        if (item is String && item.isNotEmpty) list.add(item);
      }
    }
    if (list.isEmpty && p['photo'] is String && (p['photo'] as String).isNotEmpty) {
      list.add(p['photo'] as String);
    }
    _photos = list;
  }

  Future<void> _loadDetails() async {
    final id = widget.product['id'];
    if (id == null) return;
    setState(() => _loadingDetails = true);
    try {
      final res = await api('/listings/$id');
      if (mounted && res is Map && res['photos'] is List) {
        final fetched = (res['photos'] as List).whereType<String>().toList();
        if (fetched.isNotEmpty) setState(() => _photos = fetched);
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.product;
    final sellerId = (l['seller_id'] ?? 0) as int;
    final sellerName = (l['seller'] ?? 'Seller').toString();
    final isMine = user != null && sellerId == user!['id'];
    final galleryCount = _photos.isEmpty ? 3 : _photos.length;
    final labels = ['Front view', 'Detail view', 'Condition view'];

    return Scaffold(
      appBar: AppBar(
        title: Text(l['category']?.toString() ?? 'Product'),
        actions: [
          if (!isMine)
            IconButton(
              tooltip: 'Report listing',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () => reportDialog(context, 'listing', (l['id'] ?? 0) as int),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              SizedBox(
                height: 310,
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pages,
                      itemCount: galleryCount,
                      onPageChanged: (i) => setState(() => _pageIndex = i),
                      itemBuilder: (_, i) => ProductArtwork(
                        name: l['name']?.toString() ?? 'Item',
                        category: l['category']?.toString(),
                        photoUrl: _photos.isNotEmpty ? _photos[i] : null,
                        subtitle: '${l['name']} • ${labels[i % labels.length]}',
                        iconSize: 56,
                      ),
                    ),
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          galleryCount,
                          (i) => Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: _pageIndex == i ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: _pageIndex == i ? yellow : Colors.white54,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (l['boosted'] == true)
                      Positioned(
                        top: 12,
                        left: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(20)),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.bolt, size: 16, color: charcoal),
                              SizedBox(width: 4),
                              Text('Boosted', style: TextStyle(color: charcoal, fontWeight: FontWeight.w800, fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                    if (_loadingDetails)
                      const Positioned(
                        top: 12,
                        right: 14,
                        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: yellow, strokeWidth: 2)),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            l['name']?.toString() ?? 'Item',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: yellow.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            'K${l['price']}',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: yellow),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(label: Text(l['category']?.toString() ?? 'Other')),
                        if (l['area'] != null) Chip(avatar: const Icon(Icons.place, size: 16), label: Text('${l['area']}')),
                        if (l['km'] != null) Chip(avatar: const Icon(Icons.near_me, size: 16), label: Text('${l['km']} km away')),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('Description', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      (l['description']?.toString().trim().isNotEmpty ?? false)
                          ? l['description'].toString()
                          : 'No extra description provided by seller.',
                      style: const TextStyle(color: Colors.white70, height: 1.45),
                    ),
                    const SizedBox(height: 20),
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        leading: avatar(sellerId, sellerName, picture: l['picture'], r: 24),
                        title: Row(
                          children: [
                            Flexible(child: Text(sellerName, style: const TextStyle(fontWeight: FontWeight.w800))),
                            if (l['verified'] == true)
                              const Padding(
                                padding: EdgeInsets.only(left: 6),
                                child: Icon(Icons.verified, color: Colors.blue, size: 18),
                              ),
                          ],
                        ),
                        subtitle: Text('${l['area'] ?? 'Lusaka'} • Tap to view shop'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => open(context, ShopScreen(sellerId)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: yellow.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: yellow.withValues(alpha: 0.2)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.shield_outlined, color: yellow, size: 20),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Inspect the item in person before paying. Never send money in advance to unverified sellers.',
                              style: TextStyle(fontSize: 12, color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isMine) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              icon: const Icon(Icons.chat_bubble_outline),
                              label: const Text('Message seller'),
                              onPressed: () => open(
                                context,
                                ChatScreen(sellerId, sellerName, sharedProduct: l),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.movie_creation_outlined, size: 18),
                            label: const Text('Watch clip'),
                            onPressed: () => open(context, ClipsScreen(initialListingId: l['id'] as int?)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
