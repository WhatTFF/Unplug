class MessageVerification {
  static final MessageVerification _instance = MessageVerification._internal();
  factory MessageVerification() => _instance;
  MessageVerification._internal();

  final String _hardcodedMessage = "I am aware that my screen time limit has been reached. I am choosing to continue using this app consciously and intentionally. I type this message to prove I am making a deliberate decision rather than mindlessly scrolling. Time is truly valuable and I must use it wisely every day.";

  /// Exactly 25 words, so base (50) + this = the 1.5x target of 75 words.
  final String _extra25 =
      "This extra confirmation slows down an impulsive decision and gives me a moment to reconsider whether disabling my protection is really what I want today.";

  /// Returns the hardcoded message (exactly 50 words)
  String generateMessage() {
    return _hardcodedMessage;
  }

  /// Message for an accessibility unlock challenge after its multiplier.
  ///
  /// Only the four multiplier targets are used: 75, 100, 150 and 250 words.
  /// Longer multipliers repeat the same 50-word message, so the required text
  /// is predictable and every target is an exact whole-word count.
  String generateMessageForWordCount(int wordCount) {
    if (wordCount == 75) return '$_hardcodedMessage $_extra25';
    if (wordCount > 50 && wordCount % 50 == 0) {
      return List.filled(wordCount ~/ 50, _hardcodedMessage).join(' ');
    }
    return _hardcodedMessage;
  }

  /// Verifies exact match (case-sensitive)
  bool verifyMessage(String userInput) {
    // Check if the user input exactly matches the hardcoded message
    // It's case-sensitive and must perfectly match to prevent simple bypasses.
    return userInput.trim() == _hardcodedMessage.trim();
  }

  bool verifyMessageForWordCount(String userInput, int wordCount) {
    return userInput.trim() ==
        generateMessageForWordCount(wordCount).trim();
  }
}
