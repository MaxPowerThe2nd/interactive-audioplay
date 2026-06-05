enum LineType { dialog, sound, state, pause, ambience, ambience_fadeout, ambience_fadein, ambience_stop, ambience_start }

enum StateSoundIntervalType { loop, random, fixed }

class ResponseLine {
  final LineType type;
  final String? speaker;
  final String? text;
  final String? audio;
  final String? file;
  final double? volume;
  final String? transition;
  final String? id;
  final bool? loop;
  final int? durationMs;

  ResponseLine({
    required this.type,
    this.speaker,
    this.text,
    this.audio,
    this.file,
    this.volume,
    this.transition,
    this.id,
    this.loop,
    this.durationMs,
  });

  factory ResponseLine.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String;
    final type = LineType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () {
        if (typeStr == 'sfx') {
          return LineType.sound;
        }
        return LineType.dialog;
      },
    );

    return ResponseLine(
      type: type,
      speaker: json['speaker'] as String?,
      text: json['text'] as String?,
      audio: json['audio'] as String?,
      file: json['file'] as String?,
      volume: (json['volume'] as num?)?.toDouble(),
      transition: json['transition'] as String?,
      id: json['id'] as String?,
      loop: json['loop'] as bool?,
      durationMs: json['durationMs'] as int?,
    );
  }
}

class StateSoundConfig {
  final String file;
  final StateSoundIntervalType intervalType;
  final int? intervalMinMs;
  final int? intervalMaxMs;
  final int? intervalFixedMs;
  final double volume;

  StateSoundConfig({
    required this.file,
    required this.intervalType,
    this.intervalMinMs,
    this.intervalMaxMs,
    this.intervalFixedMs,
    required this.volume,
  });

  factory StateSoundConfig.fromJson(Map<String, dynamic> json) {
    final intervalTypeStr = json['intervalType'] as String;
    final intervalType = StateSoundIntervalType.values.firstWhere(
      (e) => e.name == intervalTypeStr,
      orElse: () => StateSoundIntervalType.loop,
    );

    return StateSoundConfig(
      file: json['file'] as String,
      intervalType: intervalType,
      intervalMinMs: json['intervalMinMs'] as int?,
      intervalMaxMs: json['intervalMaxMs'] as int?,
      intervalFixedMs: json['intervalFixedMs'] as int?,
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
    );
  }
}


class SceneModel {
  final String sceneId;
  final Map<String, SceneState> states;
  final Map<String, SceneResponse> responses;
  final Map<String, StateSoundConfig?> stateSounds;
  final SceneIntro? intro;

  SceneModel({
    required this.sceneId,
    required this.states,
    required this.responses,
    required this.stateSounds,
    this.intro,
  });

  factory SceneModel.fromJson(Map<String, dynamic> json) {
    final statesJson = Map<String, dynamic>.from(json['states'] as Map);
    final responsesJson = Map<String, dynamic>.from(json['responses'] as Map);
    final stateSoundsJson = json['stateSounds'] != null
        ? Map<String, dynamic>.from(json['stateSounds'] as Map)
        : <String, dynamic>{};
    final introJson = json['intro'] != null
        ? Map<String, dynamic>.from(json['intro'] as Map)
        : null;

    return SceneModel(
      sceneId: json['sceneId'] as String,
      states: statesJson.map((key, value) {
        return MapEntry(key, SceneState.fromJson(Map<String, dynamic>.from(value as Map)));
      }),
      responses: responsesJson.map((key, value) {
        return MapEntry(key, SceneResponse.fromJson(Map<String, dynamic>.from(value as Map)));
      }),
      stateSounds: stateSoundsJson.map((key, value) {
        if (value == null) return MapEntry(key, null);
        return MapEntry(key, StateSoundConfig.fromJson(Map<String, dynamic>.from(value as Map)));
      }),
      intro: introJson != null ? SceneIntro.fromJson(introJson) : null,
    );
  }

  SceneResponse? responseFor(String responseId) {
    return responses[responseId];
  }
}

class SceneIntro {
  final List<IntroAmbience> ambience;
  final int? delayMs;
  final List<ResponseLine> lines;

  SceneIntro({
    required this.ambience,
    this.delayMs,
    required this.lines,
  });

  factory SceneIntro.fromJson(Map<String, dynamic> json) {
    final ambienceJson = json['ambience'] as List<dynamic>?;
    final linesJson = json['lines'] as List<dynamic>?;

    return SceneIntro(
      ambience: ambienceJson != null
          ? ambienceJson
              .map((item) => IntroAmbience.fromJson(item as Map<String, dynamic>))
              .toList()
          : <IntroAmbience>[],
      delayMs: json['delayMs'] as int?,
      lines: linesJson != null
          ? linesJson
              .map((line) => ResponseLine.fromJson(line as Map<String, dynamic>))
              .toList()
          : <ResponseLine>[],
    );
  }
}

class IntroAmbience {
  final String? id;
  final String file;
  final StateSoundIntervalType type;
  final int? intervalMinMs;
  final int? intervalMaxMs;
  final double volume;

  IntroAmbience({
    this.id,
    required this.file,
    required this.type,
    this.intervalMinMs,
    this.intervalMaxMs,
    required this.volume,
  });

  factory IntroAmbience.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String;
    final type = StateSoundIntervalType.values.firstWhere(
      (e) => e.name == typeStr,
      orElse: () => StateSoundIntervalType.loop,
    );

    return IntroAmbience(
      id: json['id'] as String?,
      file: json['file'] as String,
      type: type,
      intervalMinMs: json['intervalMinMs'] as int?,
      intervalMaxMs: json['intervalMaxMs'] as int?,
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

class SceneState {
  final String description;

  SceneState({required this.description});

  factory SceneState.fromJson(Map<String, dynamic> json) {
    return SceneState(
      description: json['description'] as String,
    );
  }
}

class SceneResponse {
  final List<ResponseLine> lines;

  SceneResponse({required this.lines});

  factory SceneResponse.fromJson(Map<String, dynamic> json) {
    final linesJson = json['lines'] as List<dynamic>?;
    final lines = linesJson != null
        ? linesJson
            .map((line) => ResponseLine.fromJson(line as Map<String, dynamic>))
            .toList()
        : <ResponseLine>[];

    return SceneResponse(lines: lines);
  }
}
