import 'package:flutter/services.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:flutter/foundation.dart';

Future<String?> getFCMToken() async {
  try {
    final serviceAccountJson = await rootBundle.loadString('assets/service_account.json');
    final accountCredentials = ServiceAccountCredentials.fromJson(serviceAccountJson);
    final scopes = ['https://www.googleapis.com/auth/firebase.messaging'];
    final authClient = await clientViaServiceAccount(accountCredentials, scopes);
    final token = authClient.credentials.accessToken.data;
    authClient.close();
    return token;
  } catch (e) {
    debugPrint("Missing or invalid service_account.json: $e");
    return null;
  }
}
