import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import '../sample_data.dart';
import '../widgets.dart';
import 'chat.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});
  @override
  State<InboxScreen> createState() => _InboxState();
}

class _InboxState extends State<InboxScreen> {
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() async {
    try {
      final List res = await api('/chats');
      if (res.isEmpty) return SampleData.chats;
      return res.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return SampleData.chats;
    }
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const BuddyLoadingState(message: 'Loading conversations...');
              }
              if (snap.hasError) {
                return BuddyErrorState(
                  message: '${snap.error}',
                  onRetry: () => setState(() => _future = _load()),
                );
              }
              final chats = snap.data ?? [];
              if (chats.isEmpty) {
                return const BuddyEmptyState(
                  icon: Icons.chat_bubble_outline,
                  title: 'No chats yet',
                  subtitle: 'Visit a shop or product page to message a seller.',
                );
              }
              return RefreshIndicator(
                color: yellow,
                onRefresh: () async => setState(() => _future = _load()),
                child: ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: chats.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, idx) {
                    final c = chats[idx];
                    final unreadCount = (c['unread'] ?? 0) as int;
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        leading: avatar((c['id'] ?? idx) as int, c['username'] ?? 'U', picture: c['picture'], r: 22),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                c['username'] ?? 'User',
                                style: TextStyle(fontWeight: unreadCount > 0 ? FontWeight.w800 : FontWeight.w600),
                              ),
                            ),
                            if (c['time'] != null)
                              Text(c['time'].toString(), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                        subtitle: Text(
                          c['last'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: unreadCount > 0 ? Colors.white : Colors.white60),
                        ),
                        trailing: unreadCount > 0
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(color: yellow, borderRadius: BorderRadius.circular(12)),
                                child: Text('$unreadCount', style: const TextStyle(color: charcoal, fontWeight: FontWeight.w800, fontSize: 12)),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () => open(context, ChatScreen(c['id'], c['username'])),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      );
}
