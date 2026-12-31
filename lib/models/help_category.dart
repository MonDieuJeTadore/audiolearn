// lib/models/help_category.dart

import 'package:material_ui/material_ui.dart';

class HelpCategory {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final String jsonFilePath;

  HelpCategory({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.jsonFilePath,
  });
}