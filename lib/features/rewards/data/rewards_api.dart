import 'package:dio/dio.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/network/dio_client.dart';

class RewardsApi {
  RewardsApi({Dio? dio})
    : _dio = dio ?? DioClient(enableDebugLogging: false).dio;

  final Dio _dio;

  Future<RewardsSummary> load([int offset = 0]) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.patientRewards,
      queryParameters: {'offset': offset},
      options: Options(extra: {'silent': true}),
    );
    return RewardsSummary.fromJson(
      response.data!['data'] as Map<String, dynamic>,
    );
  }

  Future<RewardsSummary> apply(String code) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.patientReferral,
      data: {'code': code},
      options: Options(extra: {'silent': true}),
    );
    return RewardsSummary.fromJson(
      response.data!['data'] as Map<String, dynamic>,
    );
  }

  static const _wallet = '${ApiEndpoints.patientRewards}/wallet';

  Future<WalletSnapshot> wallet({
    int offset = 0,
    String direction = 'all',
  }) async {
    final response = await _dio.get<Map<String, dynamic>>(
      _wallet,
      queryParameters: {'offset': offset, 'direction': direction},
      options: Options(extra: {'silent': true}),
    );
    return WalletSnapshot(response.data!['data'] as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> startTopup(int amountPaise, String key) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '$_wallet/topups',
      data: {'amount_paise': amountPaise},
      options: Options(
        headers: {'Idempotency-Key': key},
        extra: {'silent': true},
      ),
    );
    return response.data!['data'] as Map<String, dynamic>;
  }

  Future<String> reconcileTopup(String id) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '$_wallet/topups/${Uri.encodeComponent(id)}/reconcile',
      options: Options(extra: {'silent': true}),
    );
    return (response.data!['data'] as Map)['status'] as String;
  }
}

class RewardsSummary {
  RewardsSummary.fromJson(Map<String, dynamic> json)
    : enabled = json['enabled'] as bool? ?? false,
      code = json['code'] as String?,
      applied = json['has_applied_code'] as bool? ?? false,
      balance = (json['available_balance'] as num?)?.toInt() ?? 0,
      availableGifts = (json['available_gifts_count'] as num?)?.toInt(),
      nextActivityOffset = (json['next_activity_offset'] as num?)?.toInt(),
      reward = (json['reward_amount'] as num?)?.toInt() ?? 50,
      inviteeReward = (json['invitee_reward_amount'] as num?)?.toInt() ?? 20,
      milestone5Reward = (json['milestone_5_reward'] as num?)?.toInt() ?? 100,
      freeConsultationUnlocked =
          json['free_consultation_unlocked'] as bool? ??
          (((json['total_referrals'] as num?)?.toInt() ?? 0) >= 10),
      minimum = (json['minimum_order'] as num?)?.toInt() ?? 500,
      total = (json['total_referrals'] as num?)?.toInt() ?? 0,
      activity = List.unmodifiable(
        ((json['activity'] as List?) ?? const []).map(
          (item) => RewardActivity.fromJson(item as Map<String, dynamic>),
        ),
      );

  final bool enabled;
  final String? code;
  final bool applied;
  final int balance;
  final int? availableGifts;
  final int? nextActivityOffset;
  final int reward;
  final int inviteeReward;
  final int milestone5Reward;
  final bool freeConsultationUnlocked;
  final int minimum;
  final int total;
  final List<RewardActivity> activity;
}

class RewardActivity {
  RewardActivity.fromJson(Map<String, dynamic> json)
    : amount = (json['amount'] as num?)?.toInt() ?? 0,
      minimum = (json['minimum_order'] as num?)?.toInt() ?? 500,
      status = (json['status'] as String?) ?? 'pending',
      code = json['gift_code'] as String?;

  final int amount;
  final int minimum;
  final String status;
  final String? code;
}

String walletAmount(int paise) =>
    '₹${(paise / 100).toStringAsFixed(paise % 100 == 0 ? 0 : 2)}';

class WalletSnapshot {
  WalletSnapshot(Map<String, dynamic> json)
    : enabled = json['enabled'] == true,
      balance = json['balance_paise'] as int,
      minimum = json['minimum_paise'] as int,
      maximum = json['maximum_paise'] as int,
      presets = List<int>.unmodifiable(json['presets_paise'] as List),
      activity = List<Map<String, dynamic>>.unmodifiable(
        json['activity'] as List,
      ),
      pending = List<Map<String, dynamic>>.unmodifiable(
        json['pending'] as List,
      ),
      nextOffset = json['next_offset'] as int?;

  final bool enabled;
  final int balance;
  final int minimum;
  final int maximum;
  final List<int> presets;
  final List<Map<String, dynamic>> activity;
  final List<Map<String, dynamic>> pending;
  final int? nextOffset;
}
