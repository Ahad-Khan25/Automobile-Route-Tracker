import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../data/models.dart';
import 'config.dart';
import 'constants.dart';
import 'geo_utils.dart';

/// Result of parsing a user's link, coordinates, or Plus Code input.
class LocationParseResult {
  final CapturedPoint? point;
  final List<CapturedPoint> candidates;
  final String? error;

  const LocationParseResult._({
    this.point,
    this.candidates = const <CapturedPoint>[],
    this.error,
  });

  bool get isSuccess => point != null && error == null;

  factory LocationParseResult.success(
    CapturedPoint point, {
    List<CapturedPoint> candidates = const <CapturedPoint>[],
  }) {
    return LocationParseResult._(
      point: point,
      candidates: candidates.isEmpty ? <CapturedPoint>[point] : candidates,
    );
  }

  factory LocationParseResult.failure(String message) {
    return LocationParseResult._(error: message);
  }
}

/// A parsed CSV row for P2 Bulk Import.
class BulkLocationRow {
  final int rowNumber;
  final String name;
  final String sectionName;
  final double? lat;
  final double? lng;
  final String? building;
  final String? floor;
  final String? roomNumber;
  final String? description;
  final String? error;

  const BulkLocationRow({
    required this.rowNumber,
    required this.name,
    required this.sectionName,
    this.lat,
    this.lng,
    this.building,
    this.floor,
    this.roomNumber,
    this.description,
    this.error,
  });

  bool get isValid => error == null && lat != null && lng != null;
}

/// Pure, injectable parser for Google Maps links (short & full), Apple Maps,
/// OpenStreetMap, Waze, decimal/DMS/DM coordinates, `geo:` URIs, and Plus Codes.
///
/// Security guarantees:
/// - Never logs or persists raw URLs.
/// - Short-link resolution only follows HTTPS links on allowlisted map hosts.
/// - Enforces max 5 redirect hops and 6-second total timeout with no cookies or auth headers.
class LocationParser {
  final http.Client _httpClient;
  final LatLng campusCenter;
  final int maxRedirects;
  final Duration totalTimeout;
  final int maxResolutionsPerMinute;
  final String googleMapsApiKey;

  final List<DateTime> _recentResolutionTimestamps = <DateTime>[];

  static const String kNoCoordinatesInLinkError =
      'This link only has a place name, not coordinates. In Google Maps '
      'long-press the exact spot, copy the coordinates shown, and paste them '
      'here, or use Pick on map.';

  LocationParser({
    http.Client? httpClient,
    this.campusCenter = kCampusCenter,
    this.maxRedirects = 5,
    this.totalTimeout = const Duration(seconds: 6),
    this.maxResolutionsPerMinute = 20,
    this.googleMapsApiKey = kGoogleMapsApiKey,
  }) : _httpClient = httpClient ?? http.Client();

  /// Main entry point: accepts any pasted text containing a link, `geo:` URI,
  /// Plus Code, or coordinates in decimal/DM/DMS format.
  Future<LocationParseResult> parseInput(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return LocationParseResult.failure(
        'Please enter or paste a Google Maps link, coordinates, or Plus Code.',
      );
    }
    if (trimmed.length > 4096) {
      return LocationParseResult.failure(
        'Input is too long. Please paste a single link or coordinate pair.',
      );
    }

    // 1. Check for geo:lat,lng URI first.
    final geoMatch = RegExp(
      r'geo:\s*([^\s?#;]+)(?:\?([^\s#]+))?',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (geoMatch != null) {
      return _parseGeoUri(geoMatch);
    }

    // 2. Check for HTTP/HTTPS URL embedded anywhere in the text.
    final urlMatch = RegExp(
      r'https?://[^\s<>"]+',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (urlMatch != null) {
      String urlStr = urlMatch.group(0)!;
      // Strip trailing punctuation often included in chat messages.
      urlStr = urlStr.replaceAll(RegExp(r'[.,;)\]]+$'), '');
      return _parseUrl(urlStr);
    }

    // 3. Check for Open Location Code (Plus Code), e.g. "8J2VXMV6+4G" or "XMV6+4G".
    final plusResult = _tryParsePlusCode(trimmed);
    if (plusResult != null) {
      return plusResult;
    }

    // 4. Parse as coordinates text (DMS, DM, or decimal with/without N/S/E/W).
    return _parseCoordinateText(trimmed);
  }

  // ---------------------------------------------------------------------------
  // URL & Short-Link Resolution
  // ---------------------------------------------------------------------------

  static bool isAllowlistedHost(String host) {
    final h = host.toLowerCase().trim();
    if (h.isEmpty) return false;
    if (h == 'maps.app.goo.gl' ||
        h == 'goo.gl' ||
        h == 'consent.google.com' ||
        h == 'maps.apple.com' ||
        h == 'openstreetmap.org' ||
        h == 'www.openstreetmap.org' ||
        h == 'osm.org' ||
        h == 'waze.com' ||
        h == 'www.waze.com' ||
        h == 'ul.waze.com') {
      return true;
    }
    // google.com, www.google.com, maps.google.com, google.co.uk, google.com.pk, etc.
    if (RegExp(
      r'^(?:www\.|maps\.)?google\.(?:com|[a-z]{2}|co\.[a-z]{2}|com\.[a-z]{2})$',
    ).hasMatch(h)) {
      return true;
    }
    return false;
  }

  static bool _isShortLinkHost(Uri uri) {
    final h = uri.host.toLowerCase();
    if (h == 'maps.app.goo.gl') return true;
    if (h == 'goo.gl' && uri.path.toLowerCase().startsWith('/maps')) {
      return true;
    }
    return false;
  }

  Future<LocationParseResult> _parseUrl(String rawUrl) async {
    Uri? uri = Uri.tryParse(rawUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return LocationParseResult.failure('Invalid link format.');
    }

    if (uri.scheme.toLowerCase() != 'https') {
      return LocationParseResult.failure(
        'Only secure HTTPS map links are supported.',
      );
    }

    final hostLower = uri.host.toLowerCase();
    if (hostLower == 'g.co' && uri.path.toLowerCase().startsWith('/kgs')) {
      return LocationParseResult.failure(
        'g.co/kgs knowledge links are not supported. Open the place in Google Maps and share the map pin link or copy its coordinates.',
      );
    }

    if (!isAllowlistedHost(hostLower)) {
      return LocationParseResult.failure(
        'Unsupported link domain (${uri.host}). Please paste a Google Maps, Apple Maps, OpenStreetMap, or Waze link.',
      );
    }

    // Resolve short links (maps.app.goo.gl, goo.gl/maps)
    if (_isShortLinkHost(uri)) {
      final resolvedResult = await _resolveShortLink(uri);
      if (resolvedResult.error != null) {
        return LocationParseResult.failure(resolvedResult.error!);
      }
      uri = resolvedResult.uri!;
    }

    // Handle consent.google.com redirect wrapper once if present
    if (uri.host.toLowerCase() == 'consent.google.com') {
      final continueUrl = uri.queryParameters['continue'];
      if (continueUrl != null && continueUrl.isNotEmpty) {
        final unwrapped = Uri.tryParse(continueUrl);
        if (unwrapped != null &&
            unwrapped.scheme.toLowerCase() == 'https' &&
            isAllowlistedHost(unwrapped.host)) {
          uri = unwrapped;
        } else {
          return LocationParseResult.failure(
            'Could not unwrap Google consent redirect. Please copy the coordinates directly from Google Maps.',
          );
        }
      } else {
        return LocationParseResult.failure(
          'Google consent page blocked link resolution. Please copy the coordinates directly from Google Maps.',
        );
      }
    }

    return await _extractCoordinatesFromResolvedUri(uri);
  }

  Future<({Uri? uri, String? error})> _resolveShortLink(Uri initialUri) async {
    final now = DateTime.now();
    _recentResolutionTimestamps.removeWhere(
      (t) => now.difference(t) > const Duration(minutes: 1),
    );
    if (_recentResolutionTimestamps.length >= maxResolutionsPerMinute) {
      return (
        uri: null,
        error:
            'Too many link resolutions in a short period. Please wait a moment or paste coordinates directly.',
      );
    }
    _recentResolutionTimestamps.add(now);

    final deadline = DateTime.now().add(totalTimeout);
    final visited = <String>{initialUri.toString()};
    Uri current = initialUri;

    try {
      for (int hop = 0; hop < maxRedirects; hop++) {
        final remaining = deadline.difference(DateTime.now());
        if (remaining.isNegative) {
          return (
            uri: null,
            error:
                'Link resolution timed out. Check your internet connection or paste coordinates directly.',
          );
        }

        final req = http.Request('GET', current)
          ..followRedirects = false
          ..headers['User-Agent'] = 'CampusNavigator/1.0';

        final streamed = await _httpClient.send(req).timeout(remaining);
        final statusCode = streamed.statusCode;

        if (statusCode >= 300 && statusCode < 400) {
          final locHeader = streamed.headers['location'];
          if (locHeader == null || locHeader.trim().isEmpty) {
            return (
              uri: null,
              error: 'Short link redirect header was empty.',
            );
          }

          Uri nextUri = current.resolve(locHeader.trim());
          if (nextUri.scheme.toLowerCase() != 'https') {
            return (
              uri: null,
              error: 'Blocked insecure non-HTTPS redirect from short link.',
            );
          }
          if (!isAllowlistedHost(nextUri.host)) {
            return (
              uri: null,
              error:
                  'Blocked redirect to untrusted domain (${nextUri.host}).',
            );
          }

          // Unwrap consent.google.com if encountered mid-hop
          if (nextUri.host.toLowerCase() == 'consent.google.com') {
            final cont = nextUri.queryParameters['continue'];
            if (cont != null && cont.isNotEmpty) {
              final unwrapped = Uri.tryParse(cont);
              if (unwrapped != null &&
                  unwrapped.scheme.toLowerCase() == 'https' &&
                  isAllowlistedHost(unwrapped.host)) {
                nextUri = unwrapped;
              } else {
                return (
                  uri: null,
                  error: 'Could not unwrap Google consent redirect.',
                );
              }
            } else {
              return (
                uri: null,
                error: 'Google consent redirect blocked short link resolution.',
              );
            }
          }

          final nextStr = nextUri.toString();
          if (visited.contains(nextStr)) {
            return (
              uri: null,
              error: 'Redirect loop detected while resolving short link.',
            );
          }
          visited.add(nextStr);
          current = nextUri;

          // If the new URI is no longer a short link, we have our target URL!
          if (!_isShortLinkHost(current)) {
            return (uri: current, error: null);
          }
        } else if (statusCode >= 200 && statusCode < 300) {
          return (uri: current, error: null);
        } else {
          return (
            uri: null,
            error: 'Short link returned HTTP $statusCode.',
          );
        }
      }

      return (
        uri: null,
        error: 'Short link exceeded maximum redirect limit ($maxRedirects hops).',
      );
    } on TimeoutException {
      return (
        uri: null,
        error:
            'Link resolution timed out. Check your internet connection or paste coordinates directly.',
      );
    } catch (_) {
      return (
        uri: null,
        error:
            'Failed to resolve short link. Check your internet connection or paste the full link / coordinates.',
      );
    }
  }

  Future<LocationParseResult> _extractCoordinatesFromResolvedUri(Uri uri) async {
    final fullStr = Uri.decodeFull(uri.toString());
    final rawStr = uri.toString();
    final suggested = _extractSuggestedPlaceName(uri);

    // Check for /maps/dir/ multi-point directions links
    if (uri.path.toLowerCase().contains('/maps/dir/')) {
      final dirPoints = _extractDirectionsCandidates(uri, suggested);
      if (dirPoints.length >= 2) {
        return LocationParseResult.success(
          dirPoints.last,
          candidates: dirPoints,
        );
      } else if (dirPoints.length == 1) {
        return LocationParseResult.success(dirPoints.first);
      }
    }

    // Precedence (a): !3d<lat>!4d<lng> (actual place pin in Google Maps data)
    final pinMatches = RegExp(
      r'!3d([+-]?\d+(?:\.\d+)?)!4d([+-]?\d+(?:\.\d+)?)',
    ).allMatches(rawStr).toList();
    if (pinMatches.isNotEmpty) {
      // In Google Maps place URLs, the last !3d..!4d.. pair is the selected place pin.
      final lastPin = pinMatches.last;
      final lat = double.tryParse(lastPin.group(1)!);
      final lng = double.tryParse(lastPin.group(2)!);
      if (lat != null && lng != null) {
        return _buildPointResult(
          rawLat: lat,
          rawLng: lng,
          source: CaptureSource.mapsLink,
          suggestedName: suggested,
        );
      }
    }

    // Precedence (b): ?q= / query= / ll= / sll= / destination= / daddr= / saddr= containing lat,lng
    const queryCoordKeys = <String>[
      'q',
      'query',
      'll',
      'sll',
      'destination',
      'daddr',
      'saddr',
    ];
    for (final key in queryCoordKeys) {
      final val = uri.queryParameters[key];
      if (val != null && val.trim().isNotEmpty) {
        final pair = _extractLatLngPairFromQueryValue(val);
        if (pair != null) {
          final labelInParam = _extractParenLabel(val) ?? suggested;
          return _buildPointResult(
            rawLat: pair.$1,
            rawLng: pair.$2,
            source: CaptureSource.mapsLink,
            suggestedName: labelInParam,
          );
        }
        // Check if query value is a Plus Code (e.g. ?q=8J2VXMV6+4G)
        final plusInQuery = _tryParsePlusCode(val);
        if (plusInQuery != null && plusInQuery.isSuccess) {
          return plusInQuery;
        }
      }
    }

    // Precedence (d1): OpenStreetMap ?mlat=..&mlon=..
    final mlat = uri.queryParameters['mlat'];
    final mlon = uri.queryParameters['mlon'] ?? uri.queryParameters['mlng'];
    if (mlat != null && mlon != null) {
      final lat = double.tryParse(mlat.trim());
      final lng = double.tryParse(mlon.trim());
      if (lat != null && lng != null) {
        return _buildPointResult(
          rawLat: lat,
          rawLng: lng,
          source: CaptureSource.mapsLink,
          suggestedName: suggested,
        );
      }
    }

    // Precedence (d2): OpenStreetMap #map=zoom/lat/lng
    if (uri.fragment.isNotEmpty) {
      final osmFrag = RegExp(
        r'map=\d+(?:\.\d+)?/([+-]?\d+(?:\.\d+)?)/([+-]?\d+(?:\.\d+)?)',
      ).firstMatch(uri.fragment);
      if (osmFrag != null) {
        final lat = double.tryParse(osmFrag.group(1)!);
        final lng = double.tryParse(osmFrag.group(2)!);
        if (lat != null && lng != null) {
          return _buildPointResult(
            rawLat: lat,
            rawLng: lng,
            source: CaptureSource.mapsLink,
            suggestedName: suggested,
          );
        }
      }
    }

    // Precedence (c): @lat,lng,zoomz (map center — less exact, adds warning!)
    final atMatch = RegExp(
      r'@([+-]?\d+\.\d+),([+-]?\d+\.\d+)',
    ).firstMatch(fullStr);
    if (atMatch != null) {
      final lat = double.tryParse(atMatch.group(1)!);
      final lng = double.tryParse(atMatch.group(2)!);
      if (lat != null && lng != null) {
        return _buildPointResult(
          rawLat: lat,
          rawLng: lng,
          source: CaptureSource.mapsLink,
          suggestedName: suggested,
          extraWarnings: const <String>['Map center used; verify the pin'],
        );
      }
    }

    // Precedence (d3): center=lat,lng query parameter
    final centerVal = uri.queryParameters['center'];
    if (centerVal != null && centerVal.trim().isNotEmpty) {
      final pair = _extractLatLngPairFromQueryValue(centerVal);
      if (pair != null) {
        return _buildPointResult(
          rawLat: pair.$1,
          rawLng: pair.$2,
          source: CaptureSource.mapsLink,
          suggestedName: suggested,
          extraWarnings: const <String>['Map center used; verify the pin'],
        );
      }
    }

    // Optional fallback: if a Google Maps API key is configured and we have a
    // suggested place name from the link, geocode it via Google Geocoding API!
    if (googleMapsApiKey.trim().isNotEmpty &&
        suggested != null &&
        suggested.trim().isNotEmpty) {
      final geocoded = await _tryGeocodePlaceName(suggested);
      if (geocoded != null) {
        return geocoded;
      }
    }

    // If it's a valid map link but has no coordinates (e.g., ?cid=..., /place/Name without @ or !3d)
    return LocationParseResult.failure(kNoCoordinatesInLinkError);
  }

  Future<LocationParseResult?> _tryGeocodePlaceName(String placeName) async {
    try {
      final geocodeUri = Uri.https(
        'maps.googleapis.com',
        '/maps/api/geocode/json',
        <String, String>{
          'address': placeName,
          'bounds':
              '${campusCenter.latitude - 0.05},${campusCenter.longitude - 0.05}|'
              '${campusCenter.latitude + 0.05},${campusCenter.longitude + 0.05}',
          'key': googleMapsApiKey.trim(),
        },
      );
      final res = await _httpClient.get(geocodeUri).timeout(totalTimeout);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final results = data['results'];
        if (results is List && results.isNotEmpty) {
          final first = results.first as Map<String, dynamic>;
          final loc =
              ((first['geometry'] as Map?)?['location']) as Map<String, dynamic>?;
          final lat = (loc?['lat'] as num?)?.toDouble();
          final lng = (loc?['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            return _buildPointResult(
              rawLat: lat,
              rawLng: lng,
              source: CaptureSource.mapsLink,
              suggestedName: placeName,
              extraWarnings: const <String>[
                'Resolved from place name via Google Geocoding API; verify pin on map',
              ],
            );
          }
        }
      }
    } catch (_) {}
    return null;
  }

  List<CapturedPoint> _extractDirectionsCandidates(
    Uri uri,
    String? baseSuggested,
  ) {
    final candidates = <CapturedPoint>[];
    final segments = uri.pathSegments;
    final dirIdx = segments.indexWhere((s) => s.toLowerCase() == 'dir');
    if (dirIdx >= 0) {
      for (int i = dirIdx + 1; i < segments.length; i++) {
        final seg = Uri.decodeComponent(segments[i]).trim();
        if (seg.isEmpty || seg.startsWith('@') || seg.startsWith('data=')) {
          continue;
        }
        final pair = _extractLatLngPairFromQueryValue(seg);
        if (pair != null) {
          final res = _buildPointResult(
            rawLat: pair.$1,
            rawLng: pair.$2,
            source: CaptureSource.mapsLink,
            suggestedName: baseSuggested ?? 'Directions Point ${candidates.length + 1}',
            extraWarnings: const <String>[
              'Directions link contains multiple points; verify selected point',
            ],
          );
          if (res.point != null) {
            candidates.add(res.point!);
          }
        }
      }
    }

    // Also inspect !1d<lng>!2d<lat> or !3d<lat>!4d<lng> pairs in data
    final raw = uri.toString();
    for (final m in RegExp(
      r'!3d([+-]?\d+(?:\.\d+)?)!4d([+-]?\d+(?:\.\d+)?)',
    ).allMatches(raw)) {
      final lat = double.tryParse(m.group(1)!);
      final lng = double.tryParse(m.group(2)!);
      if (lat != null && lng != null) {
        final res = _buildPointResult(
          rawLat: lat,
          rawLng: lng,
          source: CaptureSource.mapsLink,
          suggestedName: baseSuggested,
          extraWarnings: const <String>[
            'Directions link contains multiple points; verify selected point',
          ],
        );
        if (res.point != null &&
            !candidates.any(
              (c) =>
                  (c.lat - res.point!.lat).abs() < 1e-6 &&
                  (c.lng - res.point!.lng).abs() < 1e-6,
            )) {
          candidates.add(res.point!);
        }
      }
    }

    return candidates;
  }

  (double, double)? _extractLatLngPairFromQueryValue(String value) {
    final cleaned = value.trim();
    final match = RegExp(
      r'(?:^ loc:|loc:|^)\s*([+-]?\d+\.\d+)\s*[,\s]\s*([+-]?\d+\.\d+)',
      caseSensitive: false,
    ).firstMatch(cleaned);
    if (match != null) {
      final a = double.tryParse(match.group(1)!);
      final b = double.tryParse(match.group(2)!);
      if (a != null && b != null) return (a, b);
    }
    return null;
  }

  String? _extractParenLabel(String value) {
    final m = RegExp(r'\(([^()]+)\)').firstMatch(value);
    if (m != null) {
      return sanitizeSuggestedName(m.group(1)!);
    }
    return null;
  }

  String? _extractSuggestedPlaceName(Uri uri) {
    final segments = uri.pathSegments;
    for (int i = 0; i < segments.length - 1; i++) {
      if (segments[i].toLowerCase() == 'place') {
        final rawName = segments[i + 1];
        if (!rawName.startsWith('@') && !rawName.startsWith('data=')) {
          final sanitized = sanitizeSuggestedName(rawName);
          if (sanitized != null) return sanitized;
        }
      }
    }
    for (final key in const <String>['q', 'query']) {
      final v = uri.queryParameters[key];
      if (v != null && v.trim().isNotEmpty) {
        if (_extractLatLngPairFromQueryValue(v) == null) {
          final sanitized = sanitizeSuggestedName(v);
          if (sanitized != null) return sanitized;
        }
      }
    }
    return null;
  }

  /// URL-decodes, converts `+` to space, strips control characters and HTML tags,
  /// rejects pure numeric/coordinate strings, and truncates to max 100 chars.
  static String? sanitizeSuggestedName(String raw) {
    String decoded = raw.replaceAll('+', ' ');
    try {
      decoded = Uri.decodeComponent(decoded);
    } catch (_) {}

    // Remove control chars and tags
    decoded = decoded
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]'), ' ')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (decoded.isEmpty) return null;
    // Do not suggest raw coordinates as a place name
    if (RegExp(r'^[+-]?\d+(?:\.\d+)?\s*[,\s]\s*[+-]?\d+(?:\.\d+)?$')
        .hasMatch(decoded)) {
      return null;
    }

    if (decoded.length > 100) {
      decoded = decoded.substring(0, 100).trim();
    }
    return decoded.isEmpty ? null : decoded;
  }

  // ---------------------------------------------------------------------------
  // geo: URI Parsing
  // ---------------------------------------------------------------------------

  LocationParseResult _parseGeoUri(RegExpMatch geoMatch) {
    final coordsPart = geoMatch.group(1) ?? '';
    final queryPart = geoMatch.group(2) ?? '';

    String? suggested;
    if (queryPart.isNotEmpty) {
      try {
        final qParams = Uri.splitQueryString(queryPart);
        final qVal = qParams['q'];
        if (qVal != null) {
          final pair = _extractLatLngPairFromQueryValue(qVal);
          suggested = _extractParenLabel(qVal) ?? sanitizeSuggestedName(qVal);
          if (pair != null) {
            return _buildPointResult(
              rawLat: pair.$1,
              rawLng: pair.$2,
              source: CaptureSource.coordinates,
              suggestedName: suggested,
            );
          }
        }
      } catch (_) {}
    }

    final parts = coordsPart.split(',');
    if (parts.length >= 2) {
      final lat = double.tryParse(parts[0].trim());
      final lng = double.tryParse(parts[1].trim());
      if (lat != null && lng != null) {
        return _buildPointResult(
          rawLat: lat,
          rawLng: lng,
          source: CaptureSource.coordinates,
          suggestedName: suggested,
        );
      }
    }

    return LocationParseResult.failure('Invalid geo: URI coordinates.');
  }

  // ---------------------------------------------------------------------------
  // Plus Code (Open Location Code) Decoder — Full & Short Codes (P1)
  // ---------------------------------------------------------------------------

  static const String _olcAlphabet = '23456789CFGHJMPQRVWX';

  LocationParseResult? _tryParsePlusCode(String input) {
    // Match the first token that looks like a Plus Code (contains '+')
    final match = RegExp(
      r'(?:^|\s)([23456789CFGHJMPQRVWX]{4,8}\+[23456789CFGHJMPQRVWX]{2,5})(?=\s|$|,)',
      caseSensitive: false,
    ).firstMatch(input);
    if (match == null) return null;

    final rawCode = match.group(1)!.toUpperCase();
    final plusIdx = rawCode.indexOf('+');
    if (plusIdx < 4 || plusIdx > 8 || plusIdx.isOdd) return null;

    String fullCode = rawCode;
    final warnings = <String>[];

    // If short code (prefix < 8 chars), recover full code using campusCenter!
    if (plusIdx < 8) {
      fullCode = _recoverNearestFullPlusCode(
        rawCode,
        campusCenter.latitude,
        campusCenter.longitude,
      );
      warnings.add('Short Plus Code recovered relative to campus center');
    }

    final decoded = _decodeFullPlusCode(fullCode);
    if (decoded == null) return null;

    return _buildPointResult(
      rawLat: decoded.latitude,
      rawLng: decoded.longitude,
      source: CaptureSource.plusCode,
      extraWarnings: warnings,
    );
  }

  static String _encodePlusCodePrefix(double lat, double lng, int prefixLen) {
    double adjLat = (lat + 90.0).clamp(0.0, 179.999999);
    double adjLng = (lng + 180.0).clamp(0.0, 359.999999);
    final sb = StringBuffer();
    double latPlace = 400.0;
    double lngPlace = 400.0;

    for (int pair = 0; pair < prefixLen ~/ 2; pair++) {
      latPlace /= 20.0;
      lngPlace /= 20.0;
      final latDigit = (adjLat / latPlace).floor().clamp(0, 19);
      final lngDigit = (adjLng / lngPlace).floor().clamp(0, 19);
      adjLat -= latDigit * latPlace;
      adjLng -= lngDigit * lngPlace;
      sb.write(_olcAlphabet[latDigit]);
      sb.write(_olcAlphabet[lngDigit]);
    }
    return sb.toString();
  }

  static String _recoverNearestFullPlusCode(
    String shortCode,
    double refLat,
    double refLng,
  ) {
    final plusIdx = shortCode.indexOf('+');
    final paddingLen = 8 - plusIdx;
    final resolution = math.pow(20.0, 2 - (paddingLen ~/ 2)).toDouble();
    final halfRes = resolution / 2.0;

    final prefix = _encodePlusCodePrefix(refLat, refLng, paddingLen);
    final candidate = '$prefix$shortCode';
    final decoded = _decodeFullPlusCode(candidate);
    if (decoded == null) return candidate;

    double bestLat = decoded.latitude;
    double bestLng = decoded.longitude;

    if (refLat - bestLat > halfRes && bestLat + resolution <= 90.0) {
      bestLat += resolution;
    } else if (bestLat - refLat > halfRes && bestLat - resolution >= -90.0) {
      bestLat -= resolution;
    }

    if (refLng - bestLng > halfRes) {
      bestLng += resolution;
      if (bestLng > 180.0) bestLng -= 360.0;
    } else if (bestLng - refLng > halfRes) {
      bestLng -= resolution;
      if (bestLng < -180.0) bestLng += 360.0;
    }

    final adjustedPrefix = _encodePlusCodePrefix(bestLat, bestLng, paddingLen);
    return '$adjustedPrefix$shortCode';
  }

  static LatLng? _decodeFullPlusCode(String code) {
    final cleaned = code.replaceAll('+', '').toUpperCase();
    if (cleaned.length < 10) return null;

    double lat = -90.0;
    double lng = -180.0;
    double latPlace = 400.0;
    double lngPlace = 400.0;

    final pairDigits = math.min(cleaned.length, 10);
    for (int i = 0; i < pairDigits; i += 2) {
      latPlace /= 20.0;
      lngPlace /= 20.0;
      final latVal = _olcAlphabet.indexOf(cleaned[i]);
      final lngVal = _olcAlphabet.indexOf(cleaned[i + 1]);
      if (latVal < 0 || lngVal < 0) return null;
      lat += latVal * latPlace;
      lng += lngVal * lngPlace;
    }

    // Extra grid refinement digits beyond 10
    for (int i = 10; i < cleaned.length; i++) {
      latPlace /= 5.0;
      lngPlace /= 4.0;
      final val = _olcAlphabet.indexOf(cleaned[i]);
      if (val < 0) return null;
      final row = val ~/ 4;
      final col = val % 4;
      lat += row * latPlace;
      lng += col * lngPlace;
    }

    return LatLng(lat + latPlace / 2.0, lng + lngPlace / 2.0);
  }

  // ---------------------------------------------------------------------------
  // Coordinate Text Parsing (DMS, DM, Decimal, Hemisphere, Swapped Detection)
  // ---------------------------------------------------------------------------

  LocationParseResult _parseCoordinateText(String text) {
    // 1. Try DMS / DM with degree symbols (° º) or minutes/seconds (' ′ " ″)
    if (RegExp(r"""[°º'′"″]""").hasMatch(text)) {
      final dmsRes = _tryParseDmsOrDm(text);
      if (dmsRes != null) return dmsRes;
    }

    // 2. Try decimal coordinates with optional N/S/E/W hemisphere letters
    // Strip wrapping parentheses/brackets
    final stripped = text
        .replaceAll(RegExp(r'^[\s(\[\{]+|[\s)\]\}.]+$'), '')
        .trim();

    final hemiRegex = RegExp(
      r'^([NSEW])?\s*([+-]?\d+(?:\.\d+)?)\s*°?\s*([NSEW])?'
      r'(?:\s*[,;\s]\s*|\s+)'
      r'([NSEW])?\s*([+-]?\d+(?:\.\d+)?)\s*°?\s*([NSEW])?$',
      caseSensitive: false,
    );
    final match = hemiRegex.firstMatch(stripped);
    if (match == null) {
      return LocationParseResult.failure(
        'Could not parse coordinates. Use decimal (e.g. "33.6844, 73.0479") or DMS (e.g. 33°41\'03.8"N 73°02\'52.4"E).',
      );
    }

    final h1 = (match.group(1) ?? match.group(3) ?? '').toUpperCase();
    final v1 = double.tryParse(match.group(2)!);
    final h2 = (match.group(4) ?? match.group(6) ?? '').toUpperCase();
    final v2 = double.tryParse(match.group(5)!);

    if (v1 == null || v2 == null || v1.isNaN || v2.isNaN) {
      return LocationParseResult.failure('Invalid numeric coordinates.');
    }

    // Reject impossible hemisphere combinations (e.g. N and S together, or E and W together)
    if ((h1 == 'N' || h1 == 'S') && (h2 == 'N' || h2 == 'S')) {
      return LocationParseResult.failure(
        'Both values specify latitude (N/S). Please provide one latitude and one longitude.',
      );
    }
    if ((h1 == 'E' || h1 == 'W') && (h2 == 'E' || h2 == 'W')) {
      return LocationParseResult.failure(
        'Both values specify longitude (E/W). Please provide one latitude and one longitude.',
      );
    }

    double first = v1;
    double second = v2;
    if (h1 == 'S' || h1 == 'W') first = -first.abs();
    if (h1 == 'N' || h1 == 'E') first = first.abs();
    if (h2 == 'S' || h2 == 'W') second = -second.abs();
    if (h2 == 'N' || h2 == 'E') second = second.abs();

    final warnings = <String>[];
    if ((h1 == 'E' || h1 == 'W') || (h2 == 'N' || h2 == 'S')) {
      final tmp = first;
      first = second;
      second = tmp;
      warnings.add('Latitude/longitude may be swapped');
    }

    return _buildPointResult(
      rawLat: first,
      rawLng: second,
      source: CaptureSource.coordinates,
      extraWarnings: warnings,
      hasExplicitHemisphere: h1.isNotEmpty || h2.isNotEmpty,
    );
  }

  LocationParseResult? _tryParseDmsOrDm(String text) {
    final compRegex = RegExp(
      r"""([NSEW])?\s*([+-]?\d+(?:\.\d+)?)\s*[°º]\s*(?:(\d+(?:\.\d+)?)\s*['′’]\s*)?(?:(\d+(?:\.\d+)?)\s*(?:["″”]|''))?\s*([NSEW])?""",
      caseSensitive: false,
    );
    final matches = compRegex.allMatches(text).toList();
    if (matches.length != 2) {
      return LocationParseResult.failure(
        'Invalid DMS/DM coordinate format. Expected two coordinates (latitude and longitude).',
      );
    }

    double? evalPart(RegExpMatch m) {
      final deg = double.tryParse(m.group(2)!);
      final min = m.group(3) != null ? double.tryParse(m.group(3)!) : 0.0;
      final sec = m.group(4) != null ? double.tryParse(m.group(4)!) : 0.0;
      if (deg == null || min == null || sec == null) return null;
      if (min < 0 || min >= 60.0 || sec < 0 || sec >= 60.0) return null;
      final sign = deg < 0 ? -1.0 : 1.0;
      double val = sign * (deg.abs() + (min / 60.0) + (sec / 3600.0));
      final hemi = (m.group(1) ?? m.group(5) ?? '').toUpperCase();
      if (hemi == 'S' || hemi == 'W') val = -val.abs();
      if (hemi == 'N' || hemi == 'E') val = val.abs();
      return val;
    }

    final c1 = evalPart(matches[0]);
    final c2 = evalPart(matches[1]);
    if (c1 == null || c2 == null) {
      return LocationParseResult.failure(
        'Minutes and seconds in DMS coordinates must be between 0 and 59.99.',
      );
    }

    final h1 = (matches[0].group(1) ?? matches[0].group(5) ?? '').toUpperCase();
    final h2 = (matches[1].group(1) ?? matches[1].group(5) ?? '').toUpperCase();
    double lat = c1;
    double lng = c2;
    final warnings = <String>[];

    if ((h1 == 'E' || h1 == 'W') || (h2 == 'N' || h2 == 'S')) {
      lat = c2;
      lng = c1;
      warnings.add('Latitude/longitude may be swapped');
    }

    return _buildPointResult(
      rawLat: lat,
      rawLng: lng,
      source: CaptureSource.coordinates,
      extraWarnings: warnings,
      hasExplicitHemisphere: h1.isNotEmpty || h2.isNotEmpty,
    );
  }

  LocationParseResult _buildPointResult({
    required double rawLat,
    required double rawLng,
    required CaptureSource source,
    String? suggestedName,
    List<String> extraWarnings = const <String>[],
    bool hasExplicitHemisphere = false,
  }) {
    if (rawLat.isNaN ||
        rawLng.isNaN ||
        rawLat.isInfinite ||
        rawLng.isInfinite) {
      return LocationParseResult.failure('Coordinates cannot be NaN/infinite.');
    }

    double lat = rawLat;
    double lng = rawLng;
    final warnings = <String>[...extraWarnings];

    // Check for out-of-range or swapped coordinates:
    // If lat is outside [-90, 90] (e.g. 72.7511, 33.7715 doesn't trigger >90,
    // OR 120.5, 33.7 triggers >90), check both >90 AND campus proximity heuristic!
    if (lat.abs() > 90.0 && lat.abs() <= 180.0 && lng.abs() <= 90.0) {
      final tmp = lat;
      lat = lng;
      lng = tmp;
      if (!warnings.contains('Latitude/longitude may be swapped')) {
        warnings.add('Latitude/longitude may be swapped');
      }
    } else if (!hasExplicitHemisphere &&
        source == CaptureSource.coordinates &&
        lat.abs() <= 90.0 &&
        lng.abs() <= 90.0) {
      // Heuristic: if (lat, lng) is > 1000 km from campusCenter, but (lng, lat)
      // is within 350 km of campusCenter (e.g. "72.7511, 33.7715"), treat as swapped!
      final distAsIs =
          GeoUtils.haversineDistance(campusCenter, LatLng(lat, lng));
      final distSwapped =
          GeoUtils.haversineDistance(campusCenter, LatLng(lng, lat));
      if (distAsIs > 1000000.0 && distSwapped <= 350000.0) {
        final tmp = lat;
        lat = lng;
        lng = tmp;
        if (!warnings.contains('Latitude/longitude may be swapped')) {
          warnings.add('Latitude/longitude may be swapped');
        }
      }
    }

    if (lat < -90.0 || lat > 90.0 || lng < -180.0 || lng > 180.0) {
      return LocationParseResult.failure(
        'Coordinates out of range. Latitude must be between -90 and 90, and longitude between -180 and 180.',
      );
    }

    final distFromCampus =
        GeoUtils.haversineDistance(campusCenter, LatLng(lat, lng));
    if (distFromCampus > kCampusWarnRadiusM) {
      final km = (distFromCampus / 1000.0).toStringAsFixed(1);
      warnings.add('Looks $km km from campus');
    }

    return LocationParseResult.success(
      CapturedPoint(
        lat: lat,
        lng: lng,
        source: source,
        samples: 1,
        suggestedName: suggestedName,
        warnings: warnings,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // P2: Bulk CSV Import Parser (name,section,lat,lng,building,floor,room,description)
  // ---------------------------------------------------------------------------

  static List<BulkLocationRow> parseCsvLocations(String csvContent) {
    final lines = csvContent
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) return const <BulkLocationRow>[];

    final rows = <BulkLocationRow>[];
    int startIdx = 0;
    final firstLower = lines.first.toLowerCase();
    if (firstLower.startsWith('name,') || firstLower.contains(',section,')) {
      startIdx = 1;
    }

    for (int i = startIdx; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i]);
      final rowNum = i + 1;
      if (cols.length < 4) {
        rows.add(
          BulkLocationRow(
            rowNumber: rowNum,
            name: cols.isNotEmpty ? cols[0] : '',
            sectionName: cols.length > 1 ? cols[1] : '',
            error: 'Expected at least 4 columns: name,section,lat,lng',
          ),
        );
        continue;
      }

      final name = cols[0].trim();
      final section = cols[1].trim();
      final lat = double.tryParse(cols[2].trim());
      final lng = double.tryParse(cols[3].trim());
      final building = cols.length > 4 && cols[4].trim().isNotEmpty
          ? cols[4].trim()
          : null;
      final floor = cols.length > 5 && cols[5].trim().isNotEmpty
          ? cols[5].trim()
          : null;
      final room = cols.length > 6 && cols[6].trim().isNotEmpty
          ? cols[6].trim()
          : null;
      final desc = cols.length > 7 && cols[7].trim().isNotEmpty
          ? cols[7].trim()
          : null;

      String? err;
      if (name.isEmpty || name.length > 100) {
        err = 'Name must be 1–100 characters';
      } else if (section.isEmpty) {
        err = 'Section is required';
      } else if (lat == null || lat < -90 || lat > 90) {
        err = 'Invalid latitude';
      } else if (lng == null || lng < -180 || lng > 180) {
        err = 'Invalid longitude';
      } else if (desc != null && desc.length > 1000) {
        err = 'Description exceeds 1000 characters';
      }

      rows.add(
        BulkLocationRow(
          rowNumber: rowNum,
          name: name,
          sectionName: section,
          lat: lat,
          lng: lng,
          building: building,
          floor: floor,
          roomNumber: room,
          description: desc,
          error: err,
        ),
      );
    }

    return rows;
  }

  static List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final sb = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          sb.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        result.add(sb.toString());
        sb.clear();
      } else {
        sb.write(ch);
      }
    }
    result.add(sb.toString());
    return result;
  }
}
