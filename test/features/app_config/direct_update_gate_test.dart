import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:dr_hair/core/network/dio_client.dart';
import 'package:dr_hair/features/app_config/presentation/widgets/direct_update_gate.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.status);
  final String status;
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) async {
    if (status == 'offline') {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    final release = {
      'id': 'release-3',
      'packageId': 'com.drhair',
      'versionName': '1.0.2',
      'versionCode': 3,
      'minSdk': 24,
      'sizeBytes': 100,
      'sha256': 'a' * 64,
      'signerSha256': 'b' * 64,
      'releaseNotes': 'Reliability improvements',
    };
    return ResponseBody.fromString(
      jsonEncode({
        'status': 'success',
        'data': {'status': status, 'release': release},
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.drhair.app/android_update');
  setUp(() {
    PackageInfo.setMockInitialValues(
      appName: 'Dr Hair',
      packageName: 'com.drhair',
      version: '1.0.1',
      buildNumber: '2',
      buildSignature: '',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => call.method == 'androidSdk' ? 24 : null,
        );
  });
  tearDown(() {
    DioClient.mockAdapter = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('optional update can be dismissed', (tester) async {
    DioClient.mockAdapter = _Adapter('optional');
    await tester.pumpWidget(
      const MaterialApp(
        home: DirectUpdateGate(child: Scaffold(body: Text('Home screen'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsOneWidget);
    expect(find.text('Reliability improvements'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsNothing);
    expect(find.text('Home screen'), findsOneWidget);
  });

  testWidgets('required update does not offer dismissal', (tester) async {
    DioClient.mockAdapter = _Adapter('required');
    await tester.pumpWidget(
      const MaterialApp(
        home: DirectUpdateGate(child: Scaffold(body: Text('Home screen'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
  });

  testWidgets('manual check brings back a dismissed update', (tester) async {
    DioClient.mockAdapter = _Adapter('optional');
    await tester.pumpWidget(
      MaterialApp(
        home: DirectUpdateGate(
          child: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => DirectUpdateGate.checkFromProfile(context),
                child: const Text('Check for updates'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsNothing);
    await tester.tap(find.text('Check for updates'));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsOneWidget);
  });

  testWidgets('offline update check keeps the app available', (tester) async {
    DioClient.mockAdapter = _Adapter('offline');
    await tester.pumpWidget(
      const MaterialApp(
        home: DirectUpdateGate(child: Scaffold(body: Text('Home screen'))),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Home screen'), findsOneWidget);
    expect(find.text('Update required'), findsNothing);
  });
}
