import 'dart:async' show unawaited;
import 'package:flutter/material.dart';
import '../models/scene_model.dart';
import '../services/audio_service.dart';
import '../services/sound_service.dart';
import '../services/ambience_service.dart';
import '../services/state_sound_service.dart';
import '../services/speech_service.dart';
import '../services/feedback_sound_service.dart';
import '../engine/scene_game_state.dart';

enum ChatLineType { held, wachter, system, sfx, music, state, pause, commandList }

class ChatLine {
  final ChatLineType type;
  final String text;

  ChatLine(this.type, this.text);
}

class AudioGamePage extends StatefulWidget {
  final SceneGameState gameState;
  final AudioService audioService;
  final SoundService soundService;
  final AmbienceService ambienceService;
  final StateSoundService stateSoundService;
  final SpeechService speechService;
  final FeedbackSoundService feedbackSoundService;

  const AudioGamePage({
    super.key,
    required this.gameState,
    required this.audioService,
    required this.soundService,
    required this.ambienceService,
    required this.stateSoundService,
    required this.speechService,
    required this.feedbackSoundService,
  });

  @override
  State<AudioGamePage> createState() => _AudioGamePageState();

  @visibleForTesting
  static bool? debugSkipDialogInstantlyForTests;

  @visibleForTesting
  static void setDebugSkipDialogInstantlyForTests(bool? value) {
    debugSkipDialogInstantlyForTests = value;
  }
}

@visibleForTesting
abstract class AudioGamePageTestState {
  List<String> get currentButtonsForTesting;
  List<String> get historyTextsForTesting;
  String get statusTextForTesting;
  Future<void> renderLineForTesting(ResponseLine line);
  void setBusyForTesting(bool value);
  void setCurrentResponseKnownForTesting(bool value);
  void setIntroRunningForTesting(bool value);
  Future<void> finishIntroForTesting();
  Future<void> playIntroSequenceForTesting();
  Future<void> playResponseForTesting(String responseId);
  bool get skipResponseForTesting;
  void setSkipResponseForTesting(bool value);
  Future<void> handleCommandForTesting(String command);
}

class _AudioGamePageState extends State<AudioGamePage>
    with SingleTickerProviderStateMixin
    implements AudioGamePageTestState {
  late final SceneGameState _gameState;
  late final TextEditingController _commandController;
  late final ScrollController _scrollController;

  final List<ChatLine> _history = [];
  final Set<String> _knownResponses = {};
  bool _isBusy = false;
  bool _currentResponseKnown = false;
  bool _skipResponse = false;
  String _statusText = 'Bereit';
  String _currentState = 's0';
  String _currentStateDescription = '';
  bool _introRunning = true;
  static const bool _debugIntroSkippable = true;
  static const bool _debugSkipDialogInstantly = false;
  bool _gameStarted = false;

  bool get _effectiveDebugSkipDialogInstantly =>
      AudioGamePage.debugSkipDialogInstantlyForTests ?? _debugSkipDialogInstantly;
  bool _isMicListening = false;
  late final AnimationController _micPulseController;

  static const List<String> _commandLabels = [
    'Witz erzählen',
    'Singen',
    'Drohen',
  ];

  @override
  void initState() {
    super.initState();
    _gameState = widget.gameState;
    _commandController = TextEditingController();
    _scrollController = ScrollController();
    _micPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    widget.speechService.onRawResult = _onSpeechRawResult;
    widget.speechService.onResult = _onSpeechResult;
    widget.speechService.initialize().then((initialized) {
      if (!mounted) return;
      if (initialized) {
        widget.speechService.startListening();
      } else {
        _appendLine(
          ChatLineType.system,
          '[Fehler] Spracherkennung konnte nicht gestartet werden.',
        );
        setState(() => _statusText = 'Mikrofon nicht verfügbar');
      }
    });
    _updateCurrentState();
  }

  @override
  void dispose() {
    _commandController.dispose();
    _scrollController.dispose();
    _micPulseController.dispose();
    widget.speechService.dispose();
    widget.ambienceService.stopAll();
    widget.ambienceService.dispose();
    widget.soundService.dispose();
    super.dispose();
  }

  void _updateCurrentState() {
    _currentState = _gameState.stateManager.currentState.name;
    _currentStateDescription = _gameState.sceneModel.states[_currentState]?.description ?? '';
  }

  void _startGame() {
    setState(() => _gameStarted = true);
    _appendLine(ChatLineType.system, 'Spiel geladen. Intro wird gestartet...');
    _updateCurrentState();
    final initialStateConfig = _gameState.sceneModel.stateSounds[_currentState];
    unawaited(widget.stateSoundService.onStateChange(_currentState, initialStateConfig));
    _playIntroSequence();
  }

  Future<void> _playIntroSequence() async {
    widget.speechService.enabled = false;
    final intro = _gameState.sceneModel.intro;
    if (intro == null) {
      await _finishIntro();
      return;
    }

    setState(() {
      _statusText = 'Intro läuft...';
      _introRunning = true;
      _isBusy = true;
    });

    if (intro.ambience.isNotEmpty) {
      for (int i = 0; i < intro.ambience.length; i++) {
        final ambience = intro.ambience[i];
        final typeStr = ambience.type.name;
        _appendLine(
          ChatLineType.system,
          '[Ambience: ${ambience.file} — $typeStr${ambience.type.name == 'random' ? ' ${ambience.intervalMinMs! / 1000}-${ambience.intervalMaxMs! / 1000}s' : ''}]',
        );

        final ambienceId = (ambience.id != null && ambience.id!.isNotEmpty)
            ? ambience.id!
            : 'ambience_$i';
        if (ambience.type.name == 'loop') {
          unawaited(widget.ambienceService.startLoop(
            ambienceId,
            ambience.file,
            volume: ambience.volume,
          ));
        } else if (ambience.type.name == 'random') {
          unawaited(widget.ambienceService.startRandom(
            ambienceId,
            ambience.file,
            minMs: ambience.intervalMinMs ?? 5000,
            maxMs: ambience.intervalMaxMs ?? 10000,
            volume: ambience.volume,
          ));
        }

        await Future.delayed(const Duration(milliseconds: 250));
      }
    }

    if (intro.delayMs != null && intro.delayMs! > 0) {
      _appendLine(ChatLineType.pause, '...');
      await Future.delayed(Duration(milliseconds: intro.delayMs!));
    }

    for (final line in intro.lines) {
      if (_skipResponse) break;
      await _renderLine(line);
    }

    await _finishIntro();
  }

  Future<void> _finishIntro() async {
    //widget.ambienceService.stopAll();

    setState(() {
      _introRunning = false;
      _isBusy = false;
      _statusText = 'Intro abgeschlossen. Wähle einen Befehl.';
    });
    _appendLine(ChatLineType.system, 'Intro abgeschlossen. Du kannst nun einen Befehl wählen.');
    await widget.feedbackSoundService.play(FeedbackEvent.readyToSpeak);
    widget.speechService.enabled = true;
    widget.speechService.startListening();
  }

  Future<void> _renderLine(ResponseLine line) async {
    switch (line.type) {
      case LineType.dialog:
        final speaker = (line.speaker ?? '').toLowerCase();
        if (speaker == 'held') {
          _appendLine(ChatLineType.held, line.text ?? '');
        } else if (speaker == 'wächter') {
          _appendLine(ChatLineType.wachter, line.text ?? '');
        } else {
          _appendLine(ChatLineType.system, line.text ?? '');
        }

        if (!_skipResponse && line.audio != null && line.audio!.isNotEmpty) {
          if (_effectiveDebugSkipDialogInstantly) {
            unawaited(widget.soundService.play(line.audio!, volume: line.volume));
          } else {
            await widget.soundService.playAndWait(line.audio!, volume: line.volume);
          }
        }
        if (!_effectiveDebugSkipDialogInstantly && !_skipResponse) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
        break;
      case LineType.sound:
        final audioLabel = line.audio ?? line.file ?? 'Unbenannt';
        _appendLine(ChatLineType.sfx, '🔊 [Sound: $audioLabel]');

        if (line.file != null && line.file!.isNotEmpty) {
          await widget.soundService.playAndWait(line.file!, volume: line.volume);
        }

        await Future.delayed(const Duration(milliseconds: 300));
        break;
      case LineType.state:
        final target = line.transition ?? 'unbekannt';
        _gameState.stateManager.setState(target);
        final soundConfig = _gameState.sceneModel.stateSounds[target];
        await widget.stateSoundService.onStateChange(target, soundConfig);
        _updateCurrentState();
        _appendLine(ChatLineType.state,
            '⚡ [Zustand → $target: ${_currentStateDescription}]');
        setState(() {});
        await Future.delayed(const Duration(milliseconds: 400));
        break;
      case LineType.pause:
        _appendLine(ChatLineType.pause, '...');
        if (!_skipResponse) {
          await Future.delayed(Duration(milliseconds: line.durationMs ?? 600));
        }
        break;
      case LineType.ambience:
        _appendLine(ChatLineType.system, '[Ambience: ${line.file ?? ''}]');
        await Future.delayed(const Duration(milliseconds: 300));
        break;
      case LineType.ambience_fadeout:
        if (line.id != null) {
          _appendLine(ChatLineType.system, 'Ambience fade out: ${line.id}');
          await widget.ambienceService.fadeOut(line.id!, durationMs: line.durationMs ?? 1500);
        }
        break;
      case LineType.ambience_fadein:
        if (line.id != null) {
          _appendLine(ChatLineType.system, 'Ambience fade in: ${line.id}');
          await widget.ambienceService.fadeIn(
            line.id!,
            durationMs: line.durationMs ?? 1500,
            targetVolume: line.volume ?? 0.3,
          );
        }
        break;
      case LineType.ambience_stop:
        if (line.id != null) {
          _appendLine(ChatLineType.system, 'Ambience stop: ${line.id}');
          widget.ambienceService.stop(line.id!);
        }
        break;
      case LineType.ambience_start:
        if (line.id != null && line.file != null) {
          _appendLine(ChatLineType.system, 'Ambience start: ${line.id} (${line.file})');
          await widget.ambienceService.start(
            line.id!,
            line.file!,
            loop: line.loop ?? true,
            volume: line.volume ?? 1.0,
          );
        }
        break;
      default:
        _appendLine(ChatLineType.system, line.text ?? '');
        await Future.delayed(const Duration(milliseconds: 300));
    }
  }

  void _appendLine(ChatLineType type, String text) {
    setState(() {
      _history.add(ChatLine(type, text));
    });
    Future.delayed(const Duration(milliseconds: 50), _scrollToBottom);
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  List<String> get _currentButtons {
    final buttons = <String>['Befehle'];
    buttons.addAll(_commandLabels);
    if (_introRunning && _debugIntroSkippable) {
      buttons.add('Weiter');
    }
    if (_isBusy && _currentResponseKnown) {
      buttons.add('Weiter');
    }
    if (_isBusy && _effectiveDebugSkipDialogInstantly && !buttons.contains('Weiter')) {
      buttons.add('Weiter');
    }
    return buttons;
  }

  @override
  List<String> get currentButtonsForTesting => _currentButtons;

  @override
  List<String> get historyTextsForTesting =>
      _history.map((line) => line.text).toList();

  @override
  String get statusTextForTesting => _statusText;

  @override
  Future<void> renderLineForTesting(ResponseLine line) => _renderLine(line);

  @override
  void setBusyForTesting(bool value) => _isBusy = value;

  @override
  void setCurrentResponseKnownForTesting(bool value) => _currentResponseKnown = value;

  @override
  void setIntroRunningForTesting(bool value) => _introRunning = value;

  @override
  Future<void> finishIntroForTesting() => _finishIntro();

  @override
  Future<void> playIntroSequenceForTesting() => _playIntroSequence();

  @override
  Future<void> playResponseForTesting(String responseId) => _playResponse(responseId);

  @override
  bool get skipResponseForTesting => _skipResponse;

  @override
  void setSkipResponseForTesting(bool value) => _skipResponse = value;

  @override
  Future<void> handleCommandForTesting(String command) => _handleCommand(command);

  bool get _canUseButtons => !_isBusy;

  bool get _canUseInput => !_isBusy || (_isBusy && _currentResponseKnown);

  Future<void> _handleCommand(String command) async {
    final normalized = command.trim();
    if (normalized.isEmpty) return;

    if (normalized.toLowerCase() == 'weiter' && _introRunning && _debugIntroSkippable) {
      setState(() {
        _skipResponse = true;
        _statusText = 'Intro wird übersprungen...';
      });
      await widget.soundService.stop();
      return;
    }

    if (_introRunning) return;

    if (_isBusy && normalized.toLowerCase() != 'weiter') return;

    if (normalized.toLowerCase() == 'befehle') {
      _showAvailableCommands();
      return;
    }

    if (normalized.toLowerCase() == 'weiter' && _isBusy && _currentResponseKnown) {
      setState(() {
        _skipResponse = true;
        _statusText = 'Dialog wird übersprungen...';
      });
      await widget.soundService.stop();
      return;
    }

    final commandKey = _getCommandKey(normalized);
    if (commandKey == null) {
      await _playUnknownCommand();
      return;
    }

    final responseId = '${_currentState}_$commandKey';
    final response = _gameState.sceneModel.responseFor(responseId);
    if (response == null) {
      await _playUnknownCommand();
      return;
    }

    _appendLine(ChatLineType.system, 'Befehl: $normalized');
    await _playResponse(responseId);
  }

  String? _getCommandKey(String input) {
    final normalized = input.toLowerCase();
    if (normalized == 'witz erzählen' || normalized == 'witz') return 'tellJoke';
    if (normalized == 'singen' || normalized == 'sing') return 'sing';
    if (normalized == 'drohen' || normalized == 'threaten') return 'threaten';
    return null;
  }

  Future<void> _showAvailableCommands() async {
    final commands = _commandLabels.map((label) => '• $label').join('\n');
    _appendLine(ChatLineType.commandList, 'Verfügbare Befehle:\n$commands\n• Befehle\n• Weiter');
  }

  Future<void> _playUnknownCommand() async {
    _appendLine(ChatLineType.system, 'Das habe ich nicht verstanden. Sage Befehle um die verfügbaren Aktionen zu hören.');
  }

  Future<void> _playResponse(String responseId) async {
    final response = _gameState.sceneModel.responseFor(responseId);
    if (response == null) return;

    widget.speechService.enabled = false;

    setState(() {
      _isBusy = true;
      _currentResponseKnown = _knownResponses.contains(responseId);
      _skipResponse = false;
      _statusText = 'Dialog läuft...';
    });

    for (final line in response.lines) {
      if (_skipResponse &&
          (line.type == LineType.dialog || line.type == LineType.pause)) {
        continue;
      }
      await _renderLine(line);
    }

    if (!_knownResponses.contains(responseId)) {
      _knownResponses.add(responseId);
    }

    if (_currentState == 's3' && responseId != 's3_end' && _gameState.sceneModel.responseFor('s3_end') != null) {
      await _playResponse('s3_end');
    }

    setState(() {
      _isBusy = false;
      _currentResponseKnown = false;
      _statusText = 'Bereit';
    });
    if (mounted) {
      await widget.feedbackSoundService.play(FeedbackEvent.readyToSpeak);
      widget.speechService.enabled = true;
    }
  }

  void _onSendPressed() {
    final value = _commandController.text.trim();
    if (value.isEmpty) return;
    _commandController.clear();
    _handleCommand(value);
  }

  bool get _canUseMic => _canUseButtons;

  Future<void> _onSpeechRawResult(String? command) async {
    if (!mounted) return;
    if (_isBusy &&
        _currentResponseKnown &&
        command?.toLowerCase() == 'weiter') {
      await widget.feedbackSoundService.play(FeedbackEvent.commandRecognized);
      await _handleCommand('Weiter');
    }
  }

  Future<void> _onSpeechResult(String? command) async {
    if (!mounted) return;
    setState(() => _isMicListening = false);
    _micPulseController.stop();
    if (_isBusy) {
      await widget.feedbackSoundService.play(FeedbackEvent.commandUnknown);
      return;
    }
    if (command == null) {
      await widget.feedbackSoundService.play(FeedbackEvent.commandUnknown);
      return;
    }
    await widget.feedbackSoundService.play(FeedbackEvent.commandRecognized);
    await _handleCommand(command);
  }

  void _onMicTapDown() {
    if (!_canUseMic) return;
    setState(() {
      _isMicListening = true;
    });
    _micPulseController.repeat(reverse: true);
  }

  void _onMicTapUp() {
    if (!_isMicListening) return;
  }

  void _onMicTapCancel() {
    _onMicTapUp();
  }

  Widget _buildMicButton() {
    final enabled = _canUseMic;
    final listening = _isMicListening;
    final pulse = _micPulseController.drive(
      Tween<double>(begin: 0.85, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)),
    );

    return GestureDetector(
      onTapDown: enabled ? (_) => _onMicTapDown() : null,
      onTapUp: enabled ? (_) => _onMicTapUp() : null,
      onTapCancel: enabled ? _onMicTapCancel : null,
      child: ScaleTransition(
        scale: listening ? pulse : const AlwaysStoppedAnimation(1.0),
        child: Material(
          color: listening ? const Color(0xFF3DAA6D) : (enabled ? const Color(0xFF1B3456) : const Color(0xFF3A3A3A)),
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(
              Icons.mic,
              color: enabled ? Colors.white : Colors.white38,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_gameStarted) {
      return Scaffold(
        backgroundColor: const Color(0xFF061323),
        body: Center(
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1B3456),
              minimumSize: const Size(200, 60),
            ),
            onPressed: _startGame,
            child: const Text('Spiel starten', style: TextStyle(fontSize: 20)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF061323),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B1A2A),
        title: const Text('Audio Textadventure'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F1D34),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Dialogverlauf',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              _statusText,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(color: Colors.white12, height: 1),
                      Expanded(
                        child: ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          itemCount: _history.length,
                          itemBuilder: (context, index) {
                            final line = _history[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _buildChatLine(line),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F1D34),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white24),
                ),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'State: $_currentState',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _currentStateDescription,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            children: _currentButtons.map((label) {
  return ElevatedButton(
    onPressed: _canUseButtons ||
        (label == 'Weiter' && _isBusy && _currentResponseKnown) ||
        (label == 'Weiter' && _isBusy && _effectiveDebugSkipDialogInstantly) ||
        (label == 'Weiter' && _introRunning && _debugIntroSkippable)
        ? () => _handleCommand(label)
        : null,
    style: ElevatedButton.styleFrom(
      backgroundColor: label == 'Weiter' ? const Color(0xFF7C6BFF) : const Color(0xFF1B3456),
    ),
    child: Text(label),
  );
}).toList(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _buildMicButton(),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _commandController,
                            decoration: InputDecoration(
                              hintText: 'Befehl eingeben...',
                              hintStyle: const TextStyle(color: Colors.white38),
                              filled: true,
                              fillColor: const Color(0xFF12213A),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            style: const TextStyle(color: Colors.white),
                            enabled: _canUseInput,
                            onSubmitted: (_) => _onSendPressed(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: _canUseInput ? _onSendPressed : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4A90E2),
                            minimumSize: const Size(100, 52),
                          ),
                          child: const Text('Senden'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatLine(ChatLine line) {
    switch (line.type) {
      case ChatLineType.held:
        return Text(
          line.text,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        );
      case ChatLineType.wachter:
        return Text(
          line.text,
          style: const TextStyle(color: Color(0xFFFFD19B), fontSize: 16),
        );
      case ChatLineType.system:
        return Text(
          line.text,
          style: const TextStyle(color: Colors.white60, fontStyle: FontStyle.italic, fontSize: 15),
        );
      case ChatLineType.sfx:
      case ChatLineType.music:
        return Text(
          line.text,
          style: const TextStyle(color: Colors.white54, fontSize: 15),
        );
      case ChatLineType.state:
        return Text(
          line.text,
          style: const TextStyle(color: Color(0xFF76E5A3), fontSize: 15, fontWeight: FontWeight.bold),
        );
      case ChatLineType.pause:
        return Text(
          line.text,
          style: const TextStyle(color: Colors.white38, fontSize: 16),
        );
      case ChatLineType.commandList:
        return Text(
          line.text,
          style: const TextStyle(color: Color(0xFF98D1FF), fontSize: 15),
        );
    }
  }
}