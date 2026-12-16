final RegExp _namePattern = RegExp(r"^[A-Za-z][A-Za-z .'-]*[A-Za-z]$");
final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
final RegExp _phonePattern = RegExp(r'^(03[0-9]{9}|\+923[0-9]{9})$');
final RegExp _upper = RegExp(r'[A-Z]');
final RegExp _lower = RegExp(r'[a-z]');
final RegExp _digit = RegExp(r'[0-9]');
final RegExp _special = RegExp(r'[^A-Za-z0-9]');

String? validateFullName(String? value) {
  final name = (value ?? '').trim();
  if (name.isEmpty) return 'Enter your full name.';
  if (name.length < 2 || name.length > 50) return 'Name must be 2-50 characters.';
  if (!_namePattern.hasMatch(name)) return "Use letters, spaces, apostrophe, dot or hyphen only.";
  return null;
}

String? validateEmail(String? value) {
  final email = (value ?? '').trim().toLowerCase();
  if (email.isEmpty) return 'Enter your email address.';
  if (email.length > 254) return 'Email is too long.';
  if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address.';
  return null;
}

String? validatePassword(String? value) {
  final password = value ?? '';
  if (password.isEmpty) return 'Enter a password.';
  if (password.length < 8) return 'Use at least 8 characters.';
  if (!_upper.hasMatch(password) || !_lower.hasMatch(password) || !_digit.hasMatch(password) || !_special.hasMatch(password)) {
    return 'Add an upper case letter, a lower case letter, a number and a special character.';
  }
  return null;
}

String? validateConfirmPassword(String? value, String password) {
  if ((value ?? '').isEmpty) return 'Repeat your password.';
  if (value != password) return 'Passwords do not match.';
  return null;
}

String? validatePhone(String? value) {
  final phone = (value ?? '').trim();
  if (phone.isEmpty) return null;
  if (!_phonePattern.hasMatch(phone)) return 'Use 03XXXXXXXXX or +923XXXXXXXXX.';
  return null;
}

String normalizePhone(String? value) {
  final phone = (value ?? '').trim();
  if (phone.isEmpty) return '';
  if (phone.startsWith('03')) return '+92${phone.substring(1)}';
  return phone;
}

int passwordStrength(String value) {
  var score = 0;
  if (value.length >= 8) score++;
  if (_upper.hasMatch(value) && _lower.hasMatch(value)) score++;
  if (_digit.hasMatch(value)) score++;
  if (_special.hasMatch(value)) score++;
  if (value.length >= 12) score++;
  return score.clamp(0, 4);
}

String? validateListingTitle(String? value) {
  final title = (value ?? '').trim();
  if (title.length < 10) return 'Title needs at least 10 characters.';
  if (title.length > 100) return 'Title must be 100 characters or fewer.';
  return null;
}

String? validateDescription(String? value) {
  final text = (value ?? '').trim();
  if (text.length < 40) return 'Description needs at least 40 characters.';
  if (text.length > 2000) return 'Description must be 2000 characters or fewer.';
  return null;
}

String? validatePrice(String? value) {
  final price = double.tryParse((value ?? '').trim());
  if (price == null) return 'Enter the monthly rent.';
  if (price <= 0) return 'Rent must be more than 0.';
  if (price > 1000000) return 'Rent must be 1,000,000 or less.';
  return null;
}

String? validateArea(String? value) {
  final area = double.tryParse((value ?? '').trim());
  if (area == null) return 'Enter the area in square feet.';
  if (area < 50) return 'Area must be at least 50 sqft.';
  if (area > 20000) return 'Area must be 20,000 sqft or less.';
  return null;
}

String? validateImages(int count) {
  if (count < 3) return 'Add at least 3 photos.';
  if (count > 10) return 'Use 10 photos or fewer.';
  return null;
}

String? validateDistance(String? value) {
  final distance = double.tryParse((value ?? '').trim());
  if (distance == null) return 'Enter the distance from campus.';
  if (distance < 0) return 'Distance cannot be negative.';
  if (distance > 100) return 'Distance looks too large.';
  return null;
}
