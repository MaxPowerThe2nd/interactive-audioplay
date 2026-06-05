class TimelineEvent {
  final dynamic at;
  final int layer;
  final String action;
  final String? type;
  final String? character;
  final String? responseId;
  final String? file;
  final bool? loop;
  final double? volume;
  final double? duration;
  final String? intervalType;
  final double? intervalRandomMin;
  final double? intervalRandomMax;
  final double? intervalFixed;
  final String? id;

  TimelineEvent({
    required this.at,
    required this.layer,
    required this.action,
    this.type,
    this.character,
    this.responseId,
    this.file,
    this.loop,
    this.volume,
    this.duration,
    this.intervalType,
    this.intervalRandomMin,
    this.intervalRandomMax,
    this.intervalFixed,
    this.id,
  });

  bool get isTimeBased => at is int;

  bool get isAfterBased => at is String && (at as String).startsWith('after:');

  String? get afterResponseId {
    if (!isAfterBased) return null;
    final value = at as String;
    return value.substring('after:'.length);
  }

  factory TimelineEvent.fromJson(Map<String, dynamic> json) {
    dynamic at = json['at'];
    if (at is num) {
      at = at.toInt();
    }

    return TimelineEvent(
      at: at,
      layer: json['layer'] as int,
      action: json['action'] as String,
      type: json['type'] as String?,
      character: json['character'] as String?,
      responseId: json['responseId'] as String?,
      file: json['file'] as String?,
      loop: json['loop'] as bool?,
      volume: (json['volume'] as num?)?.toDouble(),
      duration: (json['duration'] as num?)?.toDouble(),
      intervalType: json['interval_type'] as String?,
      intervalRandomMin: (json['interval_random_min'] as num?)?.toDouble(),
      intervalRandomMax: (json['interval_random_max'] as num?)?.toDouble(),
      intervalFixed: (json['interval_fixed'] as num?)?.toDouble(),
      id: json['id'] as String?,
    );
  }
}
