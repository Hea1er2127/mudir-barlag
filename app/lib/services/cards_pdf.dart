import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models.dart';
import 'qr_card.dart';

/// A4 pages with eight cards each, to print and cut out.
Future<Uint8List> buildCardsPdf({
  required List<QrCard> cards,
  required String className,
  required String serverUrl,
  required String hint,
}) async {
  // Fonts with Turkmen and Russian letters.
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
  final doc = pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));

  pw.Widget card(QrCard c) => pw.Container(
        width: 265,
        height: 188,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey600, width: 0.8)),
        child: pw.Row(children: [
          pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(), data: encodeCard(serverUrl, c.token), width: 120, height: 120, drawText: false),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Mudir barlag', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                pw.SizedBox(height: 6),
                pw.Text(c.fullName, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold), maxLines: 3),
                pw.SizedBox(height: 4),
                pw.Text(className, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Text(c.username, style: const pw.TextStyle(fontSize: 10)),
                pw.SizedBox(height: 8),
                pw.Text(hint, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
              ],
            ),
          ),
        ]),
      );

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(24),
    build: (_) => [
      pw.Wrap(spacing: 8, runSpacing: 6, children: [for (final c in cards) card(c)]),
    ],
  ));
  return doc.save();
}
