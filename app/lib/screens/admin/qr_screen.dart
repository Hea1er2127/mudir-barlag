import 'package:barcode/barcode.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../services/qr_card.dart';
import '../../widgets/common.dart';
import 'cards_dialog.dart';

/// A class's QR cards on screen. One code is shown at a time, so a student
/// cannot scan a neighbour's by mistake.
class QrScreen extends StatelessWidget {
  const QrScreen({super.key, required this.schoolClass});
  final SchoolClass schoolClass;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${context.t('qrCards')} · ${schoolClass.name}'),
        actions: [
          IconButton(
              tooltip: context.t('makePdf'),
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: () => printCards(context, schoolClass)),
        ],
      ),
      body: AsyncView<({List<String> addresses, List<QrCard> cards})>(
        load: () => backend.qrCards(schoolClass.id),
        builder: (context, res, _) {
          final url = cardAddresses(res.addresses).firstOrNull;
          if (res.cards.isEmpty) return const EmptyState();
          if (url == null) {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(context.t('noAddress'))));
          }
          return ListView(children: [
            for (final (i, card) in res.cards.indexed)
              ListTile(
                leading: const Icon(Icons.qr_code_2, size: 32),
                title: Text(card.fullName),
                subtitle: Text(card.username),
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => _OneCode(cards: res.cards, index: i, url: url))),
              ),
          ]);
        },
      ),
    );
  }
}

class _OneCode extends StatefulWidget {
  const _OneCode({required this.cards, required this.index, required this.url});
  final List<QrCard> cards;
  final int index;
  final String url;

  @override
  State<_OneCode> createState() => _OneCodeState();
}

class _OneCodeState extends State<_OneCode> {
  late int _index = widget.index;

  @override
  Widget build(BuildContext context) {
    final card = widget.cards[_index];
    return Scaffold(
      appBar: AppBar(title: Text(card.fullName)),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AspectRatio(
                  aspectRatio: 1,
                  // Always black on white, with a margin, so cameras can read it.
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(20),
                    child: CustomPaint(painter: _QrPainter(encodeCard(widget.url, card.token))),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton.filledTonal(
                  onPressed: _index == 0 ? null : () => setState(() => _index--),
                  icon: const Icon(Icons.chevron_left)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text('${_index + 1} / ${widget.cards.length}'),
              ),
              IconButton.filledTonal(
                  onPressed: _index == widget.cards.length - 1 ? null : () => setState(() => _index++),
                  icon: const Icon(Icons.chevron_right)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.data);
  final String data;

  @override
  void paint(Canvas canvas, Size size) {
    // No anti-aliasing: it leaves hairlines between the squares.
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    for (final e in Barcode.qrCode().make(data, width: size.width, height: size.height)) {
      if (e is BarcodeBar && e.black) {
        canvas.drawRect(Rect.fromLTWH(e.left, e.top, e.width, e.height), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.data != data;
}
