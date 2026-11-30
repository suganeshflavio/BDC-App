import 'package:flutter/material.dart';
import '../core/services/api_service.dart';
import '../models/song.dart';

class FavoriteProvider extends ChangeNotifier {
  final ApiService _apiService;

  List<Song> _favorites = [];
  bool _isLoading = false;
  final Set<int> _togglingFavoriteIds = {};

  FavoriteProvider({ApiService? apiService})
      : _apiService = apiService ?? ApiService();

  List<Song> get favorites => _favorites;
  bool get isLoading => _isLoading;
  bool isFavoriteLoading(int songId) => _togglingFavoriteIds.contains(songId);

  Future<void> loadFavorites({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      _favorites = await _apiService.fetchFavorites();
    } catch (e) {
      debugPrint('Error loading favorites: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void applyFavoriteSong(Song song) {
    if (song.isFavorite) {
      final idx = _favorites.indexWhere((s) => s.id == song.id);
      if (idx == -1) {
        _favorites.insert(0, song);
      } else {
        _favorites[idx] = song;
      }
    } else {
      _favorites.removeWhere((s) => s.id == song.id);
    }
    notifyListeners();
  }

  Future<void> removeFavorite(Song song) async {
    if (_togglingFavoriteIds.contains(song.id)) return;

    _togglingFavoriteIds.add(song.id);
    notifyListeners();

    try {
      await _apiService.toggleFavorite(song.id, false);
      song.isFavorite = false;
      _favorites.removeWhere((s) => s.id == song.id);
    } finally {
      _togglingFavoriteIds.remove(song.id);
      notifyListeners();
    }
  }

  Future<void> toggleFavorite(Song song) async {
    if (_togglingFavoriteIds.contains(song.id)) return;

    final exists = _favorites.any((s) => s.id == song.id);
    if (exists) {
      await removeFavorite(song);
    } else {
      _togglingFavoriteIds.add(song.id);
      _favorites.insert(0, song);
      notifyListeners();

      try {
        await _apiService.toggleFavorite(song.id, true);
        song.isFavorite = true;
      } finally {
        _togglingFavoriteIds.remove(song.id);
        notifyListeners();
      }
    }
  }
}
