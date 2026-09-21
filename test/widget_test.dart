// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gm_glasses_flutter/main.dart';
import 'package:gm_glasses_flutter/ui/glasses_controller.dart';

void main() {
  testWidgets('scan screen renders when disconnected', (tester) async {
    await tester.pumpWidget(GmGlassesApp(controller: GlassesController()));
    expect(find.text('Scan for glasses'), findsOneWidget);
    expect(find.byIcon(Icons.bluetooth_disabled), findsNothing);
  });
}
