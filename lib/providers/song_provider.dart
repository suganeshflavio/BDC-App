import 'package:flutter/material.dart';
import '../core/services/api_service.dart';
import '../models/song.dart';

class SongProvider extends ChangeNotifier {
  final ApiService _apiService;

  List<Song> _songs = [];
  bool _isLoading = false;
  String _searchQuery = '';
  String? _errorMessage;
  final Set<int> _togglingFavoriteIds = {};
  int _loadRequestId = 0;

  SongProvider({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  List<Song> get songs => _songs;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String? get errorMessage => _errorMessage;
  bool isFavoriteLoading(int songId) => _togglingFavoriteIds.contains(songId);

  Future<void> loadSongs({String? query, bool forceRefresh = false}) async {
    final requestId = ++_loadRequestId;
    _isLoading = true;
    _searchQuery = query ?? '';
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await _apiService.fetchSongs(
        query: query,
        forceRefresh: forceRefresh,
      );
      if (requestId == _loadRequestId) {
        _songs = results;
      }
    } catch (e) {
      if (requestId == _loadRequestId) {
        _errorMessage = 'Failed to load songs: $e';
      }
    } finally {
      if (requestId == _loadRequestId) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<Song?> getSongDetail(int id) async {
    try {
      return await _apiService.fetchSongDetail(id);
    } catch (e) {
      debugPrint('Error getting song detail: $e');
      return null;
    }
  }

  Future<void> toggleFavorite(
    Song song, {
    Future<void> Function(Song updatedSong)? onSynced,
  }) async {
    if (_togglingFavoriteIds.contains(song.id)) return;

    final nextState = !song.isFavorite;
    _togglingFavoriteIds.add(song.id);
    notifyListeners();

    try {
      await _apiService.toggleFavorite(song.id, nextState);
      song.isFavorite = nextState;
      final idx = _songs.indexWhere((s) => s.id == song.id);
      if (idx != -1) {
        _songs[idx].isFavorite = nextState;
      }
      if (onSynced != null) {
        await onSynced(song);
      }
    } finally {
      _togglingFavoriteIds.remove(song.id);
      notifyListeners();
    }
  }

  void updateFavoriteStatus(int songId, bool isFav) {
    final idx = _songs.indexWhere((s) => s.id == songId);
    if (idx != -1) {
      _songs[idx].isFavorite = isFav;
      notifyListeners();
    }
  }
}
