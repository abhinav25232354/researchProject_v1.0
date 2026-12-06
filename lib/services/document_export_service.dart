import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class DocumentExportService {
  Future<void> savePdf({required String fileName, required String text}) async {
    final document = pw.Document();
    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(48),
      build: (_) => [
        ...text.split('\n').map((line) => line.trim().isEmpty
            ? pw.SizedBox(height: 8)
            : pw.Paragraph(
                text: line,
                style: const pw.TextStyle(fontSize: 11, lineSpacing: 4),
              )),
      ],
    ));
    await _save(fileName, 'pdf', Uint8List.fromList(await document.save()));
  }

  Future<void> saveDocx({required String fileName, required String text}) async {
    final archive = Archive();
    void add(String name, String contents) => archive.addFile(ArchiveFile(
        name, utf8.encode(contents).length, utf8.encode(contents)));
    add('[Content_Types].xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>''');
    add('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>''');
    final paragraphs = text.split('\n').map((line) =>
        '<w:p><w:r><w:t xml:space="preserve">${_xml(line)}</w:t></w:r></w:p>').join();
    add('word/document.xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>$paragraphs<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/></w:sectPr></w:body></w:document>''');
    await _save(fileName, 'docx', Uint8List.fromList(ZipEncoder().encode(archive)));
  }

  String _xml(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  Future<void> _save(String name, String extension, Uint8List bytes) async {
    final result = await FilePicker.saveFile(
      dialogTitle: 'Save your $extension document',
      fileName: '$name.$extension',
      bytes: bytes,
    );
    if (result == null) return;
  }
}
