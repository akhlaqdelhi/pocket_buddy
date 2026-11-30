import 'payment_form.dart';

class EditPaymentScreen extends PaymentFormScreen {
  const EditPaymentScreen({
    super.key,
    required super.repository,
    required super.billers,
    required String paymentId,
  }) : super(paymentId: paymentId);
}
