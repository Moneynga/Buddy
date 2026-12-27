import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import 'chat.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: api('/chats'),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final List chats = snap.data;
          if (chats.isEmpty) return const Center(child: Text('No chats yet. Visit a shop to message a seller.'));
          return ListView(children: [
            for (final c in chats)
              ListTile(
                leading: CircleAvatar(backgroundColor: yellow, foregroundColor: charcoal, child: Text(c['username'][0].toUpperCase())),
                title: Text(c['username']),
                subtitle: Text(c['last'], maxLines: 1, overflow: TextOverflow.ellipsis),
                onTap: () => open(context, ChatScreen(c['id'], c['username'])),
              ),
          ]);
        },
      );
}
