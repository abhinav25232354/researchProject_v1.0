import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../models/research_models.dart';

class PdfExtractorService {
  static String _normalizeLine(String raw) {
    return raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'\u0000'), '')
        .replaceAll(RegExp(r'[ \t]+\n'), '\n')
        .trim();
  }

  static List<String> _extractUrlsAndDois(String text) {
    final links = <String>{};
    final urlRegex = RegExp(r'https?://[^\s<>"\)\]]+', caseSensitive: false);
    for (final match in urlRegex.allMatches(text)) {
      final cleaned = match.group(0)!.replaceAll(RegExp(r'[.,;:]+$'), '');
      if (cleaned.length > 10) links.add(cleaned);
    }

    final doiRegex = RegExp(
      r'\b(10\.\d{4,9}/[-._;()/:A-Za-z0-9]+)\b',
      caseSensitive: false,
    );
    for (final match in doiRegex.allMatches(text)) {
      final doi = match.group(1)!.replaceAll(RegExp(r'[.,;:]+$'), '');
      links.add('https://doi.org/$doi');
    }

    return links.toList();
  }

  Future<Uint8List> _readBytes(PlatformFile file) async {
    try {
      return await file.readAsBytes();
    } catch (error, stackTrace) {
      debugPrint('Folio & Thesis: could not read PDF bytes: $error\n$stackTrace');
      throw FriendlyException(
        title: 'Could Not Read PDF File',
        message: 'Unable to read bytes from "${file.name}".',
        hint: 'Try picking the PDF again from local device storage.',
      );
    }
  }

  Future<List<ResearchDocument>> extractPdfs(List<PlatformFile> files) async {
    final results = <ResearchDocument>[];
    for (var idx = 0; idx < files.length; idx++) {
      final doc = await extractSinglePdf(files[idx], idx);
      results.add(doc);
    }
    return results;
  }

  Future<ResearchDocument> extractSinglePdf(
    PlatformFile file,
    int sequenceIndex,
  ) async {
    final bytes = await _readBytes(file);
    PdfDocument? pdfDoc;

    try {
      pdfDoc = PdfDocument(inputBytes: bytes);
      final pageCount = pdfDoc.pages.count;
      if (pageCount == 0) {
        throw FriendlyException(
          title: 'Empty PDF Document',
          message: '"${file.name}" has zero readable pages.',
          hint: 'Please check the file and select another academic PDF.',
        );
      }

      final extractor = PdfTextExtractor(pdfDoc);
      final pages = <ExtractedPage>[];
      final embeddedLinks = <String>{};

      for (var p = 0; p < pageCount; p++) {
        final rawText = extractor.extractText(startPageIndex: p, endPageIndex: p);
        final cleaned = _normalizeLine(rawText);
        pages.add(ExtractedPage(pageNumber: p + 1, text: cleaned));

        for (final link in _extractUrlsAndDois(cleaned)) {
          embeddedLinks.add(link);
        }

        // Also capture clickable hyperlink annotations embedded in the PDF
        final page = pdfDoc.pages[p];
        for (var a = 0; a < page.annotations.count; a++) {
          final annotation = page.annotations[a];
          if (annotation is PdfUriAnnotation) {
            final uri = annotation.uri.trim();
            if (uri.startsWith('http://') || uri.startsWith('https://')) {
              embeddedLinks.add(uri);
            }
          }
        }
      }

      final combinedChars =
          pages.fold<int>(0, (sum, page) => sum + page.text.length);
      if (combinedChars < 12) {
        throw FriendlyException(
          title: 'No Embedded Text Layer Found',
          message:
              '"${file.name}" appears to be an image-only scan without selectable text.',
          hint:
              'Convert or OCR this PDF locally before importing, or paste its text directly into Abstract / Refine Thesis.',
        );
      }

      final pageBreaks = <PageBreak>[];
      final fullBuf = StringBuffer();
      var cursor = 0;
      for (var i = 0; i < pages.length; i++) {
        if (i > 0) {
          fullBuf.write('\n\n');
          cursor += 2;
        }
        final pageText = pages[i].text;
        final startOffset = cursor;
        fullBuf.write(pageText);
        cursor += pageText.length;
        pageBreaks.add(
          PageBreak(
            pageNumber: pages[i].pageNumber,
            startOffset: startOffset,
            endOffset: cursor,
          ),
        );
      }

      final fullText = fullBuf.toString();
      final wordCount = fullText.trim().isEmpty
          ? 0
          : fullText.trim().split(RegExp(r'\s+')).length;

      return ResearchDocument(
        id: 'doc_${DateTime.now().microsecondsSinceEpoch}_$sequenceIndex',
        fileName: file.name,
        fileSize: bytes.length,
        uploadedAt: DateTime.now().toIso8601String(),
        pageCount: pages.length,
        wordCount: wordCount,
        pages: pages,
        pageBreaks: pageBreaks,
        fullText: fullText,
        extractionMethod: 'local-pdf',
        embeddedLinks: embeddedLinks.toList(),
      );
    } on FriendlyException {
      rethrow;
    } catch (error, stackTrace) {
      debugPrint('Folio & Thesis: PDF parsing failed for ${file.name}: $error\n$stackTrace');
      throw FriendlyException(
        title: 'Unable to Read PDF',
        message: '"${file.name}" could not be parsed offline.',
        hint:
            'Make sure the PDF is unencrypted and not password-protected.',
      );
    } finally {
      pdfDoc?.dispose();
    }
  }
}
