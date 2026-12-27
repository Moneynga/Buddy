import 'package:flutter/material.dart';
import '../api.dart';
import '../main.dart';
import 'review.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminState();
}

class _AdminState extends State<AdminScreen> {
  List users = [], boosts = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() => attempt(context, () async {
        final u = await api('/admin/users'), b = await api('/admin/boosts');
        if (mounted) setState(() { users = u; boosts = b; });
      });

  Future<void> act(String path) => attempt(context, () async {
        await api(path, method: 'POST');
        await load();
      });

  Future<void> refund(int id) async {
    final ref = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Record refund'),
        content: TextField(controller: ref, decoration: const InputDecoration(labelText: 'Refund transaction ID')),
        actions: [FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Record refund'))],
      ),
    );
    if (ok == true) await act('/admin/boosts/$id/refund?note=${Uri.encodeQueryComponent(ref.text)}');
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(title: const Text('Admin'), bottom: const TabBar(tabs: [Tab(text: 'Accounts'), Tab(text: 'Payments'), Tab(text: 'Review')])),
          body: TabBarView(children: [
            ListView(children: [
              for (final u in users)
                SwitchListTile(
                  title: Text(u['username']),
                  subtitle: Text(u['suspended'] ? 'Suspended' : u['location']),
                  value: !u['suspended'],
                  onChanged: (_) => act('/admin/users/${u['id']}/suspend'),
                ),
            ]),
            ListView(children: [
              for (final b in boosts)
                ListTile(
                  title: Text('K${b['amount']}  ${b['reference']}'),
                  subtitle: Text(b['status']),
                  trailing: Wrap(children: [
                    if (b['status'] == 'pending') TextButton(onPressed: () => act('/admin/boosts/${b['id']}/approve'), child: const Text('Approve')),
                    if (b['status'] != 'refunded') TextButton(onPressed: () => refund(b['id']), child: const Text('Refund')),
                  ]),
                ),
            ]),
            const ReviewQueue(),
          ]),
        ),
      );
}
