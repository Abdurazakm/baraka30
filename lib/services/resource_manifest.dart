import 'package:crypto/crypto.dart';

// These lists are covered by the release register. Never derive an approval
// from downloaded bytes. A withdrawal takes precedence over any previous pin.
const approvedDigests = <String, String>{};
const withdrawnDigests = <String>{};

bool matchesReview(
  String id,
  List<int> bytes, {
  Map<String, String> manifest = approvedDigests,
  Set<String> withdrawn = withdrawnDigests,
}) {
  final expected = manifest[id];
  return expected != null &&
      !withdrawn.contains(expected) &&
      sha256.convert(bytes).toString() == expected;
}

bool resourceAvailable(String id) {
  final pin = approvedDigests[id];
  return pin != null &&
      RegExp(r'^[a-f0-9]{64}$').hasMatch(pin) &&
      !withdrawnDigests.contains(pin);
}

void requireAvailable(String id) {
  if (!resourceAvailable(id)) {
    throw const FormatException('Resource pending review');
  }
}

void checkResource(String id, List<int> bytes) {
  requireAvailable(id);
  if (!matchesReview(id, bytes)) {
    throw const FormatException('Unexpected resource contents');
  }
}
