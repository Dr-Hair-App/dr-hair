import 'package:dio/dio.dart';
import 'package:dr_hair/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test(
    'converts direct profile API image input to WebP before upload',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.drhair.local'));
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final form = options.data as FormData;
            expect(form.files.single.key, 'profile');
            expect(form.files.single.value.filename, 'profile.webp');
            handler.resolve(
              Response(
                requestOptions: options,
                statusCode: 200,
                data: const {'status': 'success', 'data': {}},
              ),
            );
          },
        ),
      );

      await AuthRemoteDataSource(dio: dio).updateProfile(
        token: 'test-token',
        profilePhotoBytes: img.encodePng(img.Image(width: 2, height: 2)),
        profilePhotoFilename: 'profile.png',
      );
    },
  );
}
