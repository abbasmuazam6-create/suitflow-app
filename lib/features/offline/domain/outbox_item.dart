/// Where a saved-on-the-phone record is: waiting for signal, or refused by the
/// server and waiting for the person to delete it.
enum OutboxState { waiting, failed }

/// A sale, recovery or return recorded without signal. Its `client_uuid`
/// (inside [body]) makes uploading it more than once safe.
class OutboxItem {
  const OutboxItem({
    required this.id,
    required this.method,
    required this.path,
    required this.body,
    required this.label,
    required this.createdAt,
    this.state = OutboxState.waiting,
    this.error,
  });

  factory OutboxItem.fromJson(Map<String, dynamic> json) => OutboxItem(
        id: json['id'] as String,
        method: json['method'] as String,
        path: json['path'] as String,
        body: Map<String, dynamic>.from(json['body'] as Map),
        label: json['label'] as String? ?? '',
        createdAt: DateTime.tryParse('${json['created_at']}') ?? DateTime.now(),
        state: json['state'] == 'failed'
            ? OutboxState.failed
            : OutboxState.waiting,
        error: json['error'] as String?,
      );

  final String id;
  final String method;
  final String path;
  final Map<String, dynamic> body;

  /// What the person sees in the list ("Sale - 2026-12-11").
  final String label;
  final DateTime createdAt;
  final OutboxState state;

  /// The server's reason, when [state] is failed.
  final String? error;

  OutboxItem copyWith({OutboxState? state, String? error, bool clearError = false}) =>
      OutboxItem(
        id: id,
        method: method,
        path: path,
        body: body,
        label: label,
        createdAt: createdAt,
        state: state ?? this.state,
        error: clearError ? null : (error ?? this.error),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'method': method,
        'path': path,
        'body': body,
        'label': label,
        'created_at': createdAt.toIso8601String(),
        'state': state.name,
        'error': error,
      };
}
