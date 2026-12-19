import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;

/// Available without a browser, connectivity or an account.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const sections = [
    (
      'Your records',
      'Baraka saves reading progress, prayer settings, reminders, bookmarks, '
          'highlights, notes, streak history, journal entries and charity records '
          'on this device. There is no '
          'Baraka account or automatic cloud sync. Android encrypts selected records '
          'including journal entries, notes, streak history, Islamic Library '
          'records, saved location and charity amounts. '
          'Reading progress, reminder text and downloaded media can remain in '
          'app storage without separate encryption.',
    ),
    (
      'Prayer times and Qibla',
      'Choose a city or allow location while using the app. Prayer settings '
          'can save the last location on this phone. The compass can use a temporary '
          'location. Baraka calculates prayer times and direction on the device. '
          'The optional camera shows a live direction overlay. Baraka does not '
          'record or upload that preview.',
    ),
    (
      'Study, audio and speech',
      'When available, online study and recitation features request content '
          'from QuranEnc, Quran.com, jsDelivr, GitHub and EveryAyah. Islamic '
          'Library downloads come from GitHub. The provider can see '
          'your IP address and the edition or passage requested. Typed search runs '
          'locally. Voice search opens your device’s speech service, which may send '
          'audio to its provider even when offline recognition is preferred.',
    ),
    (
      'Notifications and device access',
      'Enabled reminders use Android notifications and alarms. Widgets and '
          'lock-screen notifications may show worship activity. Change visibility '
          'or revoke permissions in Android settings. The optional journal lock '
          'uses your phone’s authentication prompt. Baraka does not receive '
          'fingerprints or face data.',
    ),
    (
      'Backups and sharing',
      'Reading backups can contain private notes, names and charity records. '
          'Keep password protection on and store your password separately. Anyone with '
          'an unprotected backup can read it. Your chosen file provider may sync '
          'documents online. Shared cards, copied text, external links and speech '
          'requests are handled by the apps you choose.',
    ),
    (
      'Removing your data',
      'Delete individual entries or downloads in the app. Optional local backup '
          'keeps up to three recent snapshots under Reading backup. Clearing app '
          'storage or uninstalling removes local records and snapshots. Save an '
          'encrypted export first if you want to keep them. Delete exported copies '
          'separately in the folders or cloud services where you saved them.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy and data')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 650),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (appFlavor == 'qa')
                    const Card(
                      child: ListTile(
                        leading: Icon(Icons.science_outlined),
                        title: Text('Baraka Test'),
                        subtitle: Text(
                          'Use sample data. Content review is pending.',
                        ),
                      ),
                    ),
                  for (final (heading, body) in sections) ...[
                    const SizedBox(height: 18),
                    Text(heading, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(body, style: theme.textTheme.bodyLarge),
                  ],
                  const Divider(height: 32),
                  TextButton.icon(
                    icon: const Icon(Icons.description_outlined),
                    onPressed: () => showLicensePage(
                      context: context,
                      applicationName: 'Baraka',
                    ),
                    label: const Text('Open-source licenses'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
