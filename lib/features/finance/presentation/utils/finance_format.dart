/// تنسيقات يشترك فيها عرض المستند على الشاشة ومولّد PDF — مصدر واحد للنص نفسه
/// Formats shared by the on-screen document view and the PDF builder — one source for one string.
///
/// ── تاريخ التدقيق كان مكتوباً في الطبقتين بيدين، وأول تعديل على إحداهما كان سيُنتج مستنداً
///    يخالف ما يراه المستخدم. هنا يُكتب مرة واحدة ويُقرأ من الاثنتين.
/// ── The audit timestamp was written twice by two hands; the first edit to one of them would
///    produce a document that contradicts what the user sees. It is written once, read by both.
library;

/// طابع زمني للتدقيق كما يكتبه الخادم (بلا ثوانٍ)
/// An audit timestamp as the server writes it (no seconds).
String financeAuditStamp(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/'
    '${value.year} ${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
