// Web-only notification helpers, behind a platform switch so the Android
// build never sees `dart:js_interop`. On a phone the app uses the ordinary
// notification channel; here the answer is simply "unsupported".
import 'push_notify_stub.dart'
    if (dart.library.js_interop) 'push_notify_web.dart' as impl;

/// Asks for permission, subscribes this browser, and files the subscription
/// with the account. Returns 'ok', 'denied', 'unsupported' or 'error'.
Future<String> enableChatPush(String token) => impl.enableChatPush(token);

/// Removes this browser's subscription, on the phone and on the server.
Future<String> disableChatPush(String token) => impl.disableChatPush(token);
