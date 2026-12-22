import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../l10n/l10n.dart';
import '../services/qr_card.dart';

/// Camera view that returns the first Mudir barlag card it sees.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _done = false;
  bool _otherCode = false;

  void _detected(BarcodeCapture capture) {
    if (_done) return;
    for (final code in capture.barcodes) {
      final card = decodeCard(code.rawValue);
      if (card != null) {
        _done = true;
        Navigator.pop(context, card);
        return;
      }
    }
    if (!_otherCode) setState(() => _otherCode = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('scanQr'))),
      body: Column(children: [
        Expanded(
          child: MobileScanner(
            onDetect: _detected,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(context.t('cameraError'), textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(context.t(_otherCode ? 'notOurQr' : 'scanHint'), textAlign: TextAlign.center),
        ),
      ]),
    );
  }
}
