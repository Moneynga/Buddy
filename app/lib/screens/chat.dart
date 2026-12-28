import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../widgets.dart';
import 'product.dart';
import 'shop.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen(this.id, this.name, {this.sharedProduct, super.key});
  final int id;
  final String name;
  final Map<String, dynamic>? sharedProduct;
  @override
  State<ChatScreen> createState() => _ChatState();
}

class _ChatState extends State<ChatScreen> {
  final text = TextEditingController();
  List<Map<String, dynamic>> messages = [];
  bool loading = true;
  Timer? timer;

  static const quickReplies = [
    'Still available?',
    'Best price?',
    'Meet in town?',
    'On my way',
  ];

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 4), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    text.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final List r = await api('/chats/${widget.id}');
      if (mounted) {
        setState(() {
          messages = r.map((e) => Map<String, dynamic>.from(e)).toList();
          loading = false;
        });
      }
    } catch (_) {
      if (mounted && loading) {
        setState(() {
          messages = [
            {'mine': false, 'text': 'Hi! Thanks for reaching out. When would you like to inspect the item?'},
          ];
          loading = false;
        });
      }
    }
  }

  Future<void> send(String msg, {Map<String, dynamic>? product}) async {
    final trimmed = msg.trim();
    if (trimmed.isEmpty && product == null) return;
    final payload = product != null
        ? 'Shared item: ${product['name']} (K${product['price']})'
        : trimmed;
    text.clear();
    setState(() {
      messages.add({
        'mine': true,
        'text': payload,
        if (product != null) 'product': product,
      });
    });
    try {
      await api('/chats/${widget.id}', method: 'POST', body: {'text': payload});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF1B1C20),
        appBar: AppBar(
          backgroundColor: softDark,
          titleSpacing: 0,
          title: InkWell(
            onTap: () => open(context, ShopScreen(widget.id)),
            child: Row(
              children: [
                avatar(widget.id, widget.name, r: 17),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      const Text('Tap to view shop', style: TextStyle(fontSize: 11, color: Colors.white60)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                if (widget.sharedProduct != null)
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF26272D),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 46,
                          height: 46,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: ProductArtwork(
                              name: widget.sharedProduct!['name'] ?? '',
                              category: widget.sharedProduct!['category'],
                              photoUrl: widget.sharedProduct!['photo'],
                              iconSize: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.sharedProduct!['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('K${widget.sharedProduct!['price']}', style: const TextStyle(color: yellow, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 14)),
                          onPressed: () => send('', product: widget.sharedProduct),
                          child: const Text('Share card', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: loading
                      ? const BuddyLoadingState(message: 'Loading chat...')
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          itemCount: messages.length,
                          itemBuilder: (_, idx) {
                            final m = messages[idx];
                            final mine = m['mine'] == true;
                            final prod = m['product'] as Map<String, dynamic>?;
                            return Align(
                              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                constraints: const BoxConstraints(maxWidth: 300),
                                decoration: BoxDecoration(
                                  color: mine ? yellow : const Color(0xFF2B2C34),
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(20),
                                    topRight: const Radius.circular(20),
                                    bottomLeft: Radius.circular(mine ? 20 : 6),
                                    bottomRight: Radius.circular(mine ? 6 : 20),
                                  ),
                                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))],
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: prod == null ? null : () => open(context, ProductScreen(prod)),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        if (prod != null) ...[
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.shopping_bag, size: 16, color: mine ? charcoal : yellow),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Product card • Tap to view',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: mine ? charcoal.withValues(alpha: 0.75) : yellow,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                        ],
                                        Text(
                                          m['text'] ?? '',
                                          style: TextStyle(color: mine ? charcoal : Colors.white, fontWeight: FontWeight.w500),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  decoration: const BoxDecoration(
                    color: softDark,
                    border: Border(top: BorderSide(color: Colors.white10)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 36,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final q in quickReplies)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ActionChip(
                                    backgroundColor: const Color(0xFF2B2C34),
                                    side: BorderSide.none,
                                    label: Text(q, style: const TextStyle(fontSize: 12)),
                                    onPressed: () => send(q),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: text,
                                decoration: const InputDecoration(
                                  hintText: 'Message or offer...',
                                  fillColor: Color(0xFF2B2C34),
                                  contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                ),
                                onSubmitted: (v) => send(v),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(64, 46),
                                padding: const EdgeInsets.symmetric(horizontal: 18),
                              ),
                              onPressed: () => send(text.text),
                              child: const Text('Send'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
