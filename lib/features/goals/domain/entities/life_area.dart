import 'package:flutter/foundation.dart';

@immutable
class LifeArea {
  const LifeArea({
    required this.id,
    required this.name,
    required this.description,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
    this.colorHex,
  });

  final String id;
  final String name;
  final String description;
  final String? colorHex;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;
}
