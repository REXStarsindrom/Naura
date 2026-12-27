import '../../../core/network/api_client.dart';
import '../domain/approval.dart';

/// null = status yang tidak dikenal.
Approval? approvalFromJson(Map<String, dynamic> j) {
  final status = ApprovalStatus.parse(j['status'] as String?);
  if (status == null) return null;
  return Approval(
    id: j['id'] as int,
    agent: j['agent'] as String,
    actionType: j['action_type'] as String,
    title: j['title'] as String,
    summary: j['summary'] as String,
    status: status,
    createdAt: DateTime.parse(j['created_at'] as String),
    assigneeName: (j['assignee'] as Map?)?['name'] as String?,
    decidedAt: _time(j['decided_at']),
    executedAt: _time(j['executed_at']),
    error: j['error'] as String?,
  );
}

DateTime? _time(Object? v) => v == null ? null : DateTime.parse(v as String);

class ApiApprovalRepository implements ApprovalRepository {
  const ApiApprovalRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Approval>> list() async {
    final json = await _api.get('$apiV1/approvals') as List;
    return [
      for (final item in json) ?approvalFromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<Approval> decide(int id, ApprovalDecision decision) async {
    try {
      final json = await _api.post('$apiV1/approvals/$id/decide', {
        'decision': decision.name,
      }) as Map<String, dynamic>;
      return approvalFromJson(json) ?? (throw const FormatException('status'));
    } on ApiException catch (e) {
      throw switch (e.statusCode) {
        409 when e.code == 'already_decided' => ApprovalAlreadyDecidedException(
          ApprovalStatus.parse((e.body as Map)['status'] as String?),
        ),
        403 => const ApprovalForbiddenException(),
        _ => e,
      };
    }
  }
}
