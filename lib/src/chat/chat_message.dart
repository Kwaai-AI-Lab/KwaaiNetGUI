/// A single message in the chat transcript. `assistant` messages are
/// written to incrementally as tokens stream in from the daemon — the
/// UI rebuilds when [text] grows.
class ChatMessage {
  ChatMessage({
    required this.role,
    required this.text,
    this.streaming = false,
    this.error,
    this.finishReason,
  });

  /// 'user' or 'assistant'. Free-form string so the future server-side
  /// can introduce 'system'/'tool' without a client change.
  final String role;

  /// Mutable so the UI can append streamed tokens in place without
  /// rebuilding the whole list. Pair with bumping a notifier when
  /// growth happens.
  String text;

  /// True while tokens are still arriving. Cleared once the stream
  /// completes (success, error, or cancel).
  bool streaming;

  /// Structured error if the stream failed. The UI renders a friendly
  /// headline from [ChatError.code] with [ChatError.message] available
  /// as expandable details.
  ChatError? error;

  /// Why the last attempt to continue this reply failed. Kept apart from
  /// [error] so the reply itself stays whole: still sent as context, still
  /// continuable. Not saved — it is about the attempt, not the reply.
  ChatError? continueError;

  /// Why the reply ended: the daemon's "stop" or "length", or [stopped] when
  /// the user pressed Stop. Null while streaming or when no reason was given.
  String? finishReason;

  static const stopped = 'stopped';

  /// Cut off by the token limit or by Stop, so Send can carry on with it.
  bool get continuable =>
      role == 'assistant' &&
      !streaming &&
      error == null &&
      // The daemon refuses to continue from blank text.
      text.trim().isNotEmpty &&
      (finishReason == 'length' || finishReason == stopped);

  /// Saved form. [streaming] is left out: a reloaded message is never live.
  Map<String, Object?> toJson() => {
    'role': role,
    'text': text,
    if (error case final e?) 'error': {'code': e.code, 'message': e.message},
    'finishReason': ?finishReason,
  };

  factory ChatMessage.fromJson(Map<String, Object?> json) {
    final e = json['error'];
    return ChatMessage(
      role: json['role'] as String,
      text: json['text'] as String,
      error: e is Map<String, Object?>
          ? ChatError(code: e['code'] as int, message: e['message'] as String)
          : null,
      finishReason: json['finishReason'] as String?,
    );
  }

  /// A copy that later in-place token appends to this one don't reach.
  ChatMessage snapshot() => ChatMessage.fromJson(toJson());
}

/// Structured failure pulled off a SessionOpError so the UI can render
/// a friendly message from the code without grepping the underlying
/// daemon string. `code` is `Error_Code.value` from the proto enum.
class ChatError {
  ChatError({required this.code, required this.message});
  final int code;
  final String message;
}
