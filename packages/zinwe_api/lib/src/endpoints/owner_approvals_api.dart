import '../client/api_error.dart';
import '../client/zinwe_http.dart';

/// How an owner's answer to a break / log-out ask ended (core §5.5).
enum ApprovalOutcome {
  /// The answer was saved.
  saved,

  /// Someone answered first (409 `already_decided` with `only_if_pending`).
  alreadyDecided,
}

/// What `POST /api/devices/work-log/<id>/decision/` said.
final class ApprovalDecision {
  const ApprovalDecision(this.outcome, this.approval);

  final ApprovalOutcome outcome;

  /// The ask's state now: `approved`, `denied`, or `''` when the server did
  /// not say.
  final String approval;
}

/// The owner's answer to a break or log-out ask, sent from a notification
/// action in the Business app (core §5.5, BIZ-04). Owner `Token` only.
final class OwnerApprovalsApi {
  const OwnerApprovalsApi(this._http);

  final ZinweHttp _http;

  /// Approve ([approve] true) or decline the `WorkLog` [workLogId]. With
  /// [onlyIfPending] (the default from a notification) an ask answered
  /// elsewhere first is left alone: the server answers 409
  /// `already_decided` with the current state. Never retried here: the
  /// caller decides what a lost answer means.
  Future<ApprovalDecision> decide(
    int workLogId, {
    required bool approve,
    bool onlyIfPending = true,
  }) async {
    try {
      final res = await _http.post(
        '/api/devices/work-log/$workLogId/decision/',
        body: {
          'decision': approve ? 'approved' : 'denied',
          'only_if_pending': onlyIfPending,
        },
      );
      final data = res.data;
      final approval = data is Map ? data['approval'] : null;
      return ApprovalDecision(
        ApprovalOutcome.saved,
        approval is String ? approval : (approve ? 'approved' : 'denied'),
      );
    } on HttpStatusError catch (e) {
      if (e.statusCode == 409 && e.code == 'already_decided') {
        final body = e.body;
        final approval = body is Map ? body['approval'] : null;
        return ApprovalDecision(
          ApprovalOutcome.alreadyDecided,
          approval is String ? approval : '',
        );
      }
      rethrow;
    }
  }
}
