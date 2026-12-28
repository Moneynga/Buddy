import 'package:flutter/material.dart';
import '../main.dart';
import '../sample_data.dart';
import '../widgets.dart';
import 'chat.dart';
import 'product.dart';
import 'shop.dart';

class ClipsScreen extends StatefulWidget {
  const ClipsScreen({this.items, this.initialListingId, super.key});
  final List<Map<String, dynamic>>? items;
  final int? initialListingId;

  @override
  State<ClipsScreen> createState() => _ClipsState();
}

class _ClipsState extends State<ClipsScreen> with SingleTickerProviderStateMixin {
  static const tracks = ['Lusaka Chill', 'Afro Bounce', 'Sunrise'];
  late final List<Map<String, dynamic>> _clips;
  late final PageController _pageController;
  late final AnimationController _bobController;
  bool _muted = false;

  @override
  void initState() {
    super.initState();
    _clips = (widget.items ?? SampleData.listings).where((i) => i['status'] != 'sold').toList();
    var initialPage = 0;
    if (widget.initialListingId != null) {
      final idx = _clips.indexWhere((c) => c['id'] == widget.initialListingId);
      if (idx >= 0) initialPage = idx;
    }
    _pageController = PageController(initialPage: initialPage);
    _bobController = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _bobController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_clips.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Clips')),
        body: const BuddyEmptyState(icon: Icons.movie_outlined, title: 'No clips yet', subtitle: 'Product clips will appear here.'),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: _clips.length,
            itemBuilder: (_, idx) {
              final item = _clips[idx];
              final sellerId = (item['seller_id'] ?? idx) as int;
              final sellerName = (item['seller'] ?? 'Seller').toString();
              final tint = tints[sellerId.abs() % tints.length];
              final trackIdx = ((item['sound'] ?? item['id'] ?? idx) as num).toInt() % tracks.length;
              final hasVideo = item['has_clip'] == true || item['video'] != null;

              return Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomCenter,
                    colors: [tint.withValues(alpha: 0.72), charcoal],
                  ),
                ),
                child: Stack(
                  children: [
                    Center(
                      child: AnimatedBuilder(
                        animation: _bobController,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(0, -10 * _bobController.value),
                          child: child,
                        ),
                        child: GestureDetector(
                          onTap: () => open(context, ProductScreen(item)),
                          child: Container(
                            width: 240,
                            height: 240,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(36),
                              boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 30, offset: Offset(0, 14))],
                              border: Border.all(color: Colors.white24, width: 2),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                ProductArtwork(
                                  name: item['name'] ?? '',
                                  category: item['category'],
                                  photoUrl: item['photo'],
                                  iconSize: 72,
                                ),
                                if (hasVideo)
                                  Center(
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 42),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(20, 56, 20, 34),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black87],
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () => open(context, ShopScreen(sellerId)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  avatar(sellerId, sellerName, picture: item['picture'], r: 20),
                                  const SizedBox(width: 10),
                                  Text(sellerName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                                  if (item['verified'] == true)
                                    const Padding(
                                      padding: EdgeInsets.only(left: 6),
                                      child: Icon(Icons.verified, color: Colors.blue, size: 16),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            InkWell(
                              onTap: () => open(context, ProductScreen(item)),
                              child: Text(
                                '${item['name']}, K${item['price']}',
                                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '♪ ${tracks[trackIdx]} • ${hasVideo ? 'Product clip' : 'Sample clip'}',
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: () => open(context, ChatScreen(sellerId, sellerName, sharedProduct: item)),
                              child: const Text('Message seller'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.chevron_left, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const Text('Clips', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: Icon(_muted ? Icons.volume_off : Icons.volume_up, color: Colors.white, size: 20),
                      onPressed: () => setState(() => _muted = !_muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
