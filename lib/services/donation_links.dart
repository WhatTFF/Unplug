import 'package:flutter/cupertino.dart';

/// Every "support this app" surface reads from here.
///
/// Fill in a URL and that service appears in the Settings row, the wait
/// dialog and the one-week prompt. Leave it empty and the service is not
/// offered anywhere. With every entry empty nothing is shown at all, so a
/// build cut before the accounts exist cannot ship a button that goes nowhere.
///
/// Each value is a **full URL**, not a handle, so a custom link (or a page
/// listing several options) works without touching code:
///
/// ```dart
/// static const String kofi = 'https://ko-fi.com/yourname';
/// ```
///
/// Nothing here is payment processing. Unplug has no accounts, no billing and
/// no store dependency, and it must stay that way: these are ordinary links
/// handed to the browser, exactly like the Open Source and Contact rows in
/// Settings.
class DonationLinks {
  const DonationLinks._();

  // ─── Fill these in ──────────────────────────────────────────────────────
  // Empty string = that option is hidden entirely.

  /// https://ko-fi.com/<name>
  static const String kofi = 'https://ko-fi.com/whattff';

  /// https://buymeacoffee.com/<name>
  static const String buyMeACoffee = '';

  /// https://github.com/sponsors/<name>
  static const String githubSponsors = '';

  /// https://paypal.me/<name>
  static const String paypal = '';

  /// How long after the first run the one-time prompt appears.
  static const Duration promptAfter = Duration(days: 7);

  /// The options that are actually configured, in display order.
  static List<DonationOption> get options => buildDonationOptions(
        kofi: kofi,
        buyMeACoffee: buyMeACoffee,
        githubSponsors: githubSponsors,
        paypal: paypal,
      );

  /// True when at least one destination exists.
  static bool get isConfigured => options.isNotEmpty;

  /// Whether the one-time "you've used it a week" prompt is due.
  ///
  /// Split out from the widget so the timing rule is testable without a
  /// device clock. A missing [firstRunAt] means an install that predates this
  /// key; it is stamped on the first launch of this version, so existing users
  /// are asked a week after the upgrade rather than immediately.
  static bool promptIsDue({
    required DateTime? firstRunAt,
    required bool alreadyShown,
    required DateTime now,
    required bool configured,
  }) {
    if (!configured || alreadyShown) return false;
    if (firstRunAt == null) return false;
    return now.difference(firstRunAt) >= promptAfter;
  }
}

/// One donation destination, rendered as a row.
class DonationOption {
  final String id;
  final String label;
  final String detail;
  final String url;

  const DonationOption({
    required this.id,
    required this.label,
    required this.detail,
    required this.url,
  });
}

/// Pure builder behind [DonationLinks.options].
///
/// Kept separate from the constants so a test can supply URLs without editing
/// the file. Entries that are empty, or that are not a well-formed http(s)
/// URL, are dropped rather than rendered as a dead row.
List<DonationOption> buildDonationOptions({
  String kofi = '',
  String buyMeACoffee = '',
  String githubSponsors = '',
  String paypal = '',
}) {
  final options = <DonationOption>[];

  void add(String id, String label, String detail, String rawUrl) {
    final url = rawUrl.trim();
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return;
    if (!uri.isScheme('http') && !uri.isScheme('https')) return;
    options.add(DonationOption(id: id, label: label, detail: detail, url: url));
  }

  add('kofi', 'Ko-fi', 'One-off tip, no account needed', kofi);
  add('bmc', 'Buy Me a Coffee', 'One-off tip, no account needed', buyMeACoffee);
  add('sponsors', 'GitHub Sponsors', 'Monthly or one-off, through GitHub',
      githubSponsors);
  add('paypal', 'PayPal', 'Send any amount directly', paypal);

  return options;
}

/// Icon and tint for a row, by service id. Unknown ids get a plain heart.
({IconData icon, Color color}) donationIcon(String id) => switch (id) {
      'kofi' => (icon: CupertinoIcons.heart_fill, color: const Color(0xFFFF5E5B)),
      'bmc' => (icon: CupertinoIcons.gift_fill, color: const Color(0xFFFF9F0A)),
      'sponsors' => (icon: CupertinoIcons.star_fill, color: const Color(0xFFBF5AF2)),
      'paypal' => (icon: CupertinoIcons.creditcard_fill, color: const Color(0xFF0A84FF)),
      _ => (icon: CupertinoIcons.heart_fill, color: const Color(0xFF0A84FF)),
    };
