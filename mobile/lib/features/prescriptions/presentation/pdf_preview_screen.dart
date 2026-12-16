import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/legacy_material.dart';

/// Aperçu d'un PDF avec impression et partage / téléchargement (menu natif « Enregistrer »).
class PdfPreviewScreen extends StatelessWidget {
  const PdfPreviewScreen({super.key, required this.title, required this.fileName, required this.generate});

  final String title;
  final String fileName;
  final Future<Uint8List> Function() generate;

  static Future<void> open(BuildContext context,
          {required String title, required String fileName, required Future<Uint8List> Function() generate}) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PdfPreviewScreen(title: title, fileName: fileName, generate: generate)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            IconButton(
              tooltip: 'Télécharger / partager',
              icon: const Icon(Icons.download_outlined),
              onPressed: () async {
                try {
                  await Printing.sharePdf(bytes: await generate(), filename: fileName);
                } catch (e) {
                  if (context.mounted) AppFeedback.error(context, 'Partage impossible : $e');
                }
              },
            ),
          ],
        ),
        body: LegacyMaterialSurface(
          child: PdfPreview(
            build: (_) => generate(),
            pdfFileName: fileName,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            allowSharing: true,
            allowPrinting: true,
          ),
        ),
      );
}
