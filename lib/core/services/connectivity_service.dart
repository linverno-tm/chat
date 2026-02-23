import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectivityService {
  Stream<bool> watchIsOnline() {
    return Connectivity().onConnectivityChanged.map((results) {
      return !results.contains(ConnectivityResult.none);
    });
  }
}
