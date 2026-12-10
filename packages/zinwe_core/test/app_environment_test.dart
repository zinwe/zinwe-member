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
    expect(
      prod.webPage('https://example.com/x').toString(),
      'https://example.com/x',
    );
  });
}
