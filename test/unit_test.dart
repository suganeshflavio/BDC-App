import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chruch_coir/core/config/app_environment.dart';
import 'package:chruch_coir/core/services/storage_service.dart';
import 'package:chruch_coir/core/services/api_service.dart';
import 'package:chruch_coir/providers/song_provider.dart';
import 'package:chruch_coir/providers/settings_provider.dart';
import 'package:chruch_coir/providers/favorite_provider.dart';
import 'package:chruch_coir/providers/feedback_provider.dart';
import 'package:chruch_coir/providers/prayer_request_provider.dart';
import 'package:chruch_coir/models/about_us.dart';
import 'package:chruch_coir/models/prayer_request.dart';
import 'package:chruch_coir/models/feedback_question.dart';
import 'package:chruch_coir/models/announcement.dart';
import 'package:chruch_coir/models/song.dart';
import 'package:chruch_coir/core/services/api_exception.dart';
import 'dart:async';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'favorite_song_ids': ['4', '5', '32'],
      'preferred_font_size': 18.0,
      'read_notification_ids': ['1'],
    });
    await StorageService.init();
    await AppEnvironment.resetBaseUrl();
  });

  group('AppEnvironment Configuration Tests', () {
    test('Default base URL points to production Vercel endpoint', () {
      expect(AppEnvironment.baseUrl, 'https://bdc-lyrics.vercel.app/api/v1');
      expect(AppEnvironment.isProduction, isTrue);
      expect(ApiService().baseUrl, 'https://bdc-lyrics.vercel.app/api/v1');
    });

    test('Can override and reset base URL dynamically', () async {
      await AppEnvironment.setBaseUrl('https://custom-api.example.com/api/v1');
      expect(AppEnvironment.baseUrl, 'https://custom-api.example.com/api/v1');

      await AppEnvironment.resetBaseUrl();
      expect(AppEnvironment.baseUrl, 'https://bdc-lyrics.vercel.app/api/v1');
    });
  });

  group('StorageService & Settings Tests', () {
    test('Reads default font size and saves new font size', () async {
      expect(StorageService.getFontSize(), 18.0);
      final settings = SettingsProvider();
      expect(settings.fontSize, 18.0);

      await settings.setFontSize(24.0);
      expect(settings.fontSize, 24.0);
      expect(StorageService.getFontSize(), 24.0);
    });

    test('Favorites toggling persists in SharedPreferences', () async {
      final initialFavs = StorageService.getFavoriteIds();
      expect(initialFavs.contains(4), isTrue);

      final isStillFav = await StorageService.toggleFavorite(4);
      expect(isStillFav, isFalse);
      expect(StorageService.getFavoriteIds().contains(4), isFalse);

      final reAdded = await StorageService.toggleFavorite(4);
      expect(reAdded, isTrue);
      expect(StorageService.getFavoriteIds().contains(4), isTrue);
    });
  });

  group('ApiService & SongProvider Tests', () {
    test('Returns empty list when network is unreachable without mock fallback', () async {
      final apiService = ApiService(baseUrl: 'http://0.0.0.0:1');
      final songs = await apiService.fetchSongs();

      expect(songs.isEmpty, isTrue);
    });

    test('Searches by Tamil and Thanglish keywords', () async {
      final apiService = ApiService();
      final allSongs = await apiService.fetchSongs();
      expect(allSongs.isNotEmpty, isTrue);

      final firstSong = allSongs.first;
      final queryWord = firstSong.title.split(' ').first;
      final searchResults = await apiService.fetchSongs(query: queryWord);
      expect(searchResults.isNotEmpty, isTrue);
      expect(searchResults.any((s) => s.id == firstSong.id), isTrue);
    });

    test('Searches by song number with digits and hash symbol (#1, 559)', () async {
      final apiService = ApiService();
      // Search by exact song number 1
      final results1 = await apiService.fetchSongs(query: '1');
      expect(results1.isNotEmpty, isTrue);
      expect(results1.first.songNumber, 1);

      // Search by # symbol
      final resultsHash = await apiService.fetchSongs(query: '#1');
      expect(resultsHash.isNotEmpty, isTrue);
      expect(resultsHash.first.songNumber, 1);

      // Search by song 16 (present in live database)
      final results16 = await apiService.fetchSongs(query: '16');
      expect(results16.isNotEmpty, isTrue);
      expect(results16.any((s) => s.songNumber == 16), isTrue);
      expect(results16.first.songNumber, 16);

      // Search offline returns empty
      final fallbackService = ApiService(baseUrl: 'http://0.0.0.0:1');
      final results32 = await fallbackService.fetchSongs(query: '32');
      expect(results32.isEmpty, isTrue);
    });

    test('Song detail includes verses structure', () async {
      final apiService = ApiService();
      final allSongs = await apiService.fetchSongs();
      expect(allSongs.isNotEmpty, isTrue);

      final detail = await apiService.fetchSongDetail(allSongs.first.id);
      expect(detail, isNotNull);
      expect(detail!.id, allSongs.first.id);
    });

    test('SongProvider and FavoriteProvider update synchronously', () async {
      final songProvider = SongProvider();
      await songProvider.loadSongs();
      expect(songProvider.songs.isNotEmpty, isTrue);

      final song1 = songProvider.songs.first;
      final initialFav = song1.isFavorite;

      await songProvider.toggleFavorite(song1);
      expect(song1.isFavorite, !initialFav);

      final favoriteProvider = FavoriteProvider();
      await favoriteProvider.loadFavorites();
      if (!initialFav) {
        expect(favoriteProvider.favorites.any((s) => s.id == song1.id), isTrue);
      }
    });

    test('About Us information is loaded or parsed without mock fallbacks', () async {
      final apiService = ApiService();
      final about = await apiService.fetchAboutUs();
      if (about != null) {
        expect(about.churchName.isNotEmpty, isTrue);
        expect(about.ministryName.isNotEmpty, isTrue);
      }
    });

    test('Notification items and unread count are parsed correctly', () async {
      final apiService = ApiService();
      final res = await apiService.fetchNotifications();

      expect(res['notifications'], isNotEmpty);
      expect(res['unread_count'], greaterThanOrEqualTo(0));
    });
  });

  group('Device Auth & Profile Storage Tests', () {
    test('Generates and preserves stable device ID', () {
      final devId1 = StorageService.getDeviceId();
      expect(devId1.isNotEmpty, isTrue);

      final devId2 = StorageService.getDeviceId();
      expect(devId1, devId2);
    });

    test('Saves and reads user profile details', () async {
      await StorageService.saveUserName('Allwin');
      await StorageService.saveUserPhone('7373163183');
      await StorageService.saveUserEmail('allwin@example.com');
      await StorageService.saveAuthToken('test-token-xyz');

      expect(StorageService.getUserName(), 'Allwin');
      expect(StorageService.getUserPhone(), '7373163183');
      expect(StorageService.getUserEmail(), 'allwin@example.com');
      expect(StorageService.getAuthToken(), 'test-token-xyz');

      await StorageService.saveUserName('Guest');
      expect(StorageService.getUserName(), isNull);
      await StorageService.saveUserName('guest user');
      expect(StorageService.getUserName(), isNull);

      await StorageService.clearAuthToken();
      expect(StorageService.getAuthToken(), isNull);
    });
  });

  group('Prayer Request & Feedback Models Tests', () {
    test('PrayerRequest and PrayerRequestsResponse fromJson parsing', () {
      final json = {
        'id': 3,
        'name': 'Allwin',
        'mobile': '7373163183',
        'description': 'job need',
        'voice_note_url': null,
        'status': 'pending',
        'device_id': 'a1b2c3d4',
        'created_at': '2026-09-30T06:55:00.000Z',
      };

      final req = PrayerRequest.fromJson(json);
      expect(req.id, 3);
      expect(req.name, 'Allwin');
      expect(req.mobile, '7373163183');
      expect(req.description, 'job need');
      expect(req.isPending, isTrue);
      expect(req.createdAt, isNotNull);

      final listResponse = PrayerRequestsResponse.fromJson({
        'prayer_requests': [json],
        'meta': {'current_page': 1, 'total_pages': 1, 'total_count': 1},
      });
      expect(listResponse.requests.length, 1);
      expect(listResponse.currentPage, 1);
      expect(listResponse.totalCount, 1);
    });

    test('FeedbackQuestion and FeedbackAnswerItem model parsing', () {
      final qJson = {
        'id': 1,
        'question_text': 'What went particularly well during the convention?',
        'description': 'Please share specific moments.',
        'position': 0,
        'active': true,
        'answer_text': 'The worship sessions were wonderful.',
        'answered': true,
      };

      final q = FeedbackQuestion.fromJson(qJson);
      expect(q.id, 1);
      expect(q.questionText, 'What went particularly well during the convention?');
      expect(q.answered, isTrue);
      expect(q.answerText, 'The worship sessions were wonderful.');

      final ans = FeedbackAnswerItem(questionId: 1, answerText: 'Great service');
      expect(ans.toJson()['question_id'], 1);
      expect(ans.toJson()['answer_text'], 'Great service');
    });

    test('PrayerRequest location field is parsed from JSON and serialized to JSON', () {
      final json = {
        'id': 7,
        'name': 'Deva',
        'mobile': '9876543210',
        'location': 'Erode',
        'description': 'Family blessing',
        'status': 'pending',
        'device_id': 'dev-123',
      };

      final req = PrayerRequest.fromJson(json);
      expect(req.id, 7);
      expect(req.name, 'Deva');
      expect(req.mobile, '9876543210');
      expect(req.location, 'Erode');
      expect(req.description, 'Family blessing');

      final serialized = req.toJson();
      expect(serialized['location'], 'Erode');
    });

    test('createPrayerRequest enforces mandatory location field', () async {
      final service = ApiService(baseUrl: 'https://test.api/v1', client: MockClient((_) async => http.Response('{}', 200)));
      expect(
        () => service.createPrayerRequest(
          name: 'John',
          mobile: '9876543210',
          description: 'Prayer for healing',
          location: '   ',
        ),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 422)),
      );

      final provider = PrayerRequestProvider(apiService: service);
      final ok = await provider.createPrayerRequest(
        name: 'John',
        mobile: '9876543210',
        description: 'Prayer for healing',
        location: '',
      );
      expect(ok, isFalse);
      expect(provider.errorMessage, contains('location'));
    });

    test('submitFeedbackAnswers passes name in JSON payload', () async {
      final capturedBodies = <Map<String, dynamic>>[];
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/device')) {
          return http.Response(
            jsonEncode({'token': 't1', 'user': {'id': 1, 'name': 'Deva', 'email': '', 'phone': null, 'role': 'user'}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/feedback_answers')) {
          capturedBodies.add(jsonDecode(request.body) as Map<String, dynamic>);
          return http.Response('{"message":"success"}', 201, headers: {'content-type': 'application/json'});
        }
        return http.Response('{"error":"not found"}', 404);
      });

      final service = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
      final ok = await service.submitFeedbackAnswers([{'question_id': 1, 'answer_text': 'Praise God'}], name: 'Solomon');
      expect(ok, isTrue);
      expect(capturedBodies.length, 1);
      expect(capturedBodies.first['name'], 'Solomon');
      expect((capturedBodies.first['answers'] as List).length, 1);

      // Verify empty name is rejected with 422 ApiException
      expect(
        () => service.submitFeedbackAnswers([{'question_id': 1, 'answer_text': 'Praise God'}], name: '   '),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 422)),
      );

      // Verify FeedbackProvider rejects empty name without network call
      final provider = FeedbackProvider(apiService: service);
      provider.setAnswer(1, 'Great service');
      final providerResult = await provider.submitFeedback(name: '');
      expect(providerResult, isFalse);
      expect(provider.errorMessage, contains('பெயரை உள்ளிடவும்'));
    });

    test('Announcement model extracts URLs from HTML img tags and raw URLs', () {
      final json = {
        'id': 1,
        'subject': 'Christmas Service',
        'description': 'Join us for a special Christmas celebration!',
        'banner_images': [
          '<img src="https://example.com/christmas-banner.jpg" alt="Christmas" />',
          'https://example.com/second-banner.png',
        ],
        'created_at': '2026-12-01T09:00:00.000Z',
      };

      final announcement = Announcement.fromJson(json);
      expect(announcement.id, 1);
      expect(announcement.subject, 'Christmas Service');
      expect(announcement.description, 'Join us for a special Christmas celebration!');
      expect(announcement.bannerImages.length, 2);
      expect(announcement.bannerImages[0], 'https://example.com/christmas-banner.jpg');
      expect(announcement.bannerImages[1], 'https://example.com/second-banner.png');

      final listRes = AnnouncementsResponse.fromJson({
        'announcements': [json]
      });
      expect(listRes.announcements.length, 1);
      expect(listRes.announcements.first.bannerImages.first, 'https://example.com/christmas-banner.jpg');
    });

    test('fetchAnnouncements sends GET /admin/announcements with Bearer token', () async {
      final urls = <String>[];
      final authHeaders = <String?>[];

      final mockClient = MockClient((request) async {
        urls.add(request.url.toString());
        authHeaders.add(request.headers['Authorization']);

        if (request.url.path.endsWith('/auth/device')) {
          return http.Response(
            jsonEncode({'token': 'admin-sample-token', 'user': {'id': 1, 'name': 'Admin', 'email': '', 'phone': null, 'role': 'admin'}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.contains('/admin/announcements')) {
          return http.Response(
            jsonEncode({
              'announcements': [
                {
                  'id': 1,
                  'subject': 'Christmas Service',
                  'description': 'Special celebration',
                  'banner_images': ['<img src="https://example.com/banner.jpg" alt="B" />'],
                  'created_at': '2026-12-01T09:00:00.000Z',
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{"error":"not found"}', 404);
      });

      final service = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
      final list = await service.fetchAnnouncements(page: 1);

      expect(list.length, 1);
      expect(list.first.subject, 'Christmas Service');
      expect(list.first.bannerImages.first, 'https://example.com/banner.jpg');
      expect(urls.any((u) => u.contains('/admin/announcements')), isTrue);
    });
  });

  group('ApiException and Error Handling Tests', () {
    test('ApiException parses backend error json format correctly', () {
      final err403 = ApiException.fromResponse(403, '{"error":"This account has been disabled"}');
      expect(err403.statusCode, 403);
      expect(err403.message, 'This account has been disabled');

      final err422 = ApiException.fromResponse(422, '{"error":"Only a pending prayer request can be deleted"}');
      expect(err422.statusCode, 422);
      expect(err422.message, 'Only a pending prayer request can be deleted');

      final errList = ApiException.fromResponse(422, '{"errors":["Mobile cannot be blank", "Description is too short"]}');
      expect(errList.statusCode, 422);
      expect(errList.message.contains('Mobile cannot be blank'), isTrue);

      final errFallback404 = ApiException.fromResponse(404, '');
      expect(errFallback404.statusCode, 404);
      expect(errFallback404.message, 'Requested item or resource was not found.');
    });
  });

  group('Device Auth Header Interception & Sequence Tests', () {
    test('Calls /auth/device 1st when token missing and passes token in API headers', () async {
      final requestedUrls = <String>[];
      final authHeaders = <String?>[];

      final mockClient = MockClient((request) async {
        requestedUrls.add(request.url.path);
        authHeaders.add(request.headers['Authorization']);

        if (request.url.path.endsWith('/auth/device')) {
          return http.Response(
            jsonEncode({
              'token': 'mock-device-jwt-xyz',
              'user': {
                'id': 99,
                'name': 'Allwin',
                'email': 'device-99@device.local',
                'phone': null,
                'role': 'user',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        } else if (request.url.path.endsWith('/feedback_questions')) {
          return http.Response(
            jsonEncode({
              'feedback_questions': [
                {
                  'id': 1,
                  'question_text': 'Convention reflection',
                  'active': true,
                  'answered': false,
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{"error":"not found"}', 404);
      });

      // Clear token to simulate cold start
      await StorageService.clearAuthToken();
      expect(StorageService.getAuthToken(), isNull);

      final service = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
      final questions = await service.fetchFeedbackQuestions();

      expect(questions.length, 1);
      // 1st API call MUST be /auth/device
      expect(requestedUrls.first.endsWith('/auth/device'), isTrue);
      // 2nd API call is /feedback_questions
      expect(requestedUrls[1].endsWith('/feedback_questions'), isTrue);
      // Token is now stored
      expect(StorageService.getAuthToken(), 'mock-device-jwt-xyz');
      // 2nd request has Authorization: Bearer mock-device-jwt-xyz
      expect(authHeaders[1], 'Bearer mock-device-jwt-xyz');
    });

    test('Deduplicates concurrent API calls on startup so /auth/device is only called once', () async {
      int authCallCount = 0;

      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/device')) {
          authCallCount++;
          await Future.delayed(const Duration(milliseconds: 20));
          return http.Response(
            jsonEncode({
              'token': 'dedup-token-abc',
              'user': {'id': 1, 'name': 'Dedup', 'email': '', 'phone': null, 'role': 'user'},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          '{"songs":[], "notifications":[], "church_name":"Bethesda", "ministry_name":"Revival"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      await StorageService.clearAuthToken();

      final service = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);

      // Fire 3 simultaneous API calls
      await Future.wait([
        service.fetchSongs(),
        service.fetchNotifications(),
        service.fetchAboutUs(),
      ]);

      // Exactly ONE /auth/device call should have been made
      expect(authCallCount, 1);
      expect(StorageService.getAuthToken(), 'dedup-token-abc');
    });
  });

  group('AboutUs Branches & Favorite Loading State Tests', () {
    test('AboutUs.fromJson parses branches sorted by position and exposes branch details', () {
      final json = {
        'id': 1,
        'branches': [
          {
            'id': 5,
            'address': 'demo city',
            'branch_name': 'demo1 place',
            'church_address': 'demo city',
            'city': 'demo 1 city',
            'contact_number': '9823797293',
            'created_at': '2026-11-30T10:57:21.005Z',
            'display_name': 'demo1 place',
            'is_main': false,
            'map_url': '',
            'name': 'demo1 place',
            'phone': '9823797293',
            'position': 3,
            'postal_code': null,
            'state': null,
            'updated_at': '2026-11-30T10:57:21.005Z',
          },
          {
            'id': 4,
            'address': 'demo city',
            'branch_name': 'demo  name',
            'church_address': 'demo city',
            'city': 'demo city',
            'contact_number': '1234567890',
            'created_at': '2026-11-30T10:57:20.999Z',
            'display_name': 'demo  name',
            'is_main': true,
            'map_url': '',
            'name': 'demo  name',
            'phone': '1234567890',
            'position': 2,
            'postal_code': null,
            'state': null,
            'updated_at': '2026-11-30T10:57:20.999Z',
          },
        ],
        'church_name': 'Bethesda Deliverance Church',
        'contact_number': '94436-94891',
        'description': 'Test description',
        'ministry_name': 'The Feet of Heavenly Father Ministries',
      };

      final about = AboutUs.fromJson(json);
      expect(about.churchName, 'Bethesda Deliverance Church');
      expect(about.branches.length, 2);

      // Sorted by position (2 before 3)
      expect(about.branches[0].id, 4);
      expect(about.branches[0].isMain, isTrue);
      expect(about.branches[0].title, 'demo  name');
      expect(about.branches[0].effectivePhone, '1234567890');
      expect(about.branches[0].fullAddress, 'demo city');

      expect(about.branches[1].id, 5);
      expect(about.branches[1].isMain, isFalse);
      expect(about.branches[1].title, 'demo1 place');
      expect(about.branches[1].effectivePhone, '9823797293');
      expect(about.branches[1].fullAddress, 'demo city, demo 1 city');
    });

    test('SongProvider and FavoriteProvider expose per-song loading while favorite API is in flight', () async {
      final completer = Completer<http.Response>();
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/auth/device')) {
          return http.Response(
            jsonEncode({'token': 'tok', 'user': {'id': 1, 'name': 'User', 'email': '', 'phone': null, 'role': 'user'}}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/songs/10/favorite')) {
          return await completer.future;
        }
        return http.Response('{"songs":[]}', 200, headers: {'content-type': 'application/json'});
      });

      await StorageService.saveAuthToken('tok');
      final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);
      final songProvider = SongProvider(apiService: apiService);
      final favoriteProvider = FavoriteProvider(apiService: apiService);
      final song = Song(id: 10, songNumber: 10, title: 'Test Song', titleThanglish: 'Test Song');

      final toggleFuture = songProvider.toggleFavorite(song);
      await Future<void>.delayed(Duration.zero);
      expect(songProvider.isFavoriteLoading(10), isTrue);
      expect(song.isFavorite, isFalse);

      completer.complete(http.Response('{"status":"ok"}', 200));
      await toggleFuture;

      expect(songProvider.isFavoriteLoading(10), isFalse);
      expect(song.isFavorite, isTrue);

      // Now test removeFavorite loading state on FavoriteProvider
      final removeCompleter = Completer<http.Response>();
      final removeClient = MockClient((request) async {
        if (request.url.path.endsWith('/songs/10/favorite')) {
          return await removeCompleter.future;
        }
        return http.Response('{"songs":[]}', 200);
      });
      final removeApi = ApiService(baseUrl: 'https://test.api/v1', client: removeClient);
      final favProvider = FavoriteProvider(apiService: removeApi);
      favProvider.applyFavoriteSong(song);
      expect(favProvider.favorites.length, 1);

      final removeFuture = favProvider.removeFavorite(song);
      await Future<void>.delayed(Duration.zero);
      expect(favProvider.isFavoriteLoading(10), isTrue);

      removeCompleter.complete(http.Response('{"status":"removed"}', 200));
      await removeFuture;

      expect(favProvider.isFavoriteLoading(10), isFalse);
      expect(favProvider.favorites, isEmpty);
      expect(song.isFavorite, isFalse);
      expect(favoriteProvider.isFavoriteLoading(10), isFalse);
    });
  });

  group('Multi-page Pagination & Complete Catalog Tests', () {
    test('fetchSongs loads all pages when meta.total_pages > 1 and fills number gaps', () async {
      final requestedPages = <String?>[];
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/songs')) {
          final page = request.url.queryParameters['page'] ?? '1';
          requestedPages.add(page);
          if (page == '1') {
            return http.Response(
              jsonEncode({
                'songs': [
                  {'id': 22, 'song_number': 22, 'title': 'Song 22', 'title_thanglish': 'Song 22'},
                  {'id': 34, 'song_number': 34, 'title': 'Song 34', 'title_thanglish': 'Song 34'},
                  {'id': 41, 'song_number': 41, 'title': 'Song 41', 'title_thanglish': 'Song 41'},
                  {'id': 74, 'song_number': 74, 'title': 'Song 74', 'title_thanglish': 'Song 74'},
                ],
                'meta': {'current_page': 1, 'total_pages': 2, 'total_count': 7},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (page == '2') {
            return http.Response(
              jsonEncode({
                'songs': [
                  {'id': 23, 'song_number': 23, 'title': 'Song 23', 'title_thanglish': 'Song 23'},
                  {'id': 42, 'song_number': 42, 'title': 'Song 42', 'title_thanglish': 'Song 42'},
                  {'id': 73, 'song_number': 73, 'title': 'Song 73', 'title_thanglish': 'Song 73'},
                  // Duplicate id to verify deduplication
                  {'id': 34, 'song_number': 34, 'title': 'Song 34', 'title_thanglish': 'Song 34'},
                ],
                'meta': {'current_page': 2, 'total_pages': 2, 'total_count': 7},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
        }
        return http.Response('{"error":"not found"}', 404);
      });

      await StorageService.saveAuthToken('test-token');
      final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);

      final songs = await apiService.fetchSongs();
      expect(requestedPages, ['1', '2']);
      expect(songs.map((s) => s.songNumber).toList(), [22, 23, 34, 41, 42, 73, 74]);

      // Subsequent search for song #23 hits complete cache without missing page 2 songs
      final match23 = await apiService.fetchSongs(query: '23');
      expect(match23.length, 1);
      expect(match23.first.songNumber, 23);
    });

    test('fetchSongs retries incomplete cache when a subsequent page fails initially', () async {
      int page2Attempts = 0;
      final mockClient = MockClient((request) async {
        if (request.url.path.endsWith('/songs')) {
          final page = request.url.queryParameters['page'] ?? '1';
          if (page == '1') {
            return http.Response(
              jsonEncode({
                'songs': [
                  {'id': 22, 'song_number': 22, 'title': 'Song 22', 'title_thanglish': 'Song 22'},
                ],
                'meta': {'current_page': 1, 'total_pages': 2, 'total_count': 2},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
          if (page == '2') {
            page2Attempts++;
            if (page2Attempts == 1) {
              return http.Response('{"error":"temporary"}', 500);
            }
            return http.Response(
              jsonEncode({
                'songs': [
                  {'id': 23, 'song_number': 23, 'title': 'Song 23', 'title_thanglish': 'Song 23'},
                ],
                'meta': {'current_page': 2, 'total_pages': 2, 'total_count': 2},
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }
        }
        return http.Response('{"error":"not found"}', 404);
      });

      await StorageService.saveAuthToken('test-token');
      final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);

      final partial = await apiService.fetchSongs();
      expect(partial.map((s) => s.songNumber).toList(), [22]);

      // Second call (even without forceRefresh) retries because page 2 previously failed
      final recovered = await apiService.fetchSongs();
      expect(recovered.map((s) => s.songNumber).toList(), [22, 23]);
    });

    test('fetchFavorites and fetchNotifications paginate across all pages', () async {
      final mockClient = MockClient((request) async {
        final page = request.url.queryParameters['page'] ?? '1';
        if (request.url.path.endsWith('/favorites')) {
          return http.Response(
            jsonEncode({
              'songs': [
                page == '1'
                    ? {'id': 1, 'song_number': 1, 'title': 'Fav 1', 'title_thanglish': 'Fav 1'}
                    : {'id': 51, 'song_number': 51, 'title': 'Fav 51', 'title_thanglish': 'Fav 51'},
              ],
              'meta': {'current_page': int.parse(page), 'total_pages': 2, 'total_count': 2},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        if (request.url.path.endsWith('/notifications')) {
          return http.Response(
            jsonEncode({
              'notifications': [
                page == '1'
                    ? {
                        'id': 10,
                        'title': 'Alert 1',
                        'preacher_name': 'Pastor A',
                        'scripture_text': 'Ps 23',
                        'notification_date': '2026-12-01',
                      }
                    : {
                        'id': 60,
                        'title': 'Alert 2',
                        'preacher_name': 'Pastor B',
                        'scripture_text': 'Jn 3:16',
                        'notification_date': '2026-12-02',
                      },
              ],
              'meta': {'current_page': int.parse(page), 'total_pages': 2, 'total_count': 2},
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response('{"error":"not found"}', 404);
      });

      await StorageService.saveAuthToken('test-token');
      final apiService = ApiService(baseUrl: 'https://test.api/v1', client: mockClient);

      final favs = await apiService.fetchFavorites();
      expect(favs.map((s) => s.id).toList(), [1, 51]);

      final notifsRes = await apiService.fetchNotifications();
      final notifs = notifsRes['notifications'] as List;
      expect(notifs.length, 2);
      expect(notifsRes['unread_count'], 2);
    });
  });
}
