import 'package:flutter_test/flutter_test.dart';
import 'package:mangayomi_core/models/settings.dart';
import 'package:mangayomi_core/services/sync/sync_change_collector.dart';
import 'package:mangayomi_sync/mangayomi_sync.dart';

void main() {
  Map<String, dynamic> manga(int clientId, String name, String link) => {
    'clientId': clientId,
    'source': 'Demo',
    'link': link,
    'itemType': 'MANGA',
    'name': name,
    'description': 'd' * 12000,
    'updatedAt': 10,
  };

  ChangedRows rows(List<Map<String, dynamic>> manga) => ChangedRows.fromRows(
    categories: const [],
    manga: manga,
    chapters: const [],
    tracks: const [],
    histories: const [],
    updates: const [],
    deleted: null,
    settings: null,
    deletionActionsToClear: const [],
  );

  test('a row too long to send is left out, and the rest still goes', () {
    final changed = rows([
      manga(1, 'Fits', '/fits'),
      manga(2, 'Too long', 'x' * 70000),
    ]);

    expect([for (final m in changed.manga) m['clientId']], [1]);
    expect(changed.unsent.single.toString(), '"Too long" (link)');

    // What is sent passes the other end's checks: it is not refused whole.
    for (final chunk in changed.chunked(5000)) {
      expect(
        () => validateSyncRequest({'since': 0, ...chunk}),
        returnsNormally,
      );
    }
  });

  test('a long description is shortened, not a reason to leave out', () {
    final changed = rows([manga(1, 'Fits', '/fits')]);
    expect(changed.unsent, isEmpty);
    expect((changed.manga.single['description'] as String).length, 10000);
  });

  test('a pulled settings blob keeps this device\'s local settings', () {
    final current = Settings()
      ..externalBrowser = 'firefox.desktop'
      ..downloadLocation = '/home/me/Downloads'
      ..autoBackupLocation = '/home/me/Backups'
      ..cfProxyUrl = 'http://localhost:8191/v1'
      ..ttsVoice = 'local-voice'
      ..hwdecMode = 'vaapi'
      ..onboardingCompleted = true;
    final incoming = Settings()
      ..externalBrowser = 'chrome.desktop'
      ..downloadLocation = '/other/Downloads'
      ..autoBackupLocation = '/other/Backups'
      ..cfProxyUrl = 'http://elsewhere/v1'
      ..ttsVoice = 'other-voice'
      ..hwdecMode = 'mediacodec'
      ..onboardingCompleted = false
      ..themeIsDark = true;

    final preserved = preserveDeviceLocalSettings(incoming, current);

    expect(preserved.externalBrowser, 'firefox.desktop');
    expect(preserved.downloadLocation, '/home/me/Downloads');
    expect(preserved.autoBackupLocation, '/home/me/Backups');
    expect(preserved.cfProxyUrl, 'http://localhost:8191/v1');
    expect(preserved.ttsVoice, 'local-voice');
    expect(preserved.hwdecMode, 'vaapi');
    expect(preserved.onboardingCompleted, isTrue);
    expect(preserved.themeIsDark, isTrue);
  });
}
