import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/core/utils/permission_check.dart';
import 'package:ky_apps/features/workers/data/models/worker_model.dart';
import 'package:ky_apps/features/workers/data/models/worker_pricing_model.dart';
import 'package:ky_apps/features/workers/presentation/providers/worker_pricing_provider.dart';

void main() {
  group('WorkerPricingModel', () {
    test('parses uppercase Oracle keys, string numbers, and Arabic fields', () {
      final model = WorkerPricingModel.fromJson({
        'SEQ': '12',
        'TAILOR_NO': '45',
        'CUST_GROUP_ID': '5',
        'STYLE_NO': '301',
        'STYLE_NAME': 'قميص',
        'PIECE_PRICE': '1250.50',
        'ADD_COST1': '15',
        'ADD_COST2': 0,
        'ADD_COST3': '2.5',
        'NOTES1': 'ملاحظة عربية',
      });

      expect(model.seq, 12);
      expect(model.workerNo, 45);
      expect(model.requestType, 5);
      expect(model.styleNo, 301);
      expect(model.styleName, 'قميص');
      expect(model.piecePrice, 1250.5);
      expect(model.addCost1, 15);
      expect(model.addCost2, 0);
      expect(model.addCost3, 2.5);
      expect(model.notes, 'ملاحظة عربية');
    });

    test('cutter payload never contains tailor-only additional wages', () {
      const pricing = WorkerPricingModel(
        seq: 1,
        workerNo: 4,
        requestType: 6,
        styleNo: 302,
        styleName: 'ثوب',
        piecePrice: 800,
        addCost1: 12,
        addCost2: 13,
        addCost3: 14,
      );

      final cutterPayload = pricing.toJsonForApi(WorkerType.cutter);
      final tailorPayload = pricing.toJsonForApi(WorkerType.tailor);
      expect(cutterPayload.keys, isNot(contains('add_cost1')));
      expect(cutterPayload.keys, isNot(contains('add_cost2')));
      expect(cutterPayload.keys, isNot(contains('add_cost3')));
      expect(tailorPayload['add_cost1'], 12);
      expect(tailorPayload['add_cost2'], 13);
      expect(tailorPayload['add_cost3'], 14);
    });
  });

  group('WorkerPricingState pending mutations', () {
    const original = WorkerPricingModel(
      seq: 4,
      workerNo: 8,
      requestType: 5,
      styleNo: 301,
      styleName: 'قميص',
      piecePrice: 100,
    );

    test('staged create is visible without changing the server rows', () {
      const staged = WorkerPricingModel(
        seq: 5,
        workerNo: 8,
        requestType: 6,
        styleNo: 302,
        styleName: 'ثوب',
        piecePrice: 200,
      );
      const state = WorkerPricingState(
        rows: [original],
        pending: [PricingMutation(PricingMutationType.create, staged)],
      );

      expect(state.rows, [original]);
      expect(state.visibleRows, [original, staged]);
      expect(state.pendingCount, 1);
    });

    test('update and delete are reflected locally and retain their mutation order', () {
      const updated = WorkerPricingModel(
        seq: 4,
        workerNo: 8,
        requestType: 5,
        styleNo: 301,
        styleName: 'قميص',
        piecePrice: 300,
      );
      final state = WorkerPricingState(
        rows: const [original],
        pending: [
          const PricingMutation(PricingMutationType.update, updated),
          const PricingMutation(PricingMutationType.delete, WorkerPricingModel(
            seq: 6,
            workerNo: 8,
            requestType: 5,
            styleNo: 303,
            styleName: 'جاكيت',
            piecePrice: 90,
          )),
        ],
      );

      expect(state.visibleRows.single.piecePrice, 300);
      expect(state.pending.map((item) => item.type), [PricingMutationType.update, PricingMutationType.delete]);
    });
  });

  test('pricing permission codes exist and preserve deny-by-default behavior', () {
    for (final code in [
      Perm.cuttersPricingView,
      Perm.cuttersPricingCreate,
      Perm.cuttersPricingUpdate,
      Perm.cuttersPricingDelete,
      Perm.tailorsPricingView,
      Perm.tailorsPricingCreate,
      Perm.tailorsPricingUpdate,
      Perm.tailorsPricingDelete,
    ]) {
      expect(allPermissionCodes, contains(code));
      expect(canCode(granted: const {}, isAdmin: false, code: code), isFalse);
    }
    expect(canCode(granted: const {Perm.tailorsWildcard}, isAdmin: false, code: Perm.tailorsPricingCreate), isTrue);
  });
}
