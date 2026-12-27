import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_reach/data/gym_gallery_store.dart';
import 'package:gym_reach/data/mock_api_client.dart';
import 'package:gym_reach/features/gym_profile/gym_gallery_viewer.dart';
import 'package:gym_reach/features/gym_profile/gym_profile_screen.dart';
import 'package:gym_reach/features/gym_profile/widgets/gallery_strip.dart';
import 'package:gym_reach/models/gym_gallery.dart';
import 'package:gym_reach/theme/app_theme.dart';
import 'package:gym_reach/theme/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A real 1x1 PNG: the widgets decode what they are given, so a made-up byte
/// list would exercise the error path rather than the photo.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGA'
  'hKmMIQAAAABJRU5ErkJggg==',
);

GymPhoto _photo(String id) => GymPhoto(id: id, bytes: _png);

Widget _host(Widget child) {
  const AppTokens t = NavyTokens();
  return TokensScope(
    tokens: t,
    child: MaterialApp(theme: buildAppTheme(t), home: child),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  group('the gallery record', () {
    test('the first photo a gym adds becomes its cover', () {
      final GymGallery gallery = GymGallery.empty
          .withPhoto(_photo('a'))
          .withPhoto(_photo('b'));
      expect(gallery.photos.map((GymPhoto p) => p.id), <String>['a', 'b']);
      expect(gallery.cover?.id, 'a');
    });

    test('removing the cover hands it to the photo that takes its place', () {
      final GymGallery gallery = GymGallery.empty
          .withPhoto(_photo('a'))
          .withPhoto(_photo('b'))
          .withPhoto(_photo('c'));
      final GymGallery after = gallery.without('a');
      expect(after.photos.map((GymPhoto p) => p.id), <String>['b', 'c']);
      expect(after.cover?.id, 'b');
    });

    test('reordering moves the photo and leaves the cover where it was', () {
      final GymGallery gallery = GymGallery.empty
          .withPhoto(_photo('a'))
          .withPhoto(_photo('b'))
          .withPhoto(_photo('c'))
          .withCover('c');
      // Dragging the last photo to the front: the indexes the list hands back.
      final GymGallery after = gallery.reordered(2, 0);
      expect(after.photos.map((GymPhoto p) => p.id), <String>['c', 'a', 'b']);
      expect(after.cover?.id, 'c');
    });

    test('a cover that names a photo that is gone falls back to the first', () {
      const GymGallery gallery = GymGallery(
        photos: <GymPhoto>[],
        coverId: 'missing',
      );
      expect(gallery.cover, isNull);
      final GymGallery one = gallery.withPhoto(_photo('a'));
      expect(one.cover?.id, 'a');
    });
  });

  group('the store', () {
    test('a gallery comes back in the order and with the cover it was saved',
        () async {
      final GymGalleryStore store = GymGalleryStore();
      await store.write(
        'iron-house',
        GymGallery.empty
            .withPhoto(_photo('a'))
            .withPhoto(_photo('b'))
            .withPhoto(_photo('c'))
            .withCover('b'),
      );
      final GymGallery read = await store.read('iron-house');
      expect(read.photos.map((GymPhoto p) => p.id), <String>['a', 'b', 'c']);
      expect(read.cover?.id, 'b');
      expect(read.photos.first.bytes, _png);
    });

    test('a gym that never added a photo has an empty gallery', () async {
      final GymGallery read = await GymGalleryStore().read('nowhere');
      expect(read.isEmpty, isTrue);
      expect(read.cover, isNull);
    });
  });

  group('the client', () {
    test('the page cover is the gallery cover once the gym chose one',
        () async {
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      final Uint8List before = (await api.gymCover('iron-house'))!;
      expect(before, isNotEmpty, reason: 'the demo cover stands in');

      await api.saveGymGallery(
        'iron-house',
        GymGallery.empty.withPhoto(_photo('a')).withPhoto(_photo('b')),
      );
      final Uint8List after = (await api.gymCover('iron-house'))!;
      expect(after, _png);
    });
  });

  group('the strip', () {
    testWidgets('a member sees nothing at all when the gym has no photos',
        (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        const Scaffold(body: GalleryStrip(photos: <GymPhoto>[])),
      ));
      await tester.pump();
      expect(find.byType(Image), findsNothing);
      expect(find.text('أضف صور الجيم'), findsNothing);
    });

    testWidgets('the owner sees the door to add them', (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        Scaffold(
          body: GalleryStrip(
            photos: const <GymPhoto>[],
            isOwner: true,
            onAdd: () {},
          ),
        ),
      ));
      await tester.pump();
      expect(find.text('أضف صور الجيم'), findsOneWidget);
    });

    testWidgets('the cover carries its label and a photo opens on its index',
        (WidgetTester tester) async {
      int opened = -1;
      await tester.pumpWidget(_host(
        Scaffold(
          body: GalleryStrip(
            photos: <GymPhoto>[_photo('a'), _photo('b'), _photo('c')],
            coverId: 'b',
            onOpen: (int i) => opened = i,
          ),
        ),
      ));
      await tester.pump();
      expect(find.byType(Image), findsNWidgets(3));
      expect(find.text('الغلاف'), findsOneWidget);
      await tester.tap(find.byType(Image).at(1));
      expect(opened, 1);
    });
  });

  group('the viewer', () {
    testWidgets('swiping moves to the next photo and the counter follows',
        (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        GymGalleryViewer(
          photos: <GymPhoto>[_photo('a'), _photo('b')],
        ),
      ));
      await tester.pump();
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.fling(
        find.byType(PageView),
        const Offset(-600, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
    });

    testWidgets('one photo gets no counter', (WidgetTester tester) async {
      await tester.pumpWidget(_host(
        GymGalleryViewer(photos: <GymPhoto>[_photo('a')]),
      ));
      await tester.pump();
      expect(find.text('1 / 1'), findsNothing);
    });
  });

  group('the gym page', () {
    testWidgets('the owner gets the gallery section and the way in',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      await api.saveGymGallery(
        'iron-house',
        GymGallery.empty.withPhoto(_photo('a')).withPhoto(_photo('b')),
      );
      await tester.pumpWidget(_host(
        GymProfileScreen(
          api: api,
          gymId: 'iron-house',
          viewerProviderId: 'iron-house',
        ),
      ));
      await _settle(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('صور الجيم'), findsOneWidget);
      expect(find.text('إدارة'), findsOneWidget);
      expect(find.text('الغلاف'), findsOneWidget);
      expect(find.text('2 صورتين'), findsOneWidget);
    });

    testWidgets('a member with a gym that has no photos sees no empty section',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final MockApiClient api = MockApiClient(latency: Duration.zero);
      await tester.pumpWidget(_host(
        GymProfileScreen(api: api, gymId: 'iron-house'),
      ));
      await _settle(tester);
      expect(find.text('صور الجيم'), findsNothing);
      expect(find.text('إدارة'), findsNothing);
    });
  });
}
