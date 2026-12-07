/// Picks a populated sign-in contact for display without treating a phone as email.
String? firstAvailableContact(Iterable<dynamic> values) {
  for (final value in values) {
    final contact = value?.toString().trim();
    if (contact != null && contact.isNotEmpty) return contact;
  }
  return null;
}
