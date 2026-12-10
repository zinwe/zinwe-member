import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_core/zinwe_core.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../platform/outside.dart';
import 'brand_header.dart';

/// MB2 sign-in, from the OK'd boards Main-email, Main-code,
/// Main-wrongCode and Main-choose (Gate P, L58).
class SignInScreen extends ConsumerWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(memberSignInProvider);
    final environment = ref.watch(appEnvironmentProvider);
    final step = switch (flow.step) {
      SignInStep.email => const _EmailStep(),
      SignInStep.code => const _CodeStep(),
      SignInStep.choose => const _ChooseStep(),
    };
    return PopScope(
      canPop: flow.step == SignInStep.email,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(memberSignInProvider.notifier).changeEmail();
      },
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: ZinweSpacing.x6,
                vertical: ZinweSpacing.x8,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - ZinweSpacing.x8 * 2,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BrandHeader(),
                    const SizedBox(height: ZinweSpacing.x8),
                    step,
                    if (environment.isDev) ...[
                      const SizedBox(height: ZinweSpacing.x6),
                      Text(
                        '${environment.displayName} · '
                        '${environment.apiBaseUrl.host}',
                        style: ZinweType.small,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmailStep extends ConsumerStatefulWidget {
  const _EmailStep();

  @override
  ConsumerState<_EmailStep> createState() => _EmailStepState();
}

class _EmailStepState extends ConsumerState<_EmailStep> {
  late final TextEditingController _email = TextEditingController(
    text: ref.read(memberSignInProvider).email,
  );

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _send() =>
      unawaited(ref.read(memberSignInProvider.notifier).sendCode(_email.text));

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(memberSignInProvider);
    final links = ref.read(linkOpenerProvider);
    final env = ref.read(appEnvironmentProvider);
    // Why the server ended the last session (core §3.13: show its code).
    final session = ref.watch(sessionControllerProvider).value;
    final ended = session is SessionSignedOut ? session.message : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ended != null) ...[
          _SignedOutNotice(message: ended),
          const SizedBox(height: ZinweSpacing.x6),
        ],
        const Text('Sign in with your work email', style: ZinweType.phoneTitle),
        const SizedBox(height: ZinweSpacing.x2),
        const Text(
          "We'll email you a 6-digit code. No password to remember.",
          style: ZinweType.body,
        ),
        const SizedBox(height: ZinweSpacing.x6),
        AutofillGroup(
          child: ZinweTextField(
            label: 'Work email',
            hint: 'name@company.com',
            controller: _email,
            errorText: flow.error,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            enabled: !flow.busy,
            onSubmitted: (_) => _send(),
          ),
        ),
        const SizedBox(height: ZinweSpacing.x4),
        ZinwePrimaryButton(
          label: 'Send code',
          loading: flow.busy,
          onPressed: _send,
        ),
        const SizedBox(height: ZinweSpacing.x4),
        const Text(
          'You stay signed in on this phone. You can sign out of every phone '
          'from Profile.',
          style: ZinweType.small,
        ),
        const SizedBox(height: ZinweSpacing.x10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(ZinweSpacing.x4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Own or manage the company?',
                        style: ZinweType.label.copyWith(fontSize: 14),
                      ),
                      const Text(
                        'Use Zinwe Business. It is a separate app.',
                        style: ZinweType.small,
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => unawaited(links.open(businessAppStoreUrl)),
                  child: const Text('See both'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: ZinweSpacing.x4),
        Center(
          child: TextButton(
            onPressed: () =>
                unawaited(links.open(env.webPage('/legal/member-notice'))),
            child: const Text(
              'By signing in you accept the Zinwe member notice.',
              style: ZinweType.small,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ],
    );
  }
}

/// One line saying why this phone was signed out (app access off, removed
/// from the team, signed out from another phone, not used for 60 days).
class _SignedOutNotice extends StatelessWidget {
  const _SignedOutNotice({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: ZinweColors.accentTint,
        borderRadius: BorderRadius.circular(ZinweRadii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZinweSpacing.x3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.info_outline, size: 20, color: ZinweColors.warn),
            const SizedBox(width: ZinweSpacing.x2),
            Expanded(child: Text(message, style: ZinweType.body)),
          ],
        ),
      ),
    ),
  );
}

class _CodeStep extends ConsumerStatefulWidget {
  const _CodeStep();

  @override
  ConsumerState<_CodeStep> createState() => _CodeStepState();
}

class _CodeStepState extends ConsumerState<_CodeStep> {
  final TextEditingController _code = TextEditingController();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Redraw the "Send a new code in 0:48" countdown.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _verify() =>
      unawaited(ref.read(memberSignInProvider.notifier).verify(_code.text));

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(memberSignInProvider);
    final now = ref.read(clockProvider)();
    final resendAt = flow.resendAt;
    final wait = resendAt == null ? Duration.zero : resendAt.difference(now);
    final notifier = ref.read(memberSignInProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Enter the 6-digit code', style: ZinweType.phoneTitle),
        const SizedBox(height: ZinweSpacing.x2),
        Text.rich(
          TextSpan(
            style: ZinweType.body,
            children: [
              const TextSpan(text: 'Sent to '),
              TextSpan(
                text: flow.email,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: ZinweColors.ink,
                ),
              ),
              const TextSpan(text: '. Check your inbox and spam.'),
            ],
          ),
        ),
        const SizedBox(height: ZinweSpacing.x6),
        ZinweCodeField(
          controller: _code,
          enabled: !flow.busy,
          errorText: flow.error,
          onCompleted: (_) => _verify(),
        ),
        const SizedBox(height: ZinweSpacing.x4),
        ZinwePrimaryButton(
          label: 'Sign in',
          loading: flow.busy,
          onPressed: _verify,
        ),
        const SizedBox(height: ZinweSpacing.x4),
        Row(
          children: [
            OutlinedButton(
              onPressed: flow.busy ? null : notifier.changeEmail,
              child: const Text('Change email'),
            ),
            const Spacer(),
            if (wait > Duration.zero)
              Text('Send a new code in ${_mmss(wait)}', style: ZinweType.small)
            else
              TextButton(
                onPressed: flow.busy
                    ? null
                    : () {
                        _code.clear();
                        unawaited(notifier.resend());
                      },
                child: const Text('Send a new code'),
              ),
          ],
        ),
        const SizedBox(height: ZinweSpacing.x10),
        const Text(
          'No email? Ask your owner to check the address on your team card.',
          style: ZinweType.small,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  static String _mmss(Duration d) {
    final s = d.inSeconds + (d.inMilliseconds % 1000 > 0 ? 1 : 0);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }
}

class _ChooseStep extends ConsumerWidget {
  const _ChooseStep();

  static const _counts = ['no', 'one', 'two', 'three', 'four', 'five'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final flow = ref.watch(memberSignInProvider);
    final notifier = ref.read(memberSignInProvider.notifier);
    final n = flow.choices.length;
    final count = n < _counts.length ? _counts[n] : '$n';
    final rows = <Widget>[];
    for (final (i, choice) in flow.choices.indexed) {
      if (i > 0) rows.add(const Divider(indent: 16, endIndent: 16));
      rows.add(_choiceRow(choice, flow.busy, notifier));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Which team?', style: ZinweType.phoneTitle),
        const SizedBox(height: ZinweSpacing.x2),
        Text(
          '${flow.email} is on $count teams. Pick the one to open on this '
          'phone.',
          style: ZinweType.body,
        ),
        const SizedBox(height: ZinweSpacing.x6),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: rows),
        ),
        if (flow.error != null) ...[
          const SizedBox(height: ZinweSpacing.x3),
          Text(
            flow.error!,
            style: ZinweType.small.copyWith(color: ZinweColors.danger),
          ),
        ],
        const SizedBox(height: ZinweSpacing.x4),
        const Text(
          'To change team later, sign out and sign in again.',
          style: ZinweType.small,
        ),
        const SizedBox(height: ZinweSpacing.x4),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: flow.busy ? null : notifier.changeEmail,
            child: const Text('Use another email'),
          ),
        ),
      ],
    );
  }

  Widget _choiceRow(CompanyChoice c, bool busy, MemberSignIn notifier) {
    final owner = c.ownerFirstName;
    return ZinweChoiceRow(
      card: false,
      title: c.companyName,
      subtitle: owner == null || owner.isEmpty ? null : "$owner's team",
      onTap: busy ? null : () => unawaited(notifier.pick(c.memberId)),
    );
  }
}
