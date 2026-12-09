import '../client/zinwe_http.dart';
import '../models/parse.dart';
import '../models/work.dart';

/// The Work tab and leave (member-api §3 W1, W2, L1, L2; v2.0). Shown only
/// when `GET /api/member/me/` says `work_tab.enabled`.
final class MemberWorkApi {
  const MemberWorkApi(this._http);

  final ZinweHttp _http;

  /// W1: the member's PC, hours and breaks today.
  Future<WorkToday> today() async {
    final res = await _http.get('/api/member/work/today/');
    return parseObject(res.data, WorkToday.fromJson);
  }

  /// W2: asks the PC that owns today for a break or log-out ([kind] is
  /// `break` or `logout`). 409 `no_pc_online`, `not_working`, `ask_waiting`.
  Future<WorkAsk> ask({
    required String kind,
    String? reason,
    String? note,
  }) async {
    final res = await _http.post(
      '/api/member/work/ask/',
      body: {'kind': kind, 'reason': ?reason, 'note': ?note},
    );
    return parseObject(
      res.data,
      (json) => parseObject(json['ask'], WorkAsk.fromJson),
    );
  }

  /// L1: own leave, last 90 days and ahead.
  Future<List<Leave>> leave() async {
    final res = await _http.get('/api/member/leave/');
    return parseList(res.data, Leave.fromJson);
  }

  /// L2: asks for a day off ([date] is `YYYY-MM-DD`).
  Future<Leave> askLeave({
    required String date,
    String? half,
    String? note,
  }) async {
    final res = await _http.post(
      '/api/member/leave/',
      body: {'date': date, 'half': ?half, 'note': ?note},
    );
    return parseObject(res.data, Leave.fromJson);
  }
}
