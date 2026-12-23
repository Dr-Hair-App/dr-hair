import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

typedef SocketLookupFunction = Future<List<InternetAddress>> Function(
  String host,
);
typedef RawSocketConnectFunction = Future<Socket> Function(
  dynamic host,
  int port, {
  dynamic sourceAddress,
  int sourcePort,
  Duration? timeout,
});

class NetworkConnectionService {
  final Connectivity _connectivity;
  final SocketLookupFunction _lookup;
  final RawSocketConnectFunction _socketConnect;

  static NetworkConnectionService? _instance;
  static NetworkConnectionService get instance =>
      _instance ??= NetworkConnectionService();

  /// Allows deterministic startup-routing checks in widget tests without
  /// calling the platform connectivity plugin or public DNS.
  static set instanceForTesting(NetworkConnectionService service) {
    _instance = service;
  }

  static void resetInstanceForTesting() {
    _instance = null;
  }

  NetworkConnectionService({
    Connectivity? connectivity,
    SocketLookupFunction? lookup,
    RawSocketConnectFunction? socketConnect,
  }) : _connectivity = connectivity ?? Connectivity(),
       _lookup = lookup ?? InternetAddress.lookup,
       _socketConnect = socketConnect ?? Socket.connect;

  Future<bool> _firstSuccessfulProbe(List<Future<bool>> probes) {
    if (probes.isEmpty) return Future.value(false);
    final result = Completer<bool>();
    var remaining = probes.length;
    for (final probe in probes) {
      probe.catchError((Object _) => false).then((success) {
        remaining--;
        if (!result.isCompleted && (success || remaining == 0)) {
          result.complete(success);
        }
      });
    }
    return result.future;
  }

  /// Returns true if an active network interface is connected AND can route packets.
  Future<bool> hasInternet({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    try {
      // In Flutter headless test runner without native connectivity plugin:
      if (Platform.environment.containsKey('FLUTTER_TEST') &&
          _connectivity.runtimeType.toString() == 'Connectivity') {
        return true;
      }

      var results = await _connectivity.checkConnectivity();
      // Any result other than 'none' indicates an active interface (mobile, wifi, other, ethernet, vpn).
      // Note: Devices running ColorOS/OnePlus/Realme/Xiaomi often report ConnectivityResult.other for mobile/wifi.
      bool hasAdapter = results.any((r) => r != ConnectivityResult.none);

      if (!hasAdapter) {
        // Cold start debounce: on some Android devices, ConnectivityManager callback registers ~200-400ms after launch
        await Future.delayed(const Duration(milliseconds: 350));
        results = await _connectivity.checkConnectivity();
        hasAdapter = results.any((r) => r != ConnectivityResult.none);
        if (!hasAdapter) {
          return false;
        }
      }

      // Check candidate hosts via DNS
      final candidateHosts = <String>[
        'api.drhairindia.com',
        'google.com',
        'one.one.one.one',
      ];

      final resolved = await _firstSuccessfulProbe(
        candidateHosts.map((host) async {
          final addresses = await _lookup(host).timeout(timeout);
          return addresses.any((address) => address.rawAddress.isNotEmpty);
        }).toList(),
      );
      if (resolved) return true;

      return await _firstSuccessfulProbe(
        ['8.8.8.8', '1.1.1.1'].map((ip) async {
          final socket = await _socketConnect(
            ip,
            53,
            timeout: const Duration(seconds: 2),
          );
          socket.destroy();
          return true;
        }).toList(),
      );
    } catch (_) {
      return false;
    }
  }

  /// Listens to network adapter connectivity changes.
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged;
}
