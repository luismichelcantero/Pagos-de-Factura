import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/services/client_service.dart';
import 'package:pago_de_facturas/widgets/app_top_bar.dart';

class ClientFormPage extends StatefulWidget {
  const ClientFormPage({super.key, this.clientId});
  final String? clientId;

  @override
  State<ClientFormPage> createState() => _ClientFormPageState();
}

class _ClientFormPageState extends State<ClientFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _shortName = TextEditingController();
  final _notes = TextEditingController();
  ClientModel? _model;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.clientId == null) return;
    final service = context.read<ClientService>();
    final list = await service.getAll();
    final m = list.firstWhere((e) => e.id == widget.clientId, orElse: () => list.first);
    setState(() {
      _model = m;
      _fullName.text = m.fullName;
      _shortName.text = m.shortName;
      _notes.text = m.notes ?? '';
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final service = context.read<ClientService>();
    if (_model == null) {
      await service.create(
        fullName: _fullName.text.trim(),
        shortName: _shortName.text.trim(),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      );
    } else {
      await service.update(_model!.copyWith(
        fullName: _fullName.text.trim(),
        shortName: _shortName.text.trim(),
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      ));
    }
    if (mounted) context.pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = _model != null;
    return Scaffold(
      appBar: AppTopBar(title: isEdit ? 'Editar Cliente' : 'Nuevo Cliente', showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  TextFormField(
                    controller: _fullName,
                    decoration: const InputDecoration(labelText: 'Nombre completo'),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _shortName,
                    decoration: const InputDecoration(labelText: 'Alias/Nombre corto'),
                    // Optional field
                    validator: (_) => null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notes,
                    decoration: const InputDecoration(labelText: 'Notas (opcional)'),
                    minLines: 2,
                    maxLines: 4,
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('Guardar'),
            )
          ],
        ),
      ),
    );
  }
}
