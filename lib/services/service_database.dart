import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/service_item.dart';

// All Firestore work lives here, so the pages stay simple
class ServiceDatabase {
  final CollectionReference<Map<String, dynamic>> _col =
  FirebaseFirestore.instance.collection('services');

  // READ: a live list that updates by itself after every change
  Stream<List<ServiceItem>> watchServices() {
    return _col
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(ServiceItem.fromDoc).toList());
  }

  // CREATE
  Future<void> addService({
    required String title,
    required String description,
    required String iconKey,
  }) {
    return _col.add({
      'title': title,
      'description': description,
      'icon': iconKey,
      'ownerId': FirebaseAuth.instance.currentUser?.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // UPDATE
  Future<void> updateService(
      String id, {
        required String title,
        required String description,
        required String iconKey,
      }) {
    return _col.doc(id).update({
      'title': title,
      'description': description,
      'icon': iconKey,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // DELETE
  Future<void> deleteService(String id) {
    return _col.doc(id).delete();
  }
}

// One shared copy used by the whole app
final serviceDb = ServiceDatabase();