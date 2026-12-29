/// A failed Firebase operation, with a message that can be shown to the user.
class CloudException implements Exception {
  const CloudException(this.message);

  final String message;

  @override
  String toString() => 'CloudException: $message';
}
