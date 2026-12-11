import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/env.dart';
import 'errors.dart';
import 'kural_theme.dart';

Future<T?> showSheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
            child: child,
          ),
        ),
      ),
    );

Future<void> showInfo(BuildContext context, String title, String body) =>
    showSheet<void>(
      context,
      Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            SectionTitle(title),
            const SizedBox(height: 12),
            Text(
              body,
              style: const TextStyle(color: KuralColors.muted, height: 1.5),
            ),
            const SizedBox(height: 22),
            FilledButton(
              style: primaryButtonStyle(),
              onPressed: () => Navigator.pop(context),
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    );

Future<void> showError(BuildContext context, Object error) {
  debugPrint('$error');
  return showInfo(context, 'That did not work', friendlyError(error));
}

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// True only when the reader chose [action].
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  String cancel = 'Cancel',
}) async {
  final chosen = await showSheet<bool>(
    context,
    Builder(
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SectionTitle(title),
          const SizedBox(height: 12),
          Text(
            body,
            style: const TextStyle(color: KuralColors.muted, height: 1.5),
          ),
          const SizedBox(height: 22),
          FilledButton(
            style: primaryButtonStyle(),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(cancel),
          ),
        ],
      ),
    ),
  );
  return chosen ?? false;
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
  );
}

class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.icon,
    required this.text,
    this.action,
  });
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: KuralColors.accent),
          const SizedBox(height: 14),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: KuralColors.muted, height: 1.5),
          ),
          if (action != null) ...[const SizedBox(height: 18), action!],
        ],
      ),
    ),
  );
}

Future<void> openLink(String url) async {
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}

/// Shows nothing until the store listing URLs are configured in env.json.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      if (Env.termsUrl.isNotEmpty)
        TextButton(
          onPressed: () => openLink(Env.termsUrl),
          child: const Text('Terms of use'),
        ),
      if (Env.privacyUrl.isNotEmpty)
        TextButton(
          onPressed: () => openLink(Env.privacyUrl),
          child: const Text('Privacy policy'),
        ),
    ],
  );
}
