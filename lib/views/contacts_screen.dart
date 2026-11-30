import 'package:flutter/material.dart';

import '../controllers/contacts_controller.dart';
import '../controllers/locale_controller.dart';
import '../models/trusted_contact.dart';
import '../services/launcher_service.dart';
import '../services/phone_utils.dart';
import '../theme.dart';
import 'widgets.dart';

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final form = GlobalKey<FormState>();
    final name = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('contact_add')),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: name,
                decoration: InputDecoration(labelText: tr('name')),
                validator: (v) => (v == null || v.trim().isEmpty) ? tr('required') : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('phone'), hintText: '22 123 456'),
                validator: (v) => isValidPhone(v ?? '') ? null : tr('err_phone'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('cancel'))),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: Text(tr('save')),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await ContactsController.add(name.text, phone.text);
      } catch (_) {
        if (context.mounted) showSnack(context, tr('err_generic'));
      }
    }
  }

  Future<void> _remove(BuildContext context, TrustedContact c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('contact_remove_q', {'name': c.name})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('delete'))),
        ],
      ),
    );
    if (ok == true) await ContactsController.remove(c.id);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<TrustedContact>>(
      stream: ContactsController.watch(),
      builder: (context, snapshot) {
        final contacts = snapshot.data ?? const <TrustedContact>[];
        final full = contacts.length >= ContactsController.max;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
          children: [
            InfoBox(text: tr('contacts_info', {'max': '${ContactsController.max}'})),
            const SizedBox(height: 16),
            if (snapshot.connectionState == ConnectionState.waiting && contacts.isEmpty)
              const Center(child: CircularProgressIndicator())
            else if (contacts.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(tr('contacts_empty'), textAlign: TextAlign.center),
              ),
            for (final c in contacts)
              Card(
                elevation: 0,
                color: AppColors.lilac,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.violet,
                    foregroundColor: Colors.white,
                    child: Text(c.name.isEmpty ? '?' : c.name.characters.first.toUpperCase()),
                  ),
                  title: Text(c.name),
                  subtitle: Text(c.phone, textDirection: TextDirection.ltr),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: tr('call'),
                        icon: const Icon(Icons.call, color: AppColors.teal),
                        onPressed: () => LauncherService.call(c.phone),
                      ),
                      IconButton(
                        tooltip: tr('delete'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _remove(context, c),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(full ? tr('contacts_full') : tr('contact_add')),
              onPressed: full ? null : () => _add(context),
            ),
          ],
        );
      },
    );
  }
}
