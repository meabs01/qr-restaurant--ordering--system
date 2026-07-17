import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:qr_flutter/qr_flutter.dart' as qr;

import '../models/order.dart';

/// Builds a branded, professional PDF receipt for a paid order. The QR encodes
/// the HMAC-signed receipt token so anyone scanning it can verify offline.
class ReceiptPdfBuilder {
  static const PdfColor _brand = PdfColor.fromInt(0xFFFF6600);
  static const PdfColor _brandDeep = PdfColor.fromInt(0xFFE54E00);
  static const PdfColor _ink = PdfColor.fromInt(0xFF222222);
  static const PdfColor _muted = PdfColor.fromInt(0xFF777777);
  static const PdfColor _rowTint = PdfColor.fromInt(0xFFFFF3EC);

  static Future<File> build({
    required Order order,
    required String receiptToken,
    required String restaurantName,
  }) async {
    final pdf = pw.Document();
    final qrBytes = await _renderQr(receiptToken);

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: pw.EdgeInsets.zero,
        build: (ctx) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _header(restaurantName),
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(32, 24, 32, 24),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  _metaBlock(order),
                  pw.SizedBox(height: 18),
                  _itemsTable(order),
                  pw.SizedBox(height: 16),
                  _totals(order),
                  pw.SizedBox(height: 26),
                  if (qrBytes != null) _verifyBlock(qrBytes, receiptToken),
                  pw.Spacer(),
                  _footer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/melodian-receipt-${order.trackerCode}.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  static pw.Widget _header(String restaurantName) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.fromLTRB(32, 30, 32, 26),
      decoration: const pw.BoxDecoration(
        gradient: pw.LinearGradient(
          begin: pw.Alignment.topLeft,
          end: pw.Alignment.bottomRight,
          colors: [_brand, _brandDeep],
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                restaurantName,
                style: pw.TextStyle(
                  color: PdfColors.white,
                  fontSize: 28,
                  fontWeight: pw.FontWeight.bold,
                  fontStyle: pw.FontStyle.italic,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text('SCAN · ORDER · SAVOR',
                  style: pw.TextStyle(color: PdfColors.white, fontSize: 8, letterSpacing: 3)),
            ],
          ),
          pw.Text('OFFICIAL RECEIPT',
              style: pw.TextStyle(color: PdfColors.white, fontSize: 12, fontWeight: pw.FontWeight.bold, letterSpacing: 1)),
        ],
      ),
    );
  }

  static pw.Widget _metaBlock(Order order) {
    final rows = <List<String>>[
      ['Tracker', order.trackerCode],
      ['Order ID', order.id],
      ['Type', order.orderType.label],
      if (order.tableLabel != null) ['Table', order.tableLabel!],
      if (order.deliveryAddress != null) ['Deliver to', order.deliveryAddress!],
      if (order.paystackReference != null) ['Payment ref', order.paystackReference!],
      ['Placed', _formatDate(order.placedAt)],
    ];
    return pw.Container(
      padding: const pw.EdgeInsets.all(14),
      decoration: pw.BoxDecoration(
        color: _rowTint,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        children: [
          for (final r in rows)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.SizedBox(
                    width: 90,
                    child: pw.Text(r[0], style: pw.TextStyle(color: _muted, fontSize: 10)),
                  ),
                  pw.Expanded(
                    child: pw.Text(r[1], style: pw.TextStyle(color: _ink, fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _itemsTable(Order order) {
    return pw.TableHelper.fromTextArray(
      headers: ['Item', 'Qty', 'Unit', 'Amount'],
      data: order.items
          .map((i) => [
                i.name,
                '${i.quantity}',
                'NGN ${i.unitPrice.toStringAsFixed(2)}',
                'NGN ${i.lineTotal.toStringAsFixed(2)}',
              ])
          .toList(),
      headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
      headerDecoration: const pw.BoxDecoration(color: _brand),
      cellStyle: pw.TextStyle(color: _ink, fontSize: 10),
      rowDecoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: .5)),
      ),
      oddRowDecoration: const pw.BoxDecoration(color: _rowTint),
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
      },
      headerAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
      },
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    );
  }

  static pw.Widget _totals(Order order) {
    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.SizedBox(
        width: 240,
        child: pw.Column(
          children: [
            _totalRow('Subtotal', 'NGN ${order.subtotal.toStringAsFixed(2)}'),
            if (order.dispatchFee != null)
              _totalRow('Delivery', 'NGN ${order.dispatchFee!.toStringAsFixed(2)}'),
            pw.Divider(color: PdfColors.grey400),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL', style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _ink)),
                pw.Text('NGN ${order.total.toStringAsFixed(2)}',
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: _brand)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _totalRow(String label, String value) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: pw.TextStyle(color: _muted, fontSize: 11)),
            pw.Text(value, style: pw.TextStyle(color: _ink, fontSize: 11)),
          ],
        ),
      );

  static pw.Widget _verifyBlock(Uint8List qrBytes, String token) {
    return pw.Center(
      child: pw.Column(
        children: [
          pw.Text('Scan to verify this receipt',
              style: pw.TextStyle(fontSize: 10, color: _muted)),
          pw.SizedBox(height: 6),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey300)),
            child: pw.Image(pw.MemoryImage(qrBytes), width: 130, height: 130),
          ),
          pw.SizedBox(height: 6),
          pw.SizedBox(
            width: 320,
            child: pw.Text(
              token,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 7, font: pw.Font.courier(), color: _muted),
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _footer() {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Divider(color: PdfColors.grey300),
        pw.SizedBox(height: 4),
        pw.Text('Thank you for dining with Melodian',
            style: pw.TextStyle(color: _ink, fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text('This receipt is HMAC-signed. Scan the QR to verify its authenticity.',
            style: pw.TextStyle(color: _muted, fontSize: 8)),
      ],
    );
  }

  static String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static Future<Uint8List?> _renderQr(String data) async {
    try {
      final painter = qr.QrPainter(
        data: data,
        version: qr.QrVersions.auto,
        gapless: true,
        errorCorrectionLevel: qr.QrErrorCorrectLevel.M,
      );
      final image = await painter.toImage(280);
      final bd = await image.toByteData(format: ui.ImageByteFormat.png);
      return bd?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}
