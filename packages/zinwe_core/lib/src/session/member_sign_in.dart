import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinwe_api/zinwe_api.dart';

import '../device/device_identity.dart';
import '../providers.dart';
import 'consent_gate.dart';
import 'session_controller.dart';

/// Local time now. Swapped in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

enum SignInStep { email, code, choose }

/// Where the member is in sign-in (MB2: email → code → which team →
/// notice). Tokens never live here.
@immutable
final class SignInFlow {
  const SignInFlow({
    this.step = SignInStep.email,
    this.email = '',
    this.busy = false,
    this.error,
    this.wrongCode = false,
    this.resendAt,
    this.choices = const [],
    this.pickToken,
  });

  final SignInStep step;
  final String email;
  final bool busy;

  /// Plain-English message for the current step, or null.
  final String? error;

  /// The last code was wrong or expired (the board's red line with a
  /// "Send a new code" link).
  final bool wrongCode;

  /// When "Send a new code" may be used again.
  final DateTime? resendAt;
  final List<CompanyChoice> choices;
  final String? pickToken;

  SignInFlow copyWith({
    SignInStep? step,
    String? email,
    bool? busy,
    String? error,
    bool clearError = false,
    bool? wrongCode,
    DateTime? resendAt,
    List<CompanyChoice>? choices,
    String? pickToken,
  }) => SignInFlow(
    step: step ?? this.step,
    email: email ?? this.email,
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
    wrongCode: wrongCode ?? this.wrongCode,
    resendAt: resendAt ?? this.resendAt,
    choices: choices ?? this.choices,
    pickToken: pickToken ?? this.pickToken,
  );
}

/// Shown when something on the phone itself failed (secure storage), not
/// the server.
const String phoneTroubleMessage =
    'Something went wrong on this phone. Try again.';

/// Default wait before "Send a new code" when the server names none.
const Duration resendWait = Duration(seconds: 60);

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

final memberSignInProvider = NotifierProvider<MemberSignIn, SignInFlow>(
  MemberSignIn.new,
);

/// The member sign-in steps over `MemberAuthApi` (core §4.1).
class MemberSignIn extends Notifier<SignInFlow> {
  @override
  SignInFlow build() => const SignInFlow();

  DateTime _now() => ref.read(clockProvider)();

  /// Step 1. Same answer for any email (the server never says whether it
  /// belongs to a member).
  Future<void> sendCode(String rawEmail) async {
    final email = rawEmail.trim();
    if (!_emailPattern.hasMatch(email)) {
      state = state.copyWith(
        email: email,
        error: 'Enter your work email, like name@company.com',
      );
      return;
    }
    if (state.busy) return;
    state = state.copyWith(email: email, busy: true, clearError: true);
    try {
      final answer = await ref.read(memberAuthApiProvider).requestCode(email);
      if (!ref.mounted) return;
      state = SignInFlow(
        step: SignInStep.code,
        email: email,
        resendAt: _now().add(
          answer.retryAfter == null
              ? resendWait
              : Duration(seconds: answer.retryAfter!),
        ),
      );
    } on ApiError catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(busy: false, error: _message(e));
    }
  }

  /// "Send a new code" on the code step.
  Future<void> resend() async {
    final at = state.resendAt;
    if (state.busy || (at != null && _now().isBefore(at))) return;
    state = state.copyWith(busy: true, clearError: true, wrongCode: false);
    try {
      final answer = await ref
          .read(memberAuthApiProvider)
          .requestCode(state.email);
      if (!ref.mounted) return;
      state = state.copyWith(
        busy: false,
        resendAt: _now().add(
          answer.retryAfter == null
              ? resendWait
              : Duration(seconds: answer.retryAfter!),
        ),
      );
    } on ApiError catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(busy: false, error: _message(e));
    }
  }

  /// Step 2.
  Future<void> verify(String rawCode) async {
    final code = rawCode.trim();
    if (code.length != 6) {
      state = state.copyWith(error: 'Enter the 6-digit code from the email.');
      return;
    }
    if (state.busy) return;
    state = state.copyWith(busy: true, clearError: true, wrongCode: false);
    try {
      final client = await ref.read(clientInfoProvider.future);
      final answer = await ref
          .read(memberAuthApiProvider)
          .verify(email: state.email, code: code, client: client);
      if (!ref.mounted) return;
      switch (answer) {
        case VerifySignedIn(:final signedIn):
          await _finish(signedIn);
        case VerifyChooseCompany(:final choose, :final pickToken):
          state = state.copyWith(
            step: SignInStep.choose,
            busy: false,
            choices: choose,
            pickToken: pickToken,
          );
      }
    } on ApiError catch (e) {
      if (!ref.mounted) return;
      if (e.code == 'invalid_code') {
        state = state.copyWith(
          busy: false,
          wrongCode: true,
          error:
              'That code is not right or has run out. Try again or send a '
              'new one.',
        );
      } else {
        state = state.copyWith(busy: false, error: _message(e));
      }
    } on Object {
      _phoneTrouble();
    }
  }

  /// Step 2b: the team to open on this phone.
  Future<void> pick(int memberId) async {
    final token = state.pickToken;
    if (state.busy || token == null) return;
    state = state.copyWith(busy: true, clearError: true);
    try {
      final client = await ref.read(clientInfoProvider.future);
      final signedIn = await ref
          .read(memberAuthApiProvider)
          .select(pickToken: token, memberId: memberId, client: client);
      if (!ref.mounted) return;
      await _finish(signedIn);
    } on ApiError catch (e) {
      if (!ref.mounted) return;
      if (e.code == 'pick_expired') {
        state = SignInFlow(
          email: state.email,
          error:
              'That took too long. Enter your email again to get a new '
              'code.',
        );
      } else {
        state = state.copyWith(busy: false, error: _message(e));
      }
    } on Object {
      _phoneTrouble();
    }
  }

  /// Secure storage failed (reading device details / the install id, or
  /// saving the token): never leave the step spinning. The device details
  /// are read again on the next try.
  void _phoneTrouble() {
    if (!ref.mounted) return;
    ref.invalidate(clientInfoProvider);
    state = state.copyWith(busy: false, error: phoneTroubleMessage);
  }

  /// "Change email" / "Use another email": back to step 1.
  void changeEmail() => state = SignInFlow(email: state.email);

  Future<void> _finish(SignedIn signedIn) async {
    // The notice step first, so the router never flashes the home screen.
    ref.read(consentGateProvider.notifier).fromSignIn(signedIn.consent);
    await ref.read(sessionControllerProvider.notifier).signIn(signedIn.token);
    if (ref.mounted) state = const SignInFlow();
  }

  String _message(ApiError e) {
    switch (e) {
      case ThrottledError(:final retryAfter):
        final wait = retryAfter == null
            ? 'a few minutes'
            : retryAfter.inMinutes >= 1
            ? '${retryAfter.inMinutes} min'
            : '${retryAfter.inSeconds} s';
        return 'Too many tries. Try again in $wait.';
      case _:
        break;
    }
    return switch (e.code) {
      'app_access_off' => e.detailOr(
        'Your company has turned the Zinwe app off for you. Ask your '
        'owner to turn it on.',
      ),
      'member_inactive' => e.detailOr(
        'Your account is turned off. Ask your owner.',
      ),
      'plan_no_app' => e.detailOr(
        "Your company's plan doesn't include the Zinwe app yet.",
      ),
      _ => switch (e.problem) {
        ApiProblem.offline =>
          'No connection. Check your internet and try again.',
        ApiProblem.server =>
          'Something went wrong on our side. Try again in a minute.',
        ApiProblem.updateRequired => 'Update Zinwe to sign in.',
        _ => e.detailOr('Something went wrong. Try again.'),
      },
    };
  }
}
