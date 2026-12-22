import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../models.dart';
import '../../services/backend.dart';
import '../../services/cards_pdf.dart';
import '../../services/save_file.dart';
import '../../widgets/common.dart';

bool _onlyThisComputer(String url) {
  final host = Uri.parse(url).host;
  return host == 'localhost' || host.startsWith('127.');
}

/// Addresses a phone can use. "localhost" would point it at itself.
List<String> cardAddresses(List<String> fromServer) => <String>{
      if (backend.serverUrl != null && !_onlyThisComputer(backend.serverUrl!)) backend.serverUrl!,
      ...fromServer,
    }.toList();

/// Makes the PDF of QR cards for a class, or for one student.
Future<void> printCards(BuildContext context, SchoolClass schoolClass, {String? userId}) async {
  try {
    final res = await backend.qrCards(schoolClass.id, userId: userId);
    if (!context.mounted || res.cards.isEmpty) return;
    final addresses = cardAddresses(res.addresses);
    final url = await showDialog<String>(context: context, builder: (_) => _AddressDialog(addresses: addresses));
    if (url == null || !context.mounted) return;
    final bytes = await buildCardsPdf(
      cards: res.cards,
      className: schoolClass.name,
      serverUrl: url,
      hint: context.t('cardHint'),
    );
    final path = await saveBytes(
        'QR ${schoolClass.name}${userId == null ? '' : ' ${res.cards.first.username}'}', bytes, 'pdf', MimeType.pdf);
    if (path != null && context.mounted) showInfo(context, context.t('exported', {'file': path}));
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

/// The address the phones will use, printed into every code.
class _AddressDialog extends StatefulWidget {
  const _AddressDialog({required this.addresses});
  final List<String> addresses;

  @override
  State<_AddressDialog> createState() => _AddressDialogState();
}

class _AddressDialogState extends State<_AddressDialog> {
  late final _address = TextEditingController(text: widget.addresses.firstOrNull ?? '');

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.t('cardAddress')),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _address,
            autocorrect: false,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(helperText: context.t('cardAddressHint'), helperMaxLines: 2),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final a in widget.addresses) ActionChip(label: Text(a), onPressed: () => _address.text = a),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
        FilledButton(
          onPressed: () {
            var url = _address.text.trim();
            if (url.isEmpty) return;
            if (!url.contains('://')) url = 'http://$url';
            if (Uri.tryParse(url)?.host.isNotEmpty != true || _onlyThisComputer(url)) return;
            Navigator.pop(context, url);
          },
          child: Text(context.t('makePdf')),
        ),
      ],
    );
  }
}
