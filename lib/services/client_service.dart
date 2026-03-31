import 'package:flutter/foundation.dart';
import 'package:pago_de_facturas/models/client.dart';
import 'package:pago_de_facturas/services/local_storage_service.dart';
import 'package:pago_de_facturas/utils/id.dart';

class ClientService {
  final LocalStorageService storage;
  ClientService(this.storage);

  Future<List<ClientModel>> getAll() async {
    final maps = storage.getJsonList(LocalStorageService.keyClients);
    return maps.map(ClientModel.fromJson).toList();
  }

  Future<void> saveAll(List<ClientModel> items) async {
    await storage.setJsonList(LocalStorageService.keyClients,
        items.map((e) => e.toJson()).toList());
  }

  Future<ClientModel> create({
    required String fullName,
    required String shortName,
    String? notes,
  }) async {
    final all = await getAll();
    final model = ClientModel(
      id: IdGen.newId(),
      fullName: fullName,
      shortName: shortName,
      notes: notes,
      createdAt: DateTime.now(),
    );
    all.add(model);
    await saveAll(all);
    return model;
  }

  Future<void> update(ClientModel model) async {
    final all = await getAll();
    final idx = all.indexWhere((e) => e.id == model.id);
    if (idx >= 0) {
      all[idx] = model;
      await saveAll(all);
    }
  }

  Future<void> delete(String id) async {
    final all = await getAll();
    await saveAll(all.where((e) => e.id != id).toList());
  }

  Future<ClientModel?> findById(String id) async {
    final all = await getAll();
    try {
      return all.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> seedIfEmpty() async {
    final list = await getAll();
    if (list.isNotEmpty) return;
    final now = DateTime.now();
    final demo = [
      ClientModel(
        id: IdGen.newId(),
        fullName: 'DT EXPORTS LLC',
        shortName: 'DT EXPORTS',
        notes: 'Cliente demo',
        createdAt: now,
      ),
      ClientModel(
        id: IdGen.newId(),
        fullName: 'TORRENS BUSINESS SL',
        shortName: 'TORRENS',
        createdAt: now,
        notes: 'Demo 2',
      ),
    ];
    await saveAll(demo);
  }
}
