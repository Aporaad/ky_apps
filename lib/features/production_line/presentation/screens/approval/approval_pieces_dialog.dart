import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/permission_codes.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/permission_gate.dart';
import '../../../data/models/production_models.dart';
import '../../providers/production_line_providers.dart';

/// نافذة تحديد القطع التي تُعتمد — تظهر بعد مراجعة الفاتورة
/// The piece-selection dialog shown after the invoice review.
Future<bool?> showApprovalPiecesDialog(
  BuildContext context, {
  required int ohid,
  int? billNo,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ApprovalPiecesDialog(ohid: ohid, billNo: billNo),
  );
}

class _ApprovalPiecesDialog extends ConsumerStatefulWidget {
  final int ohid;
  final int? billNo;

  const _ApprovalPiecesDialog({required this.ohid, this.billNo});

  @override
  ConsumerState<_ApprovalPiecesDialog> createState() =>
      _ApprovalPiecesDialogState();
}

class _ApprovalPiecesDialogState extends ConsumerState<_ApprovalPiecesDialog> {
  CancelToken? _token;
  List<ProductionPiece> _pieces = const [];
  final Set<int> _selected = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _token?.cancel('approval-dialog-disposed');
    super.dispose();
  }

  Future<void> _load() async {
    final token = _token = CancelToken();

    try {
      final pieces = await ref
          .read(productionLineRepositoryProvider)
          .fetchPieces('approval', widget.ohid, cancelToken: token);

      if (!mounted || token.isCancelled) return;

      setState(() {
        _pieces = pieces;
        _selected
          ..clear()
          ..addAll(pieces.map((piece) => piece.ohdid));
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || token.isCancelled) return;

      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.84,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _header(context),
            Flexible(child: _body()),
            _footer(context),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.fact_check_outlined,
              size: 20,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'اعتماد قطع الفاتورة',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'طلب ${widget.ohid}'
                  '${widget.billNo == null ? '' : ' · فاتورة ${widget.billNo}'}',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return Padding(
        padding: EdgeInsets.all(30),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 34, color: AppColors.error),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _load();
              },
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('إعادة المحاولة', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      );
    }

    if (_pieces.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, size: 40, color: AppColors.success),
            SizedBox(height: 8),
            Text(
              'لا توجد قطع بانتظار الاعتماد في هذه الفاتورة',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 8, 0),
          child: Row(
            children: [
              Text(
                '${_pieces.length} قطعة',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _saving
                    ? null
                    : () {
                        setState(() {
                          if (_selected.length == _pieces.length) {
                            _selected.clear();
                          } else {
                            _selected
                              ..clear()
                              ..addAll(_pieces.map((piece) => piece.ohdid));
                          }
                        });
                      },
                icon: const Icon(Icons.select_all_rounded, size: 15),
                label: const Text(
                  'تحديد الكل',
                  style: TextStyle(fontSize: 10.5),
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            itemCount: _pieces.length,
            itemBuilder: (context, index) {
              final piece = _pieces[index];
              final checked = _selected.contains(piece.ohdid);

              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: checked
                        ? AppColors.primary.withValues(alpha: 0.45)
                        : AppColors.border.withValues(alpha: 0.7),
                  ),
                ),
                child: CheckboxListTile(
                  value: checked,
                  onChanged: _saving
                      ? null
                      : (value) {
                          setState(() {
                            if (value == true) {
                              _selected.add(piece.ohdid);
                            } else {
                              _selected.remove(piece.ohdid);
                            }
                          });
                        },
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    '${piece.clothName ?? 'قماش'} · ${piece.colorLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    [
                      if (piece.styleName != null) piece.styleName!,
                      if (piece.clothType != null) piece.clothType!,
                      piece.measurements,
                      'عدد ${piece.qty}',
                      if (piece.gabzorHand) 'غبزور يد',
                      if (piece.tatryzIn) 'تطريز',
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.8,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _footer(BuildContext context) {
    final canApprove =
        _pieces.isNotEmpty && _selected.isNotEmpty && !_saving && _error == null;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: AppColors.border.withValues(alpha: 0.7)),
        ),
      ),
      child: Row(
        children: [
          Text(
            'المحدد: ${_selected.length}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('إلغاء', style: TextStyle(fontSize: 11.5)),
          ),
          const SizedBox(width: 6),
          PermissionGate(
            code: Perm.prodApprovalApprove,
            child: FilledButton.icon(
              onPressed: canApprove ? _approve : null,
              icon: _saving
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 17),
              label: const Text(
                'اعتماد',
                style: TextStyle(fontSize: 12),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _approve() async {
    if (_saving || _selected.isEmpty) return;

    setState(() => _saving = true);

    try {
      await ref
          .read(productionLineRepositoryProvider)
          .approve(
            items: const [],
            pieces: [
              for (final ohdid in _selected)
                {'ohid': widget.ohid, 'ohdid': ohdid},
            ],
          );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.toString();
      });
    }
  }
}
