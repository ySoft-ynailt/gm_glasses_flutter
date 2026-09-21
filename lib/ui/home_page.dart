// Copyright (c) 2026 Ycommy. Licensed under the MIT License.

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../gm/gm.dart';
import 'glasses_controller.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});

  final GlassesController controller;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _text = TextEditingController(text: 'Hello from Ycommy');
  double _brightness = 5;

  GlassesController get c => widget.controller;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('GM Glasses · Ycommy'),
          actions: [
            if (c.connected)
              IconButton(
                tooltip: 'Disconnect',
                icon: const Icon(Icons.bluetooth_disabled),
                onPressed: c.disconnect,
              ),
          ],
        ),
        body: c.connected ? _connectedView(context) : _scanView(context),
      ),
    );
  }

  Widget _scanView(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: c.scanning ? null : c.scan,
            icon: c.scanning
                ? const SizedBox(
                    width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search),
            label: Text(c.scanning ? 'Scanning…' : 'Scan for glasses'),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: c.scanResults.length,
            itemBuilder: (context, i) {
              final r = c.scanResults[i];
              final name = r.advertisementData.advName.isEmpty
                  ? r.device.platformName
                  : r.advertisementData.advName;
              return ListTile(
                leading: const Icon(Icons.visibility),
                title: Text(name.isEmpty ? '(no name)' : name),
                subtitle: Text('${r.device.remoteId}  ·  ${r.rssi} dBm'),
                trailing: c.connecting
                    ? const SizedBox(
                        width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.chevron_right),
                onTap: c.connecting ? null : () => c.connect(r.device),
              );
            },
          ),
        ),
        _logView(),
      ],
    );
  }

  Widget _connectedView(BuildContext context) {
    final info = c.info;
    final st = c.status;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(info?.model ?? 'Unknown model'),
            subtitle: Text(
              'fw ${info?.firmwareVersion ?? '?'} · sn ${info?.serialNumber ?? '?'}\n'
              'battery ${st?.battery ?? '?'}%${st?.charging == true ? ' (charging)' : ''} · '
              'brightness ${st?.brightness ?? '?'} · height ${st?.position ?? '?'}',
            ),
            isThreeLine: true,
            trailing: IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: c.refreshStatus,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton(onPressed: c.heartbeat, child: const Text('Heartbeat')),
            OutlinedButton(onPressed: c.hudClear, child: const Text('Clear HUD')),
            OutlinedButton(
              onPressed: () => c.notify('Ycommy', 'Build is green'),
              child: const Text('Notification'),
            ),
            OutlinedButton(
              onPressed: () => c.media(GmMediaOp.play),
              child: const Text('Media play'),
            ),
            OutlinedButton(
              onPressed: () => c.media(GmMediaOp.pause),
              child: const Text('Media pause'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Brightness ${_brightness.round()}',
            style: Theme.of(context).textTheme.titleSmall),
        Slider(
          value: _brightness,
          min: 0,
          max: 10,
          divisions: 10,
          onChanged: (v) => setState(() => _brightness = v),
          onChangeEnd: (v) => c.setBrightness(v.round()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          decoration: const InputDecoration(
            labelText: 'HUD text (Web Bridge plugin must be running)',
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => c.hudText(_text.text),
          icon: const Icon(Icons.send),
          label: const Text('Send to HUD'),
        ),
        const SizedBox(height: 16),
        _logView(),
      ],
    );
  }

  Widget _logView() {
    return Container(
      height: 220,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: ListView.builder(
        reverse: true,
        itemCount: c.log.length,
        itemBuilder: (context, i) => Text(
          c.log[c.log.length - 1 - i],
          style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
        ),
      ),
    );
  }
}
