import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/kural/errors.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

PlatformException store(PurchasesErrorCode code) =>
    PlatformException(code: '${code.index}');

void main() {
  test('store errors tell the reader what to do', () {
    expect(
      friendlyError(store(PurchasesErrorCode.paymentPendingError)),
      contains('pending'),
    );
    expect(
      friendlyError(store(PurchasesErrorCode.productAlreadyPurchasedError)),
      contains('Restore purchases'),
    );
  });

  test('other platform errors stay generic', () {
    expect(
      friendlyError(PlatformException(code: 'not_a_store_code')),
      'Something went wrong. Please try again.',
    );
  });
}
