import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// مشاركة مخرجات قسم القيود والسندات: PDF يُشارك من الذاكرة، وExcel يُكتب ثم يُشارك
/// Entries & vouchers output sharing: a PDF is shared from memory, an Excel file is written first.
///
/// ── لماذا ملف مشترك؟ لأن الشاشات الأربع (قيد، سند، قائمتان) تحتاج اسم ملف مؤرَّخاً وطريقة
///    مشاركة واحدة؛ وتكرارها في كل شاشة يجعل صيغة الاسم تنحرف بين مستند وآخر.
/// ── Why one file? The four screens (entry, voucher, two lists) need the same stamped file name
///    and one sharing path; copying that per screen lets the naming drift between documents.
class FinanceExporter {
  FinanceExporter._();

  /// طابع زمني آمن لاسم الملف (بلا محارف ممنوعة على أي نظام)
  /// A file-name-safe timestamp (no characters any platform forbids).
  static String stamp([DateTime? at]) {
    final now = at ?? DateTime.now();
    return '${now.year}${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}-'
        '${now.hour.toString().padLeft(2, '0')}'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  /// مشاركة بايتات PDF مباشرة بلا كتابة على القرص
  /// Share PDF bytes directly, without touching the disk.
  static Future<void> sharePdf({
    required Uint8List bytes,
    required String fileName,
    required String subject,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'application/pdf',
            name: fileName,
          ),
        ],
        subject: subject,
      ),
    );
  }

  /// كتابة XLSX في مجلد مستندات التطبيق ثم مشاركته — الحزمة تبني البايتات فقط
  /// Write the XLSX into the app documents directory then share it — the package builds bytes only.
  static Future<void> shareXlsx({
    required List<int> bytes,
    required String fileName,
    required String subject,
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File('${directory.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: subject),
    );
  }
}
