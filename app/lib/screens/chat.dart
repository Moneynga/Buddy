import 'dart:async';
import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen(this.id, this.name, {super.key});
  final int id;
  final String name;
  @override
  State<ChatScreen> createState() => _ChatState();
}

class _ChatState extends State<ChatScreen> {
  final text = TextEditingController();
  List messages = [];
  late final Timer timer; // polling for now; switch to the WebSocket

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 3), (_) => load());
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final r = await api('/chats/${widget.id}');
    if (mounted) setState(() => messages = r);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.name)),
        body: Column(children: [
          Expanded(
            child: ListView(children: [
              for (final m in messages)
                Align(
                  alignment: m['mine'] ? Alignment.centerRight : Alignment.centerLeft,
                  child: Card(color: m['mine'] ? yellow : null, child: Padding(padding: const EdgeInsets.all(14), child: Text(m['text'], style: TextStyle(color: m['mine'] ? charcoal : null)))),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: text,
              decoration: const InputDecoration(hintText: 'Message or offer, then press Enter'),
              onSubmitted: (v) => attempt(context, () async {
                await api('/chats/${widget.id}', method: 'POST', body: {'text': v});
                text.clear();
                await load();
              }),
            ),
          ),
        ]),
      );
}
