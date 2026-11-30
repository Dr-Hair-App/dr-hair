import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../storage/app_local_cache.dart';

class ResolvedAddress {
  final String houseNumber;
  final String street;
  final String city;
  final String state;
  final String pincode;

  const ResolvedAddress({
    this.houseNumber = '',
    this.street = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
  });
}

class UserLocationService {
  UserLocationService._();

  static final UserLocationService instance = UserLocationService._();

  static const _cityCacheKey = 'user_location_city_v1';
  static const _stateCacheKey = 'user_location_state_v1';
  static const _updatedAtCacheKey = 'user_location_updated_at_v1';
  static const Duration _locationFreshness = Duration(hours: 24);

  String _city = '';
  String _state = '';
  double? _latitude;
  double? _longitude;
  int? _updatedAtMs;
  bool _initialized = false;
  Future<bool>? _inFlightDetection;

  String get city {
    _ensureLoadedFromCache();
    return _city;
  }

  String get state {
    _ensureLoadedFromCache();
    return _state;
  }

  double? get latitude => _latitude;
  double? get longitude => _longitude;

  Map<String, String> get headers {
    final currentCity = city.trim();
    final currentState = state.trim();
    if (currentCity.isEmpty && currentState.isEmpty) {
      return const {};
    }
    return {
      if (currentCity.isNotEmpty) 'X-User-City': currentCity,
      if (currentState.isNotEmpty) 'X-User-State': currentState,
    };
  }

  void _ensureLoadedFromCache() {
    if (_initialized) return;
    _initialized = true;
    try {
      _city = (AppLocalCache.instance.getString(_cityCacheKey) ?? '').trim();
      _state = (AppLocalCache.instance.getString(_stateCacheKey) ?? '').trim();
      _updatedAtMs = AppLocalCache.instance.getInt(_updatedAtCacheKey);
    } catch (_) {
      // Cache may not be initialized in isolated unit tests.
    }
  }

  bool get hasFreshLocation {
    _ensureLoadedFromCache();
    if (_city.isEmpty || _updatedAtMs == null) return false;
    final age = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(_updatedAtMs!),
    );
    return age >= Duration.zero && age < _locationFreshness;
  }

  void hydrateFromProfile({String? city, String? state}) {
    _ensureLoadedFromCache();
    final cleanCity = city?.trim() ?? '';
    final cleanState = state?.trim() ?? '';
    if (_city.isEmpty && cleanCity.isNotEmpty) {
      _city = cleanCity;
      _updatedAtMs ??= DateTime.now().millisecondsSinceEpoch;
      try {
        AppLocalCache.instance.put(_cityCacheKey, _city);
        AppLocalCache.instance.put(_updatedAtCacheKey, _updatedAtMs!);
      } catch (_) {}
    }
    if (_state.isEmpty && cleanState.isNotEmpty) {
      _state = cleanState;
      try {
        AppLocalCache.instance.put(_stateCacheKey, _state);
      } catch (_) {}
    }
  }

  @visibleForTesting
  void setLocationForTest({String city = '', String state = ''}) {
    _initialized = true;
    _city = city.trim();
    _state = state.trim();
    _updatedAtMs = _city.isNotEmpty
        ? DateTime.now().millisecondsSinceEpoch
        : null;
  }

  void clearSessionCache() {
    _city = '';
    _state = '';
    _latitude = null;
    _longitude = null;
    _updatedAtMs = null;
    _initialized = true;
    try {
      AppLocalCache.instance.remove(_cityCacheKey);
      AppLocalCache.instance.remove(_stateCacheKey);
      AppLocalCache.instance.remove(_updatedAtCacheKey);
    } catch (_) {}
  }

  Future<ResolvedAddress?> detectCurrentAddress({
    bool requestPermission = true,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      );
      _latitude = position.latitude;
      _longitude = position.longitude;

      final placemarks = await Geocoding().placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isEmpty) return null;

      final place = placemarks.first;
      final resolvedCity =
          (place.locality?.trim().isNotEmpty == true
                  ? place.locality!
                  : place.subAdministrativeArea ?? '')
              .trim();
      final resolvedState = (place.administrativeArea ?? '').trim();
      final resolvedPin = (place.postalCode ?? '').replaceAll(RegExp(r'\D'), '');
      final house = [
        place.name?.trim(),
        place.subThoroughfare?.trim(),
      ].whereType<String>().where((s) => s.isNotEmpty).toSet().join(', ');
      final streetParts = [
        place.thoroughfare?.trim(),
        place.subLocality?.trim(),
      ].whereType<String>().where((s) => s.isNotEmpty).toSet().join(', ');

      if (resolvedCity.isNotEmpty) {
        _city = resolvedCity;
        _updatedAtMs = DateTime.now().millisecondsSinceEpoch;
      }
      if (resolvedState.isNotEmpty) _state = resolvedState;

      try {
        if (_city.isNotEmpty) {
          await AppLocalCache.instance.put(_cityCacheKey, _city);
          if (_updatedAtMs != null) {
            await AppLocalCache.instance.put(_updatedAtCacheKey, _updatedAtMs!);
          }
        }
        if (_state.isNotEmpty) {
          await AppLocalCache.instance.put(_stateCacheKey, _state);
        }
      } catch (_) {}

      return ResolvedAddress(
        houseNumber: house,
        street: streetParts.isNotEmpty ? streetParts : house,
        city: resolvedCity,
        state: resolvedState,
        pincode: resolvedPin.length == 6 ? resolvedPin : '',
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> detectLocation({
    bool requestPermission = true,
    bool force = false,
  }) {
    _ensureLoadedFromCache();
    if (!force && hasFreshLocation) {
      return Future<bool>.value(false);
    }
    final pending = _inFlightDetection;
    if (pending != null) return pending;

    final future = _performDetect(requestPermission: requestPermission);
    _inFlightDetection = future;
    return future.whenComplete(() {
      if (identical(_inFlightDetection, future)) {
        _inFlightDetection = null;
      }
    });
  }

  Future<bool> _performDetect({required bool requestPermission}) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return false;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestPermission) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return false;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
      _latitude = position.latitude;
      _longitude = position.longitude;

      final placemarks = await Geocoding().placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isEmpty) return false;

      final place = placemarks.first;
      final resolvedCity =
          (place.locality?.trim().isNotEmpty == true
                  ? place.locality!
                  : place.subAdministrativeArea ?? '')
              .trim();
      final resolvedState = (place.administrativeArea ?? '').trim();

      final changed =
          resolvedCity.toLowerCase() != _city.toLowerCase() ||
          resolvedState.toLowerCase() != _state.toLowerCase();

      if (resolvedCity.isNotEmpty) {
        _city = resolvedCity;
        _updatedAtMs = DateTime.now().millisecondsSinceEpoch;
      }
      if (resolvedState.isNotEmpty) _state = resolvedState;

      try {
        if (_city.isNotEmpty) {
          await AppLocalCache.instance.put(_cityCacheKey, _city);
          if (_updatedAtMs != null) {
            await AppLocalCache.instance.put(_updatedAtCacheKey, _updatedAtMs!);
          }
        }
        if (_state.isNotEmpty) {
          await AppLocalCache.instance.put(_stateCacheKey, _state);
        }
      } catch (_) {}

      return changed && (_city.isNotEmpty || _state.isNotEmpty);
    } catch (_) {
      return false;
    }
  }
}
