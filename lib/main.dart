// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'package:flutter/material.dart';

import 'ui/glasses_controller.dart';
import 'ui/home_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(GmGlassesApp(controller: GlassesController()));
}

class GmGlassesApp extends StatelessWidget {
  const GmGlassesApp({super.key, required this.controller});

  final GlassesController controller;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GM Glasses · Ycommy',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: Colors.teal, brightness: Brightness.dark, useMaterial3: true),
      home: HomePage(controller: controller),
    );
  }
}
