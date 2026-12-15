class GuestName {
  static final RegExp _lettersAndSpaces = RegExp(r'^[\p{L}\p{M} ]+$', unicode: true);

  static String? error(String value) {
    final name = value.trim();
    if (name.length < 2) return 'Please enter at least 2 characters.';
    if (name.length > 30) return 'Please enter no more than 30 characters.';
    if (!_lettersAndSpaces.hasMatch(name)) {
      return 'Use letters and spaces only.';
    }
    return null;
  }
}
