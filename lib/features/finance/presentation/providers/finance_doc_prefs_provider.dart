import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_notifier.dart';

enum FinancePaperSize { a4, a5 }

/// Session-only print options, shared by screen preview and generated documents.
class FinanceDocPrefs {
  final bool showLetterhead;
  final bool showSignatures;
  final bool showSubDetails;
  final double fontSize;
  final FinancePaperSize paperSize;
  const FinanceDocPrefs({
    this.showLetterhead = true,
    this.showSignatures = true,
    this.showSubDetails = true,
    this.fontSize = 11,
    this.paperSize = FinancePaperSize.a4,
  });

  FinanceDocPrefs copyWith({
    bool? showLetterhead,
    bool? showSignatures,
    bool? showSubDetails,
    double? fontSize,
    FinancePaperSize? paperSize,
  }) => FinanceDocPrefs(
    showLetterhead: showLetterhead ?? this.showLetterhead,
    showSignatures: showSignatures ?? this.showSignatures,
    showSubDetails: showSubDetails ?? this.showSubDetails,
    fontSize: (fontSize ?? this.fontSize).clamp(8, 18).toDouble(),
    paperSize: paperSize ?? this.paperSize,
  );
}

class FinanceDocPrefsNotifier extends Notifier<FinanceDocPrefs> {
  @override
  FinanceDocPrefs build() {
    ref.watch(
      authNotifierProvider.select(
        (auth) => (auth.isAuthenticated, auth.user?.id),
      ),
    );
    return const FinanceDocPrefs();
  }

  void update(FinanceDocPrefs value) => state = value.copyWith();
  void reset() => state = const FinanceDocPrefs();
}

final financeDocPrefsProvider =
    NotifierProvider<FinanceDocPrefsNotifier, FinanceDocPrefs>(
      FinanceDocPrefsNotifier.new,
    );
