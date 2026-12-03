enum ContactActionResult { opened, missingNumber, unavailable }

abstract interface class ContactActions {
  Future<ContactActionResult> call(String phone);
  Future<ContactActionResult> sms(String phone);
}
