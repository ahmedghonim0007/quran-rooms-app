/// What the app answers when there is no browser to subscribe: the phone
/// build never asks for a web push subscription.
Future<String> enableChatPush(String token) async => 'unsupported';

Future<String> disableChatPush(String token) async => 'unsupported';
