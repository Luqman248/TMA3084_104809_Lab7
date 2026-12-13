import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../app_style.dart';
import '../models/service_item.dart';
import '../services/service_database.dart';

class ServicePage extends StatelessWidget {
  const ServicePage({super.key});

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  // Opens the Create / Update form
  Future<void> _openForm(BuildContext context, {ServiceItem? item}) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ServiceForm(item: item),
    );
    if (message != null && context.mounted) {
      showMessage(context, message);
    }
  }

  // DELETE with a confirmation dialog
  Future<void> _confirmDelete(BuildContext context, ServiceItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete service?'),
        content: Text('"${item.title}" will be permanently removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await serviceDb.deleteService(item.id);
      if (!context.mounted) return;
      showMessage(context, 'Service deleted');
    } on FirebaseException catch (e) {
      if (!context.mounted) return;
      showMessage(context, 'Could not delete (${e.code}).', isError: true);
    } catch (_) {
      if (!context.mounted) return;
      showMessage(context, 'Could not delete. Please try again.',
          isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Services'),
        backgroundColor: brandColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () => _logout(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: accentColor,
        foregroundColor: Colors.white,
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add Service'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0x1A00796B),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.account_circle, size: 20, color: brandColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Logged in as ${user?.email ?? "unknown"}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          // READ: shows the live list from Firestore
          Expanded(
            child: StreamBuilder<List<ServiceItem>>(
              stream: serviceDb.watchServices(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Could not load services.\n${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.inventory_2_outlined,
                            size: 64, color: Colors.grey.shade500),
                        const SizedBox(height: 12),
                        const Text('No services yet'),
                        const SizedBox(height: 4),
                        const Text('Tap "Add Service" to create one'),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Card(
                      color: Colors.white,
                      surfaceTintColor: Colors.transparent,
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        leading: CircleAvatar(
                          radius: 26,
                          backgroundColor: brandColor,
                          child: Icon(item.icon, color: Colors.white),
                        ),
                        title: Text(
                          item.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 17),
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(item.description),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: brandColor),
                              tooltip: 'Edit',
                              onPressed: () => _openForm(context, item: item),
                            ),
                            IconButton(
                              icon: Icon(Icons.delete,
                                  color: Colors.red.shade700),
                              tooltip: 'Delete',
                              onPressed: () => _confirmDelete(context, item),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// The form used for both Create (item is null) and Update (item is given)
class _ServiceForm extends StatefulWidget {
  final ServiceItem? item;
  const _ServiceForm({this.item});

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late String _iconKey;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.item?.title ?? '');
    _descCtrl = TextEditingController(text: widget.item?.description ?? '');
    _iconKey = widget.item?.iconKey ?? serviceIcons.keys.first;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      if (_isEdit) {
        await serviceDb.updateService(
          widget.item!.id,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          iconKey: _iconKey,
        );
      } else {
        await serviceDb.addService(
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          iconKey: _iconKey,
        );
      }
      if (!mounted) return;
      // Closing the form sends this message back to the page
      Navigator.pop(context, _isEdit ? 'Service updated' : 'Service added');
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save (${e.code}).';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Keeps the form above the keyboard
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEdit ? 'Edit Service' : 'Add Service',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: brandColor,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: inputDecoration('Service title', Icons.title),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a title'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: inputDecoration('Description', Icons.notes),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Please enter a description'
                    : null,
              ),
              const SizedBox(height: 16),
              const Text('Choose an icon',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: serviceIcons.entries.map((e) {
                  final selected = e.key == _iconKey;
                  return InkWell(
                    onTap: () => setState(() => _iconKey = e.key),
                    borderRadius: BorderRadius.circular(30),
                    child: CircleAvatar(
                      radius: 24,
                      backgroundColor:
                      selected ? brandColor : Colors.grey.shade200,
                      child: Icon(
                        e.value,
                        color: selected ? Colors.white : Colors.black54,
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: Colors.red.shade700)),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
                    : Text(_isEdit ? 'Save Changes' : 'Add Service'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}