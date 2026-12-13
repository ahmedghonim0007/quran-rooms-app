import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/prayer_screen.dart';

void main() {
  testWidgets('row art loads', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: Center(child: PrayerRowArt(index: 0, dark: true)))));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 100));
    final img = tester.widget<Image>(find.byType(Image).first);
    print('provider=${img.image}');
    print('size=${tester.getSize(find.byType(Image).first)}');
    final err = tester.takeException();
    print('exception=$err');
  });
}
