import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/rewards_api.dart';

typedef RewardsState = ({
  RewardsSummary? summary,
  List<RewardActivity> activity,
  bool busy,
  String? error,
});

class RewardsCubit extends Cubit<RewardsState> {
  RewardsCubit(this.api)
    : super((summary: null, activity: const [], busy: false, error: null));

  final RewardsApi api;

  Future<void> refresh() => _request(api.load);

  Future<void> apply(String code) => _request(() => api.apply(code));

  Future<void> more() async {
    final offset = state.summary?.nextActivityOffset;
    if (offset != null) await _request(() => api.load(offset), append: true);
  }

  Future<void> _request(
    Future<RewardsSummary> Function() action, {
    bool append = false,
  }) async {
    if (state.busy) return;
    emit((
      summary: state.summary,
      activity: state.activity,
      busy: true,
      error: null,
    ));
    try {
      final result = await action();
      if (isClosed) return;
      emit((
        summary: result,
        activity: List.unmodifiable([
          if (append) ...state.activity,
          ...result.activity,
        ]),
        busy: false,
        error: null,
      ));
    } catch (error) {
      if (isClosed) return;
      var message = 'Could not update rewards. Please try again.';
      if (error is DioException &&
          [400, 409].contains(error.response?.statusCode)) {
        final body = error.response?.data;
        final details = body is Map ? body['error'] : null;
        if (details is Map && details['message'] is String) {
          message = details['message'] as String;
        }
      }
      emit((
        summary: state.summary,
        activity: state.activity,
        busy: false,
        error: message,
      ));
    }
  }
}
