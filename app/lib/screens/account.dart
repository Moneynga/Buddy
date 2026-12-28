import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../api.dart';
import '../location.dart';
import '../main.dart';
import '../sample_data.dart';
import '../widgets.dart';
import 'admin.dart';
import 'auth.dart';
import 'chat.dart';
import 'product.dart';
import 'sell.dart';
import 'shop.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});
  @override
  State<AccountScreen> createState() => _AccountState();
}

class _AccountState extends State<AccountScreen> {
  String verificationStatus = 'Not submitted';
  int followersCount = 12;
  int followingCount = 8;

  @override
  void initState() {
    super.initState();
    _refreshVerification();
  }

  Future<void> _refreshVerification() async {
    if (user?['verified'] == true) {
      setState(() => verificationStatus = 'Approved');
      return;
    }
    try {
      final meData = await api('/me');
      if (mounted && meData is Map) {
        if (meData['verified'] == true) {
          setState(() => verificationStatus = 'Approved');
        } else if (meData['verification_status'] != null) {
          setState(() => verificationStatus = meData['verification_status'].toString());
        }
      }
    } catch (_) {}
  }

  Future<void> _editProfile() async {
    final nameCtrl = TextEditingController(text: user?['username']?.toString() ?? '');
    final areaCtrl = TextEditingController(text: user?['location']?.toString() ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Edit profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Username')),
            const SizedBox(height: 10),
            TextField(controller: areaCtrl, decoration: const InputDecoration(labelText: 'Area (e.g. Matero, Lusaka)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && mounted) {
      try {
        await api('/me', method: 'PATCH', body: {'username': nameCtrl.text.trim(), 'location': areaCtrl.text.trim()});
      } catch (_) {}
      setState(() {
        user?['username'] = nameCtrl.text.trim();
        user?['location'] = areaCtrl.text.trim();
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    }
  }

  Future<void> _changePhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, imageQuality: 80);
    if (x == null || !mounted) return;
    await attempt(context, () async {
      await upload('/me/photo', {'file': x});
      await saveSession({'token': token, 'user': await api('/me')});
      if (mounted) setState(() {});
    });
  }

  void _showFollowList(String title) {
    final people = SampleData.shops.take(3).toList();
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(14),
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final p in people)
              ListTile(
                leading: avatar(p['id'], p['username'], r: 18),
                title: Text(p['username']),
                subtitle: Text(p['location']),
                onTap: () {
                  Navigator.pop(context);
                  open(context, ShopScreen(p['id']));
                },
              ),
          ],
        ),
      ),
    );
  }

  Color _statusColor() => switch (verificationStatus) {
        'Approved' => Colors.greenAccent,
        'Pending' => yellow,
        'Rejected' => Colors.redAccent,
        _ => Colors.white60,
      };

  @override
  Widget build(BuildContext context) {
    final u = user ?? {'id': 1, 'username': 'buddy_user', 'location': 'Lusaka', 'is_admin': false};
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [softDark, yellow.withValues(alpha: 0.12)],
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                children: [
                  Stack(
                    children: [
                      avatar(u['id'], u['username'], picture: u['picture'], r: 44),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: yellow,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.camera_alt, size: 16, color: charcoal),
                            onPressed: _changePhoto,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(u['username'], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                  Text(u['location'] ?? '', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => _showFollowList('Followers'),
                        child: Text('$followersCount Followers'),
                      ),
                      const Text('•', style: TextStyle(color: Colors.white38)),
                      TextButton(
                        onPressed: () => _showFollowList('Following'),
                        child: Text('$followingCount Following'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.storefront),
                    title: const Text('My shop & listings'),
                    subtitle: const Text('Edit, mark sold, delete, or boost'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(context, ShopScreen(u['id'])),
                  ),
                  ListTile(
                    leading: const Icon(Icons.add_box_outlined),
                    title: const Text('Add a listing'),
                    subtitle: const Text('Post with at least 3 photos'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(context, const SellScreen()),
                  ),
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Edit profile'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _editProfile,
                  ),
                  ListTile(
                    leading: const Icon(Icons.my_location),
                    title: const Text('Update GPS location'),
                    onTap: () => attempt(context, () async {
                      await api('/me/location', method: 'POST', body: await locate());
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Location updated')));
                      }
                    }),
                  ),
                  ListTile(
                    leading: Icon(Icons.verified, color: _statusColor()),
                    title: const Text('Seller verification (Selfie & NRC)'),
                    subtitle: Text('Status: $verificationStatus', style: TextStyle(color: _statusColor())),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => attempt(context, () async {
                      final picker = ImagePicker();
                      final selfie = await picker.pickImage(source: ImageSource.camera, maxWidth: 1200, imageQuality: 80);
                      if (selfie == null) return;
                      final nrc = await picker.pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 85);
                      if (nrc == null) return;
                      await upload('/verification', {'selfie': selfie, 'nrc': nrc});
                      if (mounted) {
                        setState(() => verificationStatus = 'Pending');
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verification sent for review')));
                      }
                    }),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (u['is_admin'] == true)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.admin_panel_settings, color: yellow),
                  title: const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: const Text('Overview, accounts, verification, payments & audit'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open(context, const AdminScreen()),
                ),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
              onPressed: () async {
                await logout();
                if (context.mounted) {
                  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends State<NotificationsScreen> {
  late Future<List<Map<String, dynamic>>> data = fetch();

  Future<List<Map<String, dynamic>>> fetch() async {
    try {
      final List n = await api('/notifications');
      await api('/notifications/read', method: 'POST');
      if (n.isEmpty) return SampleData.notifications;
      return n.map((e) => Map<String, dynamic>.from(e)).toList();
    } catch (_) {
      return SampleData.notifications;
    }
  }

  void _openRelated(Map<String, dynamic> n) {
    final type = n['type']?.toString();
    if (type == 'chat' && n['target_id'] != null) {
      open(context, ChatScreen(n['target_id'], n['target_name'] ?? 'Chat'));
      return;
    }
    if (type == 'shop' && n['target_id'] != null) {
      open(context, ShopScreen(n['target_id']));
      return;
    }
    if (type == 'listing') {
      final item = SampleData.listings.firstWhere(
        (l) => l['id'] == n['target_id'],
        orElse: () => SampleData.listings.first,
      );
      open(context, ProductScreen(item));
      return;
    }
    open(context, ProductScreen(SampleData.listings.first));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Notifications')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: data,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const BuddyLoadingState(message: 'Loading notifications...');
                }
                if (snap.hasError) {
                  return BuddyErrorState(message: '${snap.error}', onRetry: () => setState(() => data = fetch()));
                }
                final items = snap.data ?? [];
                if (items.isEmpty) {
                  return const BuddyEmptyState(
                    icon: Icons.notifications_none,
                    title: 'All caught up',
                    subtitle: 'Alerts for saved searches, messages, and new posts appear here.',
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, idx) {
                    final n = items[idx];
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: n['read'] == true ? charcoal : yellow,
                          foregroundColor: n['read'] == true ? Colors.white70 : charcoal,
                          child: Icon(
                            n['type'] == 'chat'
                                ? Icons.chat_bubble_outline
                                : n['type'] == 'shop'
                                    ? Icons.storefront
                                    : Icons.shopping_bag_outlined,
                            size: 18,
                          ),
                        ),
                        title: Text(n['text'] ?? ''),
                        subtitle: n['time'] != null ? Text(n['time'].toString()) : null,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openRelated(n),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      );
}
