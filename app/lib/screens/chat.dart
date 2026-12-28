import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../widgets.dart';
import 'product.dart';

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
    'Is this still available?',
    'Can we meet in town?',
    'What is your best price?',
    'I am on my way',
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
            {'mine': false, 'text': 'Hi! Let me know if you want to inspect the item.'},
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
        appBar: AppBar(title: Text(widget.name)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                if (widget.sharedProduct != null)
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: softDark,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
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
                              Text('K${widget.sharedProduct!['price']}', style: const TextStyle(color: yellow, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => send('', product: widget.sharedProduct),
                          child: const Text('Share card'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: loading
                      ? const BuddyLoadingState(message: 'Loading chat...')
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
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
                                  color: mine ? yellow : softDark,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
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
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final q in quickReplies)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            label: Text(q, style: const TextStyle(fontSize: 12)),
                            onPressed: () => send(q),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: text,
                          decoration: const InputDecoration(hintText: 'Message or offer...'),
                          onSubmitted: (v) => send(v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(backgroundColor: yellow, foregroundColor: charcoal),
                        icon: const Icon(Icons.send),
                        onPressed: () => send(text.text),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
