import 'package:flutter_test/flutter_test.dart';
import 'package:zinwe_core/zinwe_core.dart';

void main() {
  AppEnvironment resolve(String? flavor, {String? override}) =>
      AppEnvironment.resolve(
        kind: AppKind.member,
        flavorName: flavor,
        appVersion: '1.7.0',
        buildNumber: '42',
        apiBaseUrlOverride: override,
      );

  test('dev and prod point at their backends', () {
    expect(
      resolve('dev').apiBaseUrl.toString(),
      'https://dev.backend.zinwe.io',
    );
    expect(
      resolve('prod').apiBaseUrl.toString(),
      'https://prod.backend.zinwe.io',
    );
  });

  test('a missing or unknown flavour is dev, never prod', () {
    expect(resolve(null).flavor, Flavor.dev);
    expect(resolve('staging').flavor, Flavor.dev);
  });

  test('the local backend override works in dev only', () {
    const local = 'http://10.0.2.2:8000';
    expect(resolve('dev', override: local).apiBaseUrl.toString(), local);
    expect(
      resolve('prod', override: local).apiBaseUrl.toString(),
      'https://prod.backend.zinwe.io',
    );
  });

  test('names and identity follow the app and flavour', () {
    expect(resolve('dev').displayName, 'Zinwe Dev');
    expect(resolve('prod').displayName, 'Zinwe');
    expect(resolve('prod').identity.headerValue, 'zinwe/1.7.0 (android; 42)');

    final business = AppEnvironment.resolve(
      kind: AppKind.business,
      flavorName: 'dev',
      appVersion: '1.0.0',
      buildNumber: '3',
    );
    expect(business.displayName, 'Zinwe Business Dev');
    expect(business.identity.app, 'zinwe_business');
  });

  test('web pages resolve against the flavour website', () {
    final dev = AppEnvironment.resolve(
      kind: AppKind.member,
      flavorName: 'dev',
      appVersion: '1',
      buildNumber: '1',
    );
    final prod = AppEnvironment.resolve(
      kind: AppKind.member,
      flavorName: 'prod',
      appVersion: '1',
      buildNumber: '1',
    );
    expect(
      dev.webPage('/legal/member-notice').toString(),
      'https://dev.frontend.zinwe.io/legal/member-notice',
    );
    expect(
      prod.webPage('/legal/member-notice').toString(),
      'https://zinwe.io/legal/member-notice',
    );
    // Another host is never opened (review a1a #13): the website instead.
    expect(
      prod.webPage('https://example.com/x').toString(),
      'https://zinwe.io/',
    );
  });

  // Review a1a #13: links from the server open only when safe.
  test('webPage keeps paths and https pages on the website; anything else '
      'opens the fallback', () {
    final dev = AppEnvironment.resolve(
      kind: AppKind.member,
      flavorName: 'dev',
      appVersion: '1',
      buildNumber: '1',
    );
    const notice = '/legal/member-notice';
    String page(String p) => dev.webPage(p, fallback: notice).toString();
    expect(
      page('/legal/member-notice'),
      'https://dev.frontend.zinwe.io$notice',
    );
    expect(
      page('https://dev.frontend.zinwe.io/legal/v2'),
      'https://dev.frontend.zinwe.io/legal/v2',
    );
    for (final bad in [
      'https://evil.example/legal',
      'http://dev.frontend.zinwe.io/legal',
      '//evil.example/legal',
      'intent://x#Intent;end',
      'javascript:alert(1)',
      'https://dev.frontend.zinwe.io:8443/legal',
      'http://[::1',
      '',
    ]) {
      expect(page(bad), 'https://dev.frontend.zinwe.io$notice', reason: bad);
    }
  });

  test('safeStoreUrl allows only https Google Play links', () {
    final fallback = Uri.parse(
      'https://play.google.com/store/apps/details?id=io.zinwe.app',
    );
    Uri store(String? raw) => safeStoreUrl(raw, fallback: fallback);
    expect(
      store('https://play.google.com/store/apps/details?id=io.zinwe.app&x=1')
          .queryParameters['x'],
      '1',
    );
    for (final bad in [
      null,
      '',
      '  ',
      'http://play.google.com/store/apps/details?id=io.zinwe.app',
      'https://evil.example/store',
      'market://details?id=io.zinwe.app',
      'https://play.google.com.evil.example/x',
      'http://[::1',
      '::not a url::',
    ]) {
      expect(store(bad), fallback, reason: '$bad');
    }
  });

  // Review a1a #2: the sign-in screen's line after the server signed out.
  test('sign-out reasons in plain words; the server detail wins', () {
    expect(const SessionSignedOut().message, isNull);
    expect(
      const SessionSignedOut(reason: 'app_access_off').message,
      startsWith('Your company has turned the Zinwe app off'),
    );
    expect(
      const SessionSignedOut(reason: 'member_inactive').message,
      'Your account is turned off. Ask your owner.',
    );
    expect(
      const SessionSignedOut(reason: 'session_revoked').message,
      startsWith('You were signed out of this phone'),
    );
    expect(
      const SessionSignedOut(reason: 'session_expired').message,
      contains('60 days'),
    );
    expect(
      const SessionSignedOut(reason: 'new_code').message,
      'You were signed out. Sign in again.',
    );
    expect(
      const SessionSignedOut(
        reason: 'app_access_off',
        detail: 'Asha turned the app off for you.',
      ).message,
      'Asha turned the app off for you.',
    );
  });
}
