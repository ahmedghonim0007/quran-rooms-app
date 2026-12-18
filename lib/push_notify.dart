import 'dart:js_interop';

/// إشعارات الشات على الويب.
///
/// The subscription itself lives in the page's own script: it needs the
/// browser's Notification permission and a service-worker registration, and
/// both are plain web APIs. This side only hands it the account token, so the
/// subscription is filed under the right person.
@JS('qrEnablePush')
external JSPromise<JSString> _enable(JSString token);

@JS('qrDisablePush')
external JSPromise<JSString> _disable(JSString token);

/// Asks for permission, subscribes this browser, and files the subscription
/// with the account. Returns 'ok', 'denied', 'unsupported' or 'error'.
Future<String> enableChatPush(String token) async {
  try {
    final r = await _enable(token.toJS).toDart;
    return r.toDart;
  } catch (_) {
    return 'error';
  }
}

/// Removes this browser's subscription, on the phone and on the server.
Future<String> disableChatPush(String token) async {
  try {
    final r = await _disable(token.toJS).toDart;
    return r.toDart;
  } catch (_) {
    return 'error';
  }
}
