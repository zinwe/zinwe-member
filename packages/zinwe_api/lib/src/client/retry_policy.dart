import 'dart:math';

/// Retries for idempotent requests (GET, HEAD) after a network failure or a
/// 502/503/504, with exponential backoff and full jitter.
final class RetryPolicy {
  const RetryPolicy({
    this.maxRetries = 2,
    this.baseDelay = const Duration(milliseconds: 400),
    this.maxDelay = const Duration(seconds: 4),
  });

  /// No retries at all.
  static const RetryPolicy none = RetryPolicy(maxRetries: 0);

  /// Retries after the first try (2 means up to 3 tries in all).
  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;

  /// HTTP methods that are safe to send twice.
  static const Set<String> idempotentMethods = {'GET', 'HEAD'};

  /// Status codes that usually mean "try again shortly".
  static const Set<int> retryableStatuses = {502, 503, 504};

  /// The wait before retry number [attempt] (1-based): a random value between
  /// zero and `baseDelay * 2^(attempt-1)`, capped at [maxDelay].
  Duration delayFor(int attempt, Random random) {
    final ceiling = baseDelay * pow(2, attempt - 1).toInt();
    final capped = ceiling > maxDelay ? maxDelay : ceiling;
    return capped * random.nextDouble();
  }
}
