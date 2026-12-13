import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// Firestore cannot store an icon, so we store a short name and look the icon up here
const Map<String, IconData> serviceIcons = {
  'cleaning': Icons.cleaning_services,
  'plumbing': Icons.plumbing,
  'electrical': Icons.electrical_services,
  'aircon': Icons.ac_unit,
  'painting': Icons.format_paint,
  'gardening': Icons.yard,
  'repair': Icons.build,
  'moving': Icons.local_shipping,
};

// One service item
class ServiceItem {
  final String id;
  final String title;
  final String description;
  final String iconKey;

  const ServiceItem({
    required this.id,
    required this.title,
    required this.description,
    required this.iconKey,
  });

  IconData get icon => serviceIcons[iconKey] ?? Icons.home_repair_service;

  // Turns a Firestore document into a ServiceItem
  factory ServiceItem.fromDoc(
      QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return ServiceItem(
      id: doc.id,
      title: (data['title'] ?? '') as String,
      description: (data['description'] ?? '') as String,
      iconKey: (data['icon'] ?? 'repair') as String,
    );
  }
}