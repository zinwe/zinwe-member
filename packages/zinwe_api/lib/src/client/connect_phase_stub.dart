/// Without dart:io the phase is unknown: count the request as maybe sent.
bool failedBeforeSend(Object? error) => false;
