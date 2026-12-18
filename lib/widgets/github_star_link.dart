import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Repository URL used by the star prompt.
const String unplugGithubUrl = 'https://github.com/WhatTFF/Unplug';

/// Shown under every donate button and popup: a free way to help is a star.
const String githubStarPrompt = 'or ⭐ Unplug on GitHub 🙏';

class GithubStarLink extends StatelessWidget {
  final Color? color;
  final EdgeInsets padding;

  const GithubStarLink({
    Key? key,
    this.color,
    this.padding = const EdgeInsets.symmetric(vertical: 6),
  }) : super(key: key);

  Future<void> _open() async {
    final uri = Uri.parse(unplugGithubUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: githubStarPrompt,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _open,
        child: Padding(
          padding: padding,
          child: Text(
            githubStarPrompt,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: color ?? CupertinoColors.activeBlue,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
