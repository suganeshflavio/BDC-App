import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chruch_coir/core/services/storage_service.dart';
import 'package:chruch_coir/screens/splash_screen.dart';
import 'package:chruch_coir/screens/main_navigation_screen.dart';
import 'package:chruch_coir/screens/lyrics/lyrics_screen.dart';
import 'package:chruch_coir/screens/settings/about_us_screen.dart';
import 'package:chruch_coir/models/song.dart';
import 'package:chruch_coir/models/song_verse.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:chruch_coir/core/services/api_service.dart';
import 'package:chruch_coir/screens/feedback/feedback_screen.dart';
import 'package:chruch_coir/screens/home/home_screen.dart';
import 'package:chruch_coir/screens/home/our_churches_screen.dart';
import 'package:chruch_coir/screens/home/widgets/song_card.dart';
import 'package:chruch_coir/models/about_us.dart';
import 'package:chruch_coir/screens/settings/settings_screen.dart';
import 'package:chruch_coir/widgets/app_loader.dart';
import 'package:chruch_coir/widgets/skeleton_loaders.dart';
import 'package:chruch_coir/providers/feedback_provider.dart';
import 'package:chruch_coir/providers/settings_provider.dart';
import 'package:chruch_coir/providers/song_provider.dart';
import 'package:chruch_coir/providers/favorite_provider.dart';
import 'package:chruch_coir/screens/home/all_songs_screen.dart';
import 'dart:async';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'favorite_song_ids': <String>[],
      'preferred_font_size': 18.0,
      'read_notification_ids': <String>[],
    });
    await StorageService.init();
  });

  testWidgets('SplashScreen renders full-screen cover image and skip button',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(),
      ),
    );

    await tester.pump();

    // Verify Image widget is present for splash cover
    expect(find.byType(Image), findsOneWidget);

    // Verify skip button is present
    expect(find.textContaining('Skip'), findsOneWidget);
  });

  testWidgets('MainNavigationScreen displays 5 bottom navigation items including Songs and Prayer',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MainNavigationScreen(),
      ),
    );

    await tester.pump();

    // Verify bottom navigation bar items
    expect(find.text('Home'), findsWidgets);
    expect(find.text('Songs'), findsWidgets);
    expect(find.text('Favourite'), findsWidgets);
    expect(find.text('Notification'), findsWidgets);
    expect(find.text('Prayer'), findsWidgets);
  });

  testWidgets('LyricsScreen has copy lyrics button and displays copy feedback',
      (WidgetTester tester) async {
    final sampleSong = Song(
      id: 1,
      songNumber: 1,
      title: 'அக்கினி நதியே பாய்ந்து வா',
      titleThanglish: 'Akkini Nadhiye Paaindhu Vaa',
      songVerses: [
        SongVerse(
          id: 1,
          verseType: 'verse',
          verseNumber: 1,
          content: 'அக்கினி நதியே பாய்ந்து வா\nஆவியின் மழையே பொழிந்து வா',
        ),
      ],
    );

    final settingsProvider = SettingsProvider();
    final songProvider = SongProvider();
    final favoriteProvider = FavoriteProvider();

    await tester.pumpWidget(
      MaterialApp(
        home: LyricsScreen(
          song: sampleSong,
          settingsProvider: settingsProvider,
          songProvider: songProvider,
          favoriteProvider: favoriteProvider,
        ),
      ),
    );

    await tester.pump();

    // Verify copy icon button exists
    expect(find.byIcon(Icons.copy_rounded), findsWidgets);
    expect(find.text('Copy Lyrics'), findsOneWidget);

    // Tap the copy button
    await tester.tap(find.byIcon(Icons.copy_rounded).first);
    await tester.pump();

    // Verify SnackBar appears
    expect(find.textContaining('நகலெடுக்கப்பட்டது'), findsOneWidget);
  });

  testWidgets('AboutUsScreen renders screen header and elements',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AboutUsScreen(showBackButton: false),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('About Us'), findsOneWidget);
  });

  testWidgets('FeedbackScreen validates mandatory name field and prevents submit without name',
      (WidgetTester tester) async {
    int submitCount = 0;
    final mockClient = MockClient((request) async {
      if (request.url.path.endsWith('/feedback_questions')) {
        return http.Response(
          jsonEncode({
            'feedback_questions': [
              {
                'id': 101,
                'question_text': 'How was the service?',
                'active': true,
                'answered': false,
              }
            ]
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.endsWith('/feedback_answers')) {
        submitCount++;
        return http.Response('{"message":"ok"}', 201, headers: {'content-type': 'application/json'});
      }
      return http.Response('{"error":"not found"}', 404);
    });

    final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
    final feedbackProvider = FeedbackProvider(apiService: apiService);

    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackScreen(provider: feedbackProvider),
      ),
    );

    // Allow questions to load
    await tester.pumpAndSettle();

    // Verify name field is present with required label
    expect(find.textContaining('உங்கள் பெயர் (Your Name) *'), findsOneWidget);
    expect(find.textContaining('Name is required to submit'), findsOneWidget);

    // Tap submit button without entering name (ensure visible in scroll view)
    final submitButton = find.byType(ElevatedButton);
    expect(submitButton, findsOneWidget);
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    // Verify submit API was NOT called
    expect(submitCount, 0);

    // Verify inline validation error is shown
    expect(find.textContaining('Please enter your name'), findsWidgets);
  });

  testWidgets('HomeScreen displays Our Churches branches, removes Latest Added Songs, and shows 2 static banners',
      (WidgetTester tester) async {
    await StorageService.saveAuthToken('test-token');
    final mockClient = MockClient((request) async {
      if (request.url.path.endsWith('/about_us')) {
        return http.Response(
          jsonEncode({
            'id': 1,
            'branches': [
              {
                'id': 4,
                'address': 'demo city',
                'branch_name': 'demo  name',
                'church_address': 'demo city',
                'city': 'demo city',
                'contact_number': '1234567890',
                'display_name': 'demo  name',
                'is_main': true,
                'map_url': '',
                'name': 'demo  name',
                'phone': '1234567890',
                'position': 2,
              },
              {
                'id': 5,
                'address': 'demo city',
                'branch_name': 'demo1 place',
                'church_address': 'demo city',
                'city': 'demo 1 city',
                'contact_number': '9823797293',
                'display_name': 'demo1 place',
                'is_main': false,
                'map_url': '',
                'name': 'demo1 place',
                'phone': '9823797293',
                'position': 3,
              },
            ],
            'church_name': 'Bethesda Deliverance Church',
            'contact_number': '94436-94891',
            'description': 'Test',
            'ministry_name': 'The Feet of Heavenly Father Ministries',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path.contains('/announcements')) {
        return http.Response(
          jsonEncode({'announcements': []}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 200, headers: {'content-type': 'application/json'});
    });

    final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
    int songsNavCount = 0;
    int prayerNavCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          songProvider: SongProvider(apiService: apiService),
          favoriteProvider: FavoriteProvider(apiService: apiService),
          settingsProvider: SettingsProvider(),
          apiService: apiService,
          onNavigateToSongs: () => songsNavCount++,
          onNavigateToPrayer: () => prayerNavCount++,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Latest Added Songs should be removed
    expect(find.text('Latest Added Songs'), findsNothing);

    // Our Churches section & branches from JSON should be rendered
    expect(find.text('Our Churches'), findsOneWidget);
    expect(find.text('View All'), findsOneWidget);
    expect(find.text('demo  name'), findsOneWidget);
    expect(find.text('demo1 place'), findsOneWidget);

    // Static banners for Songs and Prayer Request should be rendered & clickable
    expect(find.text('Songs'), findsOneWidget);
    expect(find.text('Prayer Request'), findsOneWidget);

    await tester.tap(find.byKey(const Key('songs_banner')));
    await tester.pump();
    expect(songsNavCount, 1);

    await tester.tap(find.byKey(const Key('prayer_banner')));
    await tester.pump();
    expect(prayerNavCount, 1);

    // Tapping a church branch opens its details bottom sheet with Overview & number only
    await tester.tap(find.text('demo  name'));
    await tester.pumpAndSettle();
    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Address'), findsNothing);
    expect(find.text('Contact Number'), findsNothing);
    expect(find.byIcon(Icons.location_on_outlined), findsNothing);
    expect(find.byIcon(Icons.phone_outlined), findsNothing);
    expect(find.text('1234567890'), findsOneWidget);
    expect(find.text('Call Church'), findsOneWidget);
  });

  testWidgets('OurChurchesScreen shows Overview without address/phone icons and shows only phone numbers',
      (WidgetTester tester) async {
    final aboutUs = AboutUs(
      id: 1,
      churchName: 'Bethesda Deliverance Church',
      ministryName: 'The Feet of Heavenly Father Ministries',
      description: 'Test',
      contactNumber: '94436-94891',
      branches: const [
        ChurchBranch(
          id: 4,
          displayName: 'Salem',
          city: 'Salem',
          address: 'Test Address',
          contactNumber: '1234567890',
          isMain: true,
          position: 1,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: OurChurchesScreen(initialAboutUs: aboutUs),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsOneWidget);
    expect(find.text('Test Address, Salem'), findsOneWidget);
    expect(find.text('1234567890'), findsOneWidget);
    expect(find.text('94436-94891'), findsOneWidget);
    expect(find.textContaining('Helpline:'), findsNothing);
    expect(find.byIcon(Icons.location_on_outlined), findsNothing);
    expect(find.byIcon(Icons.phone_rounded), findsNothing);
    expect(find.byIcon(Icons.phone_in_talk_rounded), findsNothing);
  });

  testWidgets('SongCard shows AppLoader while favorite API call is loading and blocks duplicate taps',
      (WidgetTester tester) async {
    int tapCount = 0;
    final song = Song(
      id: 1,
      songNumber: 1,
      title: 'Test Song',
      titleThanglish: 'Test Song',
      isFavorite: false,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SongCard(
            song: song,
            isFavoriteLoading: true,
            onTap: () {},
            onToggleFavorite: () => tapCount++,
          ),
        ),
      ),
    );

    expect(find.byType(AppLoader), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);

    await tester.tap(find.byType(AppLoader));
    await tester.pump();
    expect(tapCount, 0);
  });

  testWidgets('FeedbackScreen uses skeleton loader without CircularProgressIndicator spinner while loading',
      (WidgetTester tester) async {
    final completer = Completer<http.Response>();
    final mockClient = MockClient((request) async {
      if (request.url.path.endsWith('/feedback_questions')) {
        return await completer.future;
      }
      return http.Response('{}', 200);
    });

    await StorageService.saveAuthToken('test-token');
    final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
    final feedbackProvider = FeedbackProvider(apiService: apiService);

    await tester.pumpWidget(
      MaterialApp(
        home: FeedbackScreen(provider: feedbackProvider),
      ),
    );

    await tester.pump();
    await tester.pump();

    expect(find.byType(FeedbackQuestionsSkeleton), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    completer.complete(
      http.Response(jsonEncode({'feedback_questions': []}), 200),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('SettingsScreen opens Privacy Policy and Terms & Conditions screens',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(settingsProvider: SettingsProvider()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LEGAL & POLICIES'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Terms & Conditions'), findsOneWidget);

    await tester.ensureVisible(find.text('Privacy Policy'));
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();

    expect(find.text('Information We Collect'), findsOneWidget);
    expect(find.text('Call Helpline: 94436-94891'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Terms & Conditions'));
    await tester.tap(find.text('Terms & Conditions'));
    await tester.pumpAndSettle();

    expect(find.text('Acceptance of Terms'), findsOneWidget);
    expect(find.text('Permitted Use & Community Conduct'), findsOneWidget);
  });

  testWidgets('AllSongsScreen displays all songs across paginated API responses and accurate total count',
      (WidgetTester tester) async {
    await StorageService.saveAuthToken('test-token');
    final mockClient = MockClient((request) async {
      if (request.url.path.endsWith('/songs')) {
        final page = request.url.queryParameters['page'] ?? '1';
        if (page == '1') {
          return http.Response(
            jsonEncode({
              'songs': [
                {'id': 22, 'song_number': 22, 'title': 'Tamil Song 22', 'title_thanglish': 'Song 22'},
                {'id': 34, 'song_number': 34, 'title': 'Tamil Song 34', 'title_thanglish': 'Song 34'},
                {'id': 41, 'song_number': 41, 'title': 'Tamil Song 41', 'title_thanglish': 'Song 41'},
                {'id': 74, 'song_number': 74, 'title': 'Tamil Song 74', 'title_thanglish': 'Song 74'},
              ],
              'meta': {'current_page': 1, 'total_pages': 2, 'total_count': 6},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode({
            'songs': [
              {'id': 23, 'song_number': 23, 'title': 'Tamil Song 23', 'title_thanglish': 'Song 23'},
              {'id': 42, 'song_number': 42, 'title': 'Tamil Song 42', 'title_thanglish': 'Song 42'},
            ],
            'meta': {'current_page': 2, 'total_pages': 2, 'total_count': 6},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 200);
    });

    final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
    final songProvider = SongProvider(apiService: apiService);

    await tester.pumpWidget(
      MaterialApp(
        home: AllSongsScreen(
          songProvider: songProvider,
          favoriteProvider: FavoriteProvider(apiService: apiService),
          settingsProvider: SettingsProvider(),
          showBackButton: false,
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.textContaining('6 பாடல்கள்'), findsOneWidget);
    expect(find.text('Tamil Song 22'), findsOneWidget);
    expect(find.text('Tamil Song 23'), findsOneWidget);
    expect(find.text('Tamil Song 34'), findsOneWidget);
    expect(find.text('Tamil Song 42'), findsOneWidget);
  });
}
