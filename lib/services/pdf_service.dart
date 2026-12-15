import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/document_item.dart';

class PdfGenerationParams {
  final List<Uint8List> imagesBytes;
  const PdfGenerationParams({required this.imagesBytes});
}

class AdvancedPdfParams {
  final List<DocumentItem> documents;
  const AdvancedPdfParams({required this.documents});
}

bool _canDecodeImage(Uint8List bytes) {
  try {
    pw.MemoryImage(bytes);
    return true;
  } catch (_) {
    return false;
  }
}

/// الخط العربي بيتحمّل من الإنترنت، فبنحمّله بس لو فيه صورة فشل قراءتها واحتجنا نكتب نص.
/// كده تصدير الـ PDF بيشتغل أسرع وبدون إنترنت في الحالة العادية.
Future<pw.ThemeData?> _buildTheme(bool needsFont) async {
  if (!needsFont) return null;
  pw.Font arabicFont;
  try {
    arabicFont = await PdfGoogleFonts.notoNaskhArabicRegular();
  } catch (_) {
    arabicFont = pw.Font.helvetica();
  }
  return pw.ThemeData.withFont(base: arabicFont);
}

Future<Uint8List> _buildPdfInBackground(PdfGenerationParams params) async {
  final pdf = pw.Document();
  final needsFont = params.imagesBytes.any((b) => !_canDecodeImage(b));

  final theme = await _buildTheme(needsFont);

  for (final bytes in params.imagesBytes) {
    pw.MemoryImage? image;
    try {
      image = pw.MemoryImage(bytes);
    } catch (_) {
      image = null;
    }

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        textDirection: pw.TextDirection.rtl,
        build: (context) {
          if (image != null) {
            return pw.Center(
              child: pw.Image(image, fit: pw.BoxFit.contain),
            );
          } else {
            return pw.Center(
              child: pw.Text('ملف نصي أو مستند'),
            );
          }
        },
      ),
    );
  }

  return await pdf.save();
}

Future<Uint8List> _buildAdvancedPdfInBackground(AdvancedPdfParams params) async {
  final pdf = pw.Document();
  final needsFont = params.documents.any((d) => !_canDecodeImage(d.originalBytes));

  final theme = await _buildTheme(needsFont);

  List<DocumentItem> docs = params.documents;
  
  int i = 0;
  while (i < docs.length) {
    final doc = docs[i];
    
    pw.MemoryImage? img1;
    try {
      img1 = pw.MemoryImage(doc.originalBytes);
    } catch (_) {
      img1 = null;
    }

    if (doc.layoutMode == DocumentLayoutMode.dual && i + 1 < docs.length) {
      final doc2 = docs[i + 1];
      pw.MemoryImage? img2;
      try {
        img2 = pw.MemoryImage(doc2.originalBytes);
      } catch (_) {
        img2 = null;
      }

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          theme: theme,
          textDirection: pw.TextDirection.rtl,
          build: (context) {
            return pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Center(
                    child: img1 != null 
                        ? pw.Image(img1, fit: pw.BoxFit.contain)
                        : pw.Text(doc.name, style: const pw.TextStyle(fontSize: 14)),
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Center(
                    child: img2 != null 
                        ? pw.Image(img2, fit: pw.BoxFit.contain)
                        : pw.Text(doc2.name, style: const pw.TextStyle(fontSize: 14)),
                  ),
                ),
              ],
            );
          },
        ),
      );
      i += 2;
    } else if (doc.layoutMode == DocumentLayoutMode.grid && i + 3 < docs.length) {
      final d1 = docs[i];
      final d2 = docs[i + 1];
      final d3 = docs[i + 2];
      final d4 = docs[i + 3];

      pw.MemoryImage? im1, im2, im3, im4;
      try { im1 = pw.MemoryImage(d1.originalBytes); } catch (_) {}
      try { im2 = pw.MemoryImage(d2.originalBytes); } catch (_) {}
      try { im3 = pw.MemoryImage(d3.originalBytes); } catch (_) {}
      try { im4 = pw.MemoryImage(d4.originalBytes); } catch (_) {}

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          theme: theme,
          textDirection: pw.TextDirection.rtl,
          build: (context) {
            return pw.Column(
              children: [
                pw.Expanded(
                  child: pw.Row(
                    children: [
                      pw.Expanded(child: pw.Center(child: im1 != null ? pw.Image(im1, fit: pw.BoxFit.contain) : pw.Text(d1.name))),
                      pw.Expanded(child: pw.Center(child: im2 != null ? pw.Image(im2, fit: pw.BoxFit.contain) : pw.Text(d2.name))),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Row(
                    children: [
                      pw.Expanded(child: pw.Center(child: im3 != null ? pw.Image(im3, fit: pw.BoxFit.contain) : pw.Text(d3.name))),
                      pw.Expanded(child: pw.Center(child: im4 != null ? pw.Image(im4, fit: pw.BoxFit.contain) : pw.Text(d4.name))),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
      i += 4;
    } else {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          theme: theme,
          textDirection: pw.TextDirection.rtl,
          build: (context) {
            return pw.Center(
              child: img1 != null
                  ? pw.Image(img1, fit: pw.BoxFit.contain)
                  : pw.Column(
                      mainAxisAlignment: pw.MainAxisAlignment.center,
                      children: [
                        pw.Text('مستند: ${doc.name}', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                        pw.SizedBox(height: 10),
                        pw.Text('الحجم: ${doc.formattedSize}', style: const pw.TextStyle(fontSize: 14)),
                      ],
                    ),
            );
          },
        ),
      );
      i += 1;
    }
  }

  return await pdf.save();
}

class PdfService {
  static Future<Uint8List> generatePdfFromImages(List<Uint8List> imagesBytes) async {
    return await compute(_buildPdfInBackground, PdfGenerationParams(imagesBytes: imagesBytes));
  }

  static Future<Uint8List> generateAdvancedPdf(List<DocumentItem> documents) async {
    return await compute(_buildAdvancedPdfInBackground, AdvancedPdfParams(documents: documents));
  }
}
