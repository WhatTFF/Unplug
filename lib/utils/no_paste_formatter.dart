import 'package:flutter/services.dart';

/// Blocks paste operations in TextFields.
/// Only single-character changes (actual typing) or deletions are allowed.
/// This ensures users must type the verification message manually.
class NoPasteFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final addedChars = newValue.text.length - oldValue.text.length;
    // Allow deletions (addedChars <= 0) and single-key presses (addedChars == 1).
    // Also allow single-word IME/swipe/autocorrect insertions without spaces or
    // newlines, while rejecting multi-word or newline pastes.
    if (addedChars > 1) {
      final inserted = newValue.text.substring(
        oldValue.selection.baseOffset.clamp(0, newValue.text.length),
        newValue.selection.extentOffset.clamp(0, newValue.text.length),
      );
      if (addedChars > 20 || inserted.contains(' ') || inserted.contains('\n')) {
        return oldValue;
      }
    }
    return newValue;
  }
}
