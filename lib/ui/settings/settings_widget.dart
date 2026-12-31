part of 'settings_page.dart';

void _openRequestHelp() {
  launchUrl(
    Uri.parse(
      'https://github.com/MtFloveU/autonitor/wiki/HTTP-Request-Implementation',
    ),
  );
}

class NumberRangeInputFormatter extends TextInputFormatter {
  final int min;
  final int max;

  NumberRangeInputFormatter({required this.min, required this.max});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue;
    }
    final int? value = int.tryParse(newValue.text);
    if (value == null) {
      return oldValue;
    }
    if (value < min || value > max) {
      return oldValue;
    }
    return newValue;
  }
}
