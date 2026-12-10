import '../client/zinwe_http.dart';

/// The Django half of the live channel (core §3.1, §3.3, §3.11; member-api
/// X3). Answers stay raw JSON: the live client (zinwe_core) reads them
/// leniently, as the web client does, so a strange answer is a failed call,
/// never a crash. Errors are thrown as `ApiError`s like every other call.
///
/// The live machine owns the backoff (core §3.10), so the config and poll
/// GETs go out once, without the client's retries: a failed poll reaches
/// the machine at once, and a retry never meets the server's "one poll at a
/// time" 429 while the first poll is still held.
final class LiveApi {
  const LiveApi(this._http);

  final ZinweHttp _http;

  /// `POST /api/live/ticket/` with this app's own token. A 401 here also
  /// fires `ZinweHttp.signedOut`, and a 403 `consent_required` fires
  /// `ZinweHttp.consentRequired`.
  Future<Object?> ticket({String client = 'android'}) async {
    final res = await _http.post('/api/live/ticket/', body: {'client': client});
    return res.data;
  }

  /// `GET /api/live/config/`: `{enabled, transport}` without a ticket.
  Future<Object?> config() async {
    final res = await _http.get('/api/live/config/', retry: false);
    return res.data;
  }

  /// `GET <poll_url>?after=<cursor>&wait=25` with the header
  /// `Authorization: Live <ticket>`, never the account token (core §3.11).
  /// [pollUrl] is the absolute URL from the ticket answer.
  Future<Object?> poll(
    String pollUrl,
    String ticket,
    String? after, {
    int waitS = 25,
    RequestCancel? cancel,
  }) async {
    final res = await _http.request(
      'GET',
      pollUrl,
      query: {'after': ?after, 'wait': waitS},
      authenticate: false,
      headers: {'Authorization': 'Live $ticket'},
      receiveTimeout: Duration(seconds: waitS + 15),
      cancel: cancel,
      retry: false,
    );
    return res.data;
  }
}
