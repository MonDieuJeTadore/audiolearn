import 'dart:async';

import 'package:audiolearn/services/logging_service.dart';
import 'package:material_ui/material_ui.dart';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';

import '../constants.dart';
import '../models/audio.dart';
import '../models/playlist.dart';
import '../services/android_battery_optimization_service.dart';
import '../services/json_data_service.dart';
import '../services/settings_data_service.dart';
import '../models/sort_filter_parameters.dart';
import '../services/windows_sleep_prevention_service.dart';
import '../utils/duration_expansion.dart';
import 'comment_vm.dart';
import 'playlist_list_vm.dart';

/// Abstract class used to implement the Command design pattern
/// for the undo/redo functionality.
abstract class Command {
  void redo();
  void undo();
}

/// Command class used when the user clicks on
/// '>>' 10 seconds or 1 minute buttons OR
/// '<<' 10 seconds or 1 minute buttons
/// or when the user clicks the first time on
/// the >| icon if the audio position is not already at end or
/// when the user clicks on the the first time on
/// the |< icon if the audio position is not already at start or
/// when the user clicks on the audio slider.
class SetAudioPositionCommand implements Command {
  final AudioPlayerVM audioPlayerVM;
  final Duration oldDurationPosition;
  final Duration newDurationPosition;

  SetAudioPositionCommand({
    required this.audioPlayerVM,
    required this.oldDurationPosition,
    required this.newDurationPosition,
  });

  @override
  void redo() {
    audioPlayerVM.goToAudioPlayPosition(
      durationPosition: newDurationPosition,
      isUndoRedo: true,
    );
  }

  @override
  void undo() {
    audioPlayerVM.goToAudioPlayPosition(
      durationPosition: oldDurationPosition,
      isUndoRedo: true,
    );
  }
}

/// This VM (View Model) class is part of the MVVM architecture.
///
/// This class manages the audio player obtained from the
/// audioplayers package.
///
/// It is used in the AudioPlayerView screen to manage the audio
/// playing position modifications as well as the reference on the
/// current playing audio.
///
/// As `Consumer<AudioPlayerVM>` in the AudioPlayerView screen, it
/// updates the different widgets showing the current audio playing
/// position and the current audio title.
///
/// It is also used in the AudioListItemWidget to display the
/// current audio playing status.
///
/// It is also used in the AudioOneSelectableDialog to
/// obtain the list of audio - currently ordered by download
/// date - to be displayed in the dialog.
class AudioPlayerVM extends ChangeNotifier {
  Audio? _currentAudio;
  Audio? get currentAudio => _currentAudio;
  final PlaylistListVM _playlistListVM;
  final CommentVM _commentVM;
  late AudioPlayer _audioPlayer;

  Duration _currentAudioTotalDuration = Duration.zero;
  Duration _currentAudioPosition = Duration.zero;

  Duration get currentAudioPosition => _currentAudioPosition;
  Duration get currentAudioTotalDuration => _currentAudioTotalDuration;
  Duration get currentAudioRemainingDuration {
    if (_currentAudio == null) return Duration.zero;
    final rawRemaining = _currentAudioTotalDuration - _currentAudioPosition;
    if (rawRemaining <= Duration.zero) return Duration.zero;
    return Duration(
      microseconds:
          (rawRemaining.inMicroseconds / _currentAudio!.audioPlaySpeed).round(),
    );
  }

  bool get isPlaying => _audioPlayer.state == PlayerState.playing;

  DateTime _currentAudioLastSaveDateTime = DateTime.now();

  final List<Command> _undoList = [];
  final List<Command> _redoList = [];

  // Stream subscriptions
  StreamSubscription? _durationSubscription;
  StreamSubscription? _positionSubscription;
  StreamSubscription? _playerCompleteSubscription;
  StreamSubscription? _playerStateChangeSubscription;

  final SettingsDataService _settingsDataService;

  final ValueNotifier<Duration> currentAudioPositionNotifier =
      ValueNotifier(Duration.zero);

  // Tracks the last time the currentAudioPositionNotifier was
  // updated. This enable to update the currentAudioPositionNotifier
  // every 0.5 seconds.
  DateTime? _lastPositionUpdate;

  // This notifier is used to update the audio play/pause icon
  // button displayed in the audio player view
  final ValueNotifier<bool> currentAudioPlayPauseNotifier =
      ValueNotifier(false); // false means that the play/pause
  //                           button will be set to play

  // This notifier is used to update the audio title with duration
  // displayed in the audio player view
  final ValueNotifier<String?> currentAudioTitleNotifier =
      ValueNotifier<String?>(null);

  // This notifier is used to update the audio speed of the audio
  // speed text button displayed in the audio player view
  final ValueNotifier<double> currentAudioPlaySpeedNotifier =
      ValueNotifier(1.0);

  // Necessary so that the value of the audio speed text button
  // is updated when the user clicks on the audio speed text button
  // in the audio player view and otherwise is set to the audio
  // speed stored in the playlist json file.
  bool wasPlaySpeedNotifierChanged = false;

  // This notifier is used to update the audio volume icon buttons
  // displayed in the audio player view
  final ValueNotifier<double> currentAudioPlayVolumeNotifier =
      ValueNotifier(0.5);

  // This private variable is set to true when await _audioPlayer.stop()
  // is called in the pause() method. This is necessary to avoid that
  // the audio starts when an alarm or a phone call happens on the
  // smartphone. The value is re-set to false when the user clicks on the
  // play icon in the audio player view or on the slider or on the start/end
  // or the other position buttons.
  bool _wasAudioPlayersStopped = false;

  Timer? _commentEndTimer;
  int _commentEndPositionInTenthOfSeconds = -1;

  // **NEW**: Notifier for when audio changes automatically to next audio
  // This will be used to notify the comment dialog to refresh for the new audio
  final ValueNotifier<Audio?> currentAudioChangedNotifier =
      ValueNotifier<Audio?>(null);

  // Set to true while the current audio is being replaced. Avoids that
  // the onPositionChanged listener overwrites the position of the new
  // current audio.
  bool _isCurrentAudioChanging = false;

  // This notifier is used to update the listened on date time
  // displayed in the audio list items of the playlist download
  // view when the current audio is played or paused.
  final ValueNotifier<DateTime?> currentAudioPausedDateTimeNotifier =
      ValueNotifier<DateTime?>(null);

  // True while several comments are played one after the other. Avoids
  // stopping the Android foreground service between two comments, since
  // restarting it may be refused when the screen is turned off.
  bool _isCommentSequencePlaying = false;

  AudioPlayerVM({
    required SettingsDataService settingsDataService,
    required PlaylistListVM playlistListVM,
    required CommentVM commentVM,
  })  : _settingsDataService = settingsDataService,
        _playlistListVM = playlistListVM,
        _commentVM = commentVM {
    initializeAudioPlayer();
  }

  @override
  Future<void> dispose() async {
    _cancelCommentEndTimer(); // Clean up timer
    WindowsSleepPreventionService.allowSleep(); // Restore on app close
    await _audioPlayer.dispose(); // on main project

    _durationSubscription?.cancel();
    _positionSubscription?.cancel();
    _playerCompleteSubscription?.cancel();
    _playerStateChangeSubscription?.cancel();

    currentAudioPositionNotifier.dispose();
    currentAudioPlayPauseNotifier.dispose();
    currentAudioTitleNotifier.dispose();
    currentAudioPlaySpeedNotifier.dispose();
    currentAudioPlayVolumeNotifier.dispose();
    currentAudioChangedNotifier.dispose();
    currentAudioPausedDateTimeNotifier.dispose();

    super.dispose();
  }

  /// Method to release the current audio file and clear the player.
  /// This method is uniquely used in the method TextToSpeechVM.
  /// convertTextToMP3WithFileName so that if the existing converted
  /// audio file was listened before redefining it in the convert text
  /// to audio dialog, it is released and the and so the recreation of
  /// the audio file does not fail.
  Future<void> releaseCurrentAudioFile() async {
    if (_currentAudio != null) {
      try {
        await _audioPlayer.stop();
        await _audioPlayer.dispose();

        // Reinitialize the audio player
        await initializeAudioPlayer();

        _wasAudioPlayersStopped = true;

        logInfo('Audio player released and reinitialized');
      } catch (e) {
        logError('Error releasing audio player: $e');
      }
    }
  }

  /// {volumeChangedValue} must be between -1.0 and 1.0. The
  /// initial audio volume is 0.5 and will be decreased or
  /// increased by this value.
  Future<void> modifyAudioVolume({
    required double volumeChangedValue,
  }) async {
    // It is important to limit the volume to 0.1 and not to 0.0
    // since at 0.0, the audio is no more listenable.
    double newAudioPlayVolume =
        (_currentAudio!.audioPlayVolume + volumeChangedValue).clamp(0.1, 1.0);

    _currentAudio!.audioPlayVolume =
        newAudioPlayVolume; // Increase and clamp to max 1.0
    await audioPlayerSetVolume(newAudioPlayVolume);

    // Enables the modified audio volume icon button appearance
    // to be updated in the audio player view if the volune was
    // set to minimum or maximum, respectively for the reduce or
    // the increase volume icon button.
    currentAudioPlayVolumeNotifier.value = newAudioPlayVolume;

    updateAndSaveCurrentAudio();
  }

  /// Method called when the user clicks on the audio title or sub
  /// title or play icon displayed in the playlist download view or
  /// when he selects an audio in the AudioPlayableListDialog
  /// displayed by clicking on the audio title on the audio player
  /// view or by long pressing on the >| button.
  ///
  /// Method called also by setNextAudio() or setPreviousAudio().
  ///
  /// {doClearUndoRedoLists} is set to false when the user clicks on
  /// the close button of the comment list add dialog. In this case,
  /// maintening the undo/redo lists is useful to enable the user to
  /// undo the audio position change.
  ///
  /// If the audio was redownloaded, setting the current audio even
  /// if _currentAudio == audio prevents that the audio slider and the
  /// audio position fields in the audio player view are not updated
  /// when playing an audio the first time after having redownloaded
  /// it or having redownloaded several filtered audios.
  Future<void> setCurrentAudio({
    required Audio audio,
    bool audioWasRedownloaded = false,
  }) async {
    bool doClearUndoRedoLists;

    if (_currentAudio != audio) {
      // The case if the user clicked on an audio title or sub title
      // different from the current audio.
      doClearUndoRedoLists = true;
    } else {
      // The case if the user clicked on the current audio title or
      // sub title of the current audio.
      doClearUndoRedoLists = false;
    }

    await _setCurrentAudio(
      audio: audio,
      doClearUndoRedoLists: doClearUndoRedoLists,
      audioWasRedownloaded: audioWasRedownloaded,
    );

    audio.enclosingPlaylist!.setCurrentOrPastPlayableAudio(
      audio: audio,
    );

    // This fixes a surprising bug: when the user clicks on an audio
    // whose play speed is 0.0, the audio speed is set to the default
    // playlist play speed, otherwise, the audio can not be played and
    // the app is considered as bugged.
    if (audio.audioPlaySpeed == 0.0) {
      audio.audioPlaySpeed = _settingsDataService.get(
        settingType: SettingType.playlists,
        settingSubType: Playlists.playSpeed,
      );
    }

    updateAndSaveCurrentAudio();

    currentAudioTitleNotifier.value = getCurrentAudioTitleWithDuration();
    currentAudioPositionNotifier.value = _currentAudioPosition;

    // **NEW**: Notify that the current audio has changed
    // This will trigger listeners (like the comment dialog) to update
    currentAudioChangedNotifier.value = audio;

    // Add these lines to ensure Android UI updates. This fix a
    // bug only applying on Android when the playing audio audio
    // changes on the playlist download view. Without this, the
    // audio item play/pause icon buttons are not updated.
    await Future.delayed(const Duration(milliseconds: 10));
    currentAudioPlayPauseNotifier.value = !audio.isPaused;
    currentAudioTitleNotifier.value = getCurrentAudioTitleWithDuration();
  }

  /// Method called when the user in the PlaylistDownloadView clicks
  /// on the audio title or sub title or when he clicks on a play icon
  /// or, in the AudioPlayerView, when he selects an audio in the
  /// AudioOneSelectableDialog displayed by clicking on the audio
  /// title on the AudioPlayerView or by long pressing on the >| button.
  void _clearUndoRedoLists() {
    _undoList.clear();
    _redoList.clear();
  }

  /// Method called indirectly when the user clicks on the audio title
  /// or sub title or when he clicks on a play icon or when he selects
  /// an audio in the AudioOneSelectableDialog displayed by
  /// clicking on the audio title on the AudioPlayerView or by
  /// long pressing on the >| button.
  ///
  /// Method called indirectly also by setNextAudio() or
  /// setPreviousAudio().
  ///
  /// Method called indirectly also when the user clicks on the
  /// AudioPlayerView icon or drag to this screen. This switches to
  /// the AudioPlayerView screen without playing the selected playlist
  /// current or last played audio which is displayed correctly in the
  /// AudioPlayerView screen.
  ///
  /// Read below the usefullness of the [audioWasRedownloaded] parameter.
  /// [audioWasRedownloaded] indicates whether the audio was redownloaded.
  /// [doClearUndoRedoLists] indicates whether the undo and redo lists should be cleared.
  ///
  /// [wasAudioTitleModified] indicates whether the audio title was modified.
  /// If [wasAudioTitleModified] is true, the audioi duration will be displayed
  /// in the audio player view.
  Future<void> _setCurrentAudio({
    required Audio audio,
    bool doClearUndoRedoLists = true,
    bool audioWasRedownloaded = false,
    bool wasAudioTitleModified = false,
  }) async {
    // necessary to avoid position error when the chosen audio is displayed
    // in the AudioPlayerView screen.
    // if (_audioPlayer != null) {
    //   // this test is necessary in order to avoid unit test failure since
    //   // the AudioPlayerVMTestVersion does not instanciate the _audioPlayer
    //   await _audioPlayer.pause();
    // }

    // If the audio was redownloaded, setting the current audio even
    // if _currentAudio == audio prevents that the audio slider and the
    // audio position fields in the audio player view are not updated
    // when playing an audio the first time after having redownloaded
    // it or having redownloaded several filtered audios.
    if (!audioWasRedownloaded &&
        _currentAudio == audio &&
        !wasAudioTitleModified) {
      return;
    }

    if (_currentAudio != null && !_currentAudio!.isPaused) {
      _currentAudio!.isPaused = true;
      // saving the previous current audio state before changing
      // the current audio
      updateAndSaveCurrentAudio();
    }

    _isCurrentAudioChanging = true;

    try {
      _currentAudio = audio;

      // must be set before the position, otherwise the slider value
      // may be greater than its maximum
      _currentAudioTotalDuration = audio.audioDuration;

      // setting the audio position to the position stored on the audio
      _currentAudioPosition = Duration(seconds: audio.audioPositionSeconds);

      // Without this instruction, the audio volume icon buttons are not
      // updated when the user selects another audio.
      currentAudioPlayVolumeNotifier.value = audio.audioPlayVolume;

      if (doClearUndoRedoLists) {
        _clearUndoRedoLists();
      }

      // Stop the previous audio before changing the source
      await audioPlayerStopIfPlaying();

      final String audioFilePathName = audio.filePathName;

      // The file may not exist if it was deleted or after restoring
      // playlists from a ZIP file
      if (audioFilePathName.isNotEmpty &&
          File(audioFilePathName).existsSync()) {
        await audioPlayerSetSource(audioFilePathName);

        // Avoids that the source is set again when the user clicks on
        // a position button or on the audio slider.
        _wasAudioPlayersStopped = false;

        await audioPlayerSetVolume(audio.audioPlayVolume);

        await modifyAudioPlayerPosition(
          durationPosition: _currentAudioPosition,
        );
      }
    } finally {
      _isCurrentAudioChanging = false;
    }
  }

  /// Method defined as public since it is redefined in the mock subclass
  /// AudioPlayerVMTestVersion which does not access to audioplayers plugin.
  Future<void> audioPlayerSetSource(String audioFilePathName) async {
    await _audioPlayer.setSource(DeviceFileSource(audioFilePathName));
  } // on main project

  /// Method defined as public since it is redefined in the mock subclass
  /// AudioPlayerVMTestVersion which does not access to audioplayers plugin.
  Future<void> audioPlayerSetVolume(double volume) async {
    await _audioPlayer.setVolume(volume);
  }

  /// Method defined as public since it is redefined in the mock subclass
  /// AudioPlayerVMTestVersion which does not access to audioplayers plugin.
  Future<void> audioPlayerStopIfPlaying() async {
    if (isPlaying) {
      await _audioPlayer.stop();
      _wasAudioPlayersStopped = true;
    }
  }

  /// Adjusts the playback start position of the current audio based on the elapsed
  /// time since it was last paused.
  ///
  /// This method applies a decrement to the saved play position to accommodate
  /// for human memory retention and comfort when resuming audio playback.
  ///
  /// The decrement is determined by the duration for which the audio has been paused:
  /// - If the audio was paused less than a minute ago, the play position will be
  ///   rewound by 2 seconds to help recall the immediate context.
  /// - If the audio was paused more than a minute ago but less than an hour, the
  ///   play position will be rewound by 20 seconds to re-establish context without
  ///   significant overlap.
  /// - If the audio was paused for an hour or longer, the play position will be
  ///   rewound by 30 seconds to cater for a longer gap in listening continuity.
  ///
  /// The play position will not be adjusted to a negative value; if the rewind
  /// operation results in a negative position, it will be set to the start of the
  /// audio.
  ///
  /// Precondition:
  /// The `_currentAudio` must be non-null and must have a valid `audioPositionSeconds`.
  ///
  /// Postcondition:
  /// The `_currentAudioPosition` will be updated to reflect the adjusted play position,
  /// and the audio player will seek to this new position.
  ///
  /// If the `audioPausedDateTime` is null, indicating that the audio has not been paused,
  /// the audio player's position will not be adjusted.
  Future<void> _rewindAudioPositionBasedOnPauseDuration() async {
    DateTime? audioPausedDateTime = _currentAudio!.audioPausedDateTime;

    if (audioPausedDateTime != null) {
      final int pausedDurationSecs =
          DateTime.now().difference(audioPausedDateTime).inSeconds;
      int rewindSeconds = 0;

      // Reason why pausedDurationSecs <= 1:
      //
      // when the user clicks on << or >> button, the audio paused
      // DateTime is set to now. This avoids that when the user clicks
      // on the play icon, the audio is rewinded maybe half a minute if
      // the audio was paused 1 hour ago...
      if (pausedDurationSecs > 1) {
        if (pausedDurationSecs < 60) {
          rewindSeconds = 2;
        } else if (pausedDurationSecs < 3600) {
          rewindSeconds = 20;
        } else {
          rewindSeconds = 30;
        }
      }

      int newPositionSeconds =
          _currentAudio!.audioPositionSeconds - rewindSeconds;

      // Ensure the new position is not negative
      _currentAudioPosition = Duration(
          seconds: newPositionSeconds.clamp(
              0, _currentAudio!.audioDuration.inSeconds));
    }

    /// Must be called even if rewiding was not necessary. For example,
    /// if the user change the position of a not yet played audio and then
    /// plays an audio previously downloaded, once this audio ends, if
    /// this instruction was located inside the previous if block, the
    /// not yet played audio starts playing not at the changed position,
    /// but at the start position !
    ///
    /// This integration test checks this bug fix:
    ///
    /// testWidgets('User modifies the position of next fully unread audio which is also the last downloaded audio of the playlist.').

    await _audioPlayer.seek(_currentAudioPosition);

    // Necessary so that the audio play view current audio position
    // and remaining duration are updated
    currentAudioPositionNotifier.value = _currentAudioPosition;
  }

  /// Method called by skipToEndNoPlay() if the audio is positioned
  /// at end and by playNextAudio().
  ///
  /// Returns true if a next not fully played audio was found, false
  /// otherwise.
  Future<bool> _setNextNotFullyPlayedAudioAsCurrentAudio() async {
    Audio? nextAudio;

    nextAudio =
        _playlistListVM.getNextDownloadedOrSortFilteredNotFullyPlayedAudio(
      audioLearnAppViewType: AudioLearnAppViewType.audioPlayerView,
      currentAudio: _currentAudio!,
    );

    if (nextAudio == null) {
      // the case if the current audio is the last playable audio of the
      // sort/filter or not playlist playableAudioLst.

      // necessary so that the play/pause icon is updated to play.
      // Otherwise, the icon remains at pause value.
      currentAudioPlayPauseNotifier.value = false;

      return false;
    }

    await setCurrentAudio(
      audio: nextAudio,
    );

    return true;
  }

  /// Method called by skipToStart() if the audio is positioned at
  /// start.
  Future<void> _setPreviousAudio() async {
    if (_currentAudio == null) {
      // the case when rewinding the audio position to start of an
      // unselected playlist
      return;
    }

    Audio? previousAudio =
        _playlistListVM.getPreviouslyDownloadedOrSortFilteredAudio(
      audioLearnAppViewType: AudioLearnAppViewType.audioPlayerView,
      currentAudio: _currentAudio!,
    );

    if (previousAudio == null) {
      return;
    }

    await setCurrentAudio(
      audio: previousAudio,
    );
  }

  /// Method to be redefined in AudioPlayerVMTestVersion in order
  /// to avoid the use of the audio player plugin in unit tests.
  ///
  /// For this reason, the method is not private !
  Future<void> initializeAudioPlayer() async {
    _audioPlayer = AudioPlayer();

    // Le FramePositionUpdater par défaut planifie des frames en continu,
    // ce qui bloque pumpAndSettle() jusqu'à la fin de l'audio.
    //
    // Cela doit précéder _initAudioPlayer(), qui écoute onPositionChanged.
    _audioPlayer.positionUpdater = TimerPositionUpdater(
      interval: const Duration(milliseconds: 100),
      getPosition: _audioPlayer.getCurrentPosition,
    );

    _initAudioPlayer(); // on main project

    // Assuming filePath is the full path to your audio file
    String audioFilePathName = _currentAudio?.filePathName ?? '';

    // Check if the file exists before attempting to play it
    if (audioFilePathName.isNotEmpty && File(audioFilePathName).existsSync()) {
      // setting audio player plugin listeners
      //_initAudioPlayer(); // Load the file but don't play yet

      await _audioPlayer.setVolume(
        _currentAudio?.audioPlayVolume ?? kAudioDefaultPlayVolume,
      ); // on main project
    }
  }

  /// This method sets the audio player listeners. Those listeners will be
  /// cancelled in the AudioPlayerVM dispose() method.
  void _initAudioPlayer() {
    _positionSubscription = _audioPlayer.onPositionChanged.listen((position) {
      if (!_isCurrentAudioChanging &&
          _audioPlayer.state == PlayerState.playing) {
        // this test avoids that when selecting another audio
        // the selected audio position is set to 0 since the
        // passed position value of an AudioPlayer not playing
        // is 0 !
        _currentAudioPosition = position;

        // Only update the currentAudioPositionNotifier every 0.5 second
        if (_lastPositionUpdate == null ||
            DateTime.now().difference(_lastPositionUpdate!) >=
                const Duration(milliseconds: 500)) {
          _lastPositionUpdate = DateTime.now();
          currentAudioPositionNotifier.value = position;
        }

        if (_currentAudio == null) {
          // This happens when the user deletes the current and unique
          // audio of the playlist.
          return;
        }

        // This instruction must be executed before the next if block,
        // otherwise, if the user opens the audio info dialog while the
        // audio is playing, the audio position displayed in the audio
        // info dialog opened on the current audio which does display
        // the audio position obtained from the audio player view model
        // will display the correct audio position only every 30 seconds.
        // This is demonstrated by the audio info audio state integration
        // tests.
        //
        // The audioPositionSeconds of the current audio will be saved
        // in its enclosing playlist json file every 30 seconds or when
        // the audio is paused or when the audio is at end.
        _currentAudio!.audioPositionSeconds = _currentAudioPosition.inSeconds;

        if (_currentAudioLastSaveDateTime
            .add(const Duration(seconds: 30))
            .isAfter(DateTime.now())) {
          return;
        }

        // saving the current audio position only every 30 seconds
        updateAndSaveCurrentAudio();
      }
    });

    _playerCompleteSubscription =
        _audioPlayer.onPlayerComplete.listen((event) async {
      // Ensures that the audio player view audio position slider is
      // updated to end when the audio play was complete. Otherwise,
      // if the audio plays while the smartphone screen is turned off,
      // the slider won't be set to end position.
      _currentAudioPosition = _currentAudioTotalDuration;

      // Usefull for PlaylistDownloadView only. Without this instruction,
      // the play/pause button of the audio item in the playlist download
      // view is not updated when clicking on pause button in the audio
      // player view. Since audio list item no longer uses audio player VM
      // listen true, the notifyListeners() instruction is no longer
      // necessary.
      // notifyListeners();

      // Set the current audio to its end position
      _setCurrentAudioToEndPosition();
      updateAndSaveCurrentAudio();

      // Necessary so that the listened on date time displayed in the
      // playlist download view is updated when the audio played till
      // its end. In this case, neither pause() nor playCurrentAudio()
      // is called if there is no next audio to play.
      //
      // On last audio, when the audio reaches its end, the listened on
      // date/time is now updated.
      currentAudioPausedDateTimeNotifier.value =
          _currentAudio!.audioPausedDateTime;

      // If a comment was playing, reset the state and stop processing
      if (_commentEndPositionInTenthOfSeconds != -1) {
        _commentEndPositionInTenthOfSeconds = -1;
        currentAudioPlayPauseNotifier.value = false; // Update UI state
        return;
      }

      // Play the next audio if applicable
      if (await _setNextNotFullyPlayedAudioAsCurrentAudio()) {
        await playCurrentAudio(rewindAudioPositionBasedOnPauseDuration: true);
      } else {
        // Necessary so that the slider and the position fields are
        // updated when the unique audio of the playlist plays till
        // end. Without this instruction, the audio slider and the
        // audio position fields remain with a value before the audio
        // end state.
        WindowsSleepPreventionService.allowSleep(); // No next audio
        AndroidBatteryOptimizationService.stopForegroundService();
        currentAudioPositionNotifier.value = _currentAudioTotalDuration;
      }
    });
  }

  /// Method called when the user clicks on the AudioPlayerView
  /// icon or drag to this screen.
  ///
  /// This switches to the AudioPlayerView screen without playing
  /// the selected playlist current or last played audio which
  /// is displayed correctly in the AudioPlayerView screen.
  ///
  /// [wasAudioTitleModified] indicates whether the audio title was modified.
  /// If [wasAudioTitleModified] is true, the audioi duration will be displayed
  /// in the audio player view.
  Future<void> setCurrentAudioFromSelectedPlaylist({
    bool wasAudioTitleModified = false,
  }) async {
    List<Playlist> selectedPlaylistLst = _playlistListVM.getSelectedPlaylists();

    if (selectedPlaylistLst.isEmpty) {
      // ensures that when the user deselect the playlist, switching
      // to the AudioPlayerView screen causes the "No audio selected"
      // audio title to be displayed in the AudioPlayerView screen.
      await _handleNoPlayableAudioAvailable();

      return;
    }

    Audio? currentOrPastPlaylistAudio = selectedPlaylistLst.first
        .getCurrentOrLastlyPlayedAudioContainedInPlayableAudioLst();

    if (currentOrPastPlaylistAudio == null) {
      // causes "No audio selected" audio title to be displayed
      // in the AudioPlayerView screen. Reinitializing the
      // _currentAudioPosition and the _currentAudioTotalDuration
      // ensure that the audio slider is correctly displayed at
      // position 0:00 and that the displayed audio duration is 0:00.
      _currentAudio = null;
      _currentAudioPosition = Duration.zero;
      _currentAudioTotalDuration = Duration.zero;

      _clearUndoRedoLists();
      initializeAudioPlayer();

      return;
    }

    if (_currentAudio == currentOrPastPlaylistAudio && !wasAudioTitleModified) {
      return;
    }

    await _setCurrentAudio(
      audio: currentOrPastPlaylistAudio,
    );

    currentAudioTitleNotifier.value = getCurrentAudioTitleWithDuration();
  }

  /// Used as well when the user moves or deletes in the audio
  /// player view the unique audio available in the current playlist.
  Future<void> handleNoPlayableAudioAvailable() async {
    await _handleNoPlayableAudioAvailable();

    return;
  }

  /// Ensures that when the user deselect the playlist, switching
  /// to the AudioPlayerView screen causes the "No audio selected"
  /// audio title to be displayed in the AudioPlayerView screen since
  /// _currentAudio == null.
  Future<void> _handleNoPlayableAudioAvailable() async {
    await clearCurrentAudio();

    _clearUndoRedoLists();
  }

  Future<void> clearCurrentAudio() async {
    _currentAudio = null;
    _currentAudioTotalDuration = Duration.zero;
    _currentAudioPosition = const Duration(seconds: 0);

    currentAudioTitleNotifier.value = null;
  }

  /// Releases the audio file held by the audioplayers plugin so that it
  /// can be overwritten. On Windows, the file set as media source stays
  /// open (locked) until it is released, which prevents replacing a text
  /// to speech MP3 file.
  ///
  /// Since _wasAudioPlayersStopped is set to true, the source is set again
  /// by the next play, seek or position modification.
  Future<void> releaseAudioFileHandle() async {
    try {
      if (isPlaying) {
        // pause() updates and saves the current audio state
        await pause();
      }

      await _audioPlayer.release();
      _wasAudioPlayersStopped = true;
    } catch (e) {
      // ignore: avoid_print
      print('***** AudioPlayerVM.releaseAudioFileHandle() error: $e');
    }
  }

  /// Method called when the user clicks on the audio play icon
  /// of the AudioListItemWidget displayed in the PlaylistDownloadView
  /// or on the audio play icon in the AudioPlayerView or on the play
  /// icon in the CommentListAddDialog or PlaylistCommentDialog
  /// or on the play icon in the CommentAddEditDialog or on the play
  /// icon in the second audio player line which exist if a picture is
  /// displayed instead the regular play/pause icon.
  ///
  /// {commentEndPositionInTenthOfSeconds} is used by the AudioPlayerVM
  /// Timer to determine when the comment to play will end. If no value
  /// is provided, the AudioPlayerVM Timer will not be started. Using a
  /// Timer is the only way to enable a playing comment to be ended if
  /// the AudioLearn application is in the background or if the
  /// smartphone is turned off.
  Future<void> playCurrentAudio({
    bool rewindAudioPositionBasedOnPauseDuration = true,
    bool isFromAudioPlayerView = false,
    int commentEndPositionInTenthOfSeconds = -1,
  }) async {
    _commentEndPositionInTenthOfSeconds = commentEndPositionInTenthOfSeconds;

    List<Playlist> selectedPlaylistsLst =
        _playlistListVM.getSelectedPlaylists();

    if (_currentAudio == null && selectedPlaylistsLst.isNotEmpty) {
      // the case if the AudioPlayerView is opened directly by
      // dragging to it or clicking on the title or sub title
      // of an audio and not after the user has clicked on the
      // Playlist Download View audio play icon button.
      //
      // Getting the first selected playlist makes sense since
      // currently only one playlist can be selected at a time
      // in the PlaylistDownloadView.
      _currentAudio = selectedPlaylistsLst.first
          .getCurrentOrLastlyPlayedAudioContainedInPlayableAudioLst();
    }

    if (_currentAudio == null) {
      // the case if no audio in the selected playlist was ever played
      return;
    }

    String audioFilePathName = _currentAudio!.filePathName;

    // Check if the file exists before attempting to play it
    if (File(audioFilePathName).existsSync()) {
      // The protection again the alarm or phone call is deactivated
      // in order to enable position button and slider usage after
      // the audio was paused.
      if ((isFromAudioPlayerView ||
              _commentEndPositionInTenthOfSeconds != -1) &&
          _wasAudioPlayersStopped) {
        // Set the source again since clicking on the pause icon
        // stopped the audio player.
        await _audioPlayer
            .setSource(DeviceFileSource(_currentAudio!.filePathName));

        // Setting the value to false avoids that the audioplayers source
        // is set again when the user clicks on another position button or
        // on the audio slider.
        _wasAudioPlayersStopped = false;
      }

      if (rewindAudioPositionBasedOnPauseDuration) {
        await _rewindAudioPositionBasedOnPauseDuration();
      }

      await _audioPlayer.play(DeviceFileSource(audioFilePathName));
      await _audioPlayer.setPlaybackRate(_currentAudio!.audioPlaySpeed);

      // Starting a Timer if this is a comment in order to enable
      // the comment to be ended if the AudioLearn application is in
      // the background or if the smartphone is turned off.
      if (_commentEndPositionInTenthOfSeconds != -1) {
        _startCommentEndTimer();
      }

      _currentAudio!.isPlayingOrPausedWithPositionBetweenAudioStartAndEnd =
          true;
      _currentAudio!.isPaused = false;

      // This causes the audioPausedDateTime to be updated when the audio is played.
      // So, the listened on date is correctly updated when the audio starts playing.
      _currentAudio!.audioPausedDateTime = DateTime.now();

      updateAndSaveCurrentAudio();

      currentAudioPausedDateTimeNotifier.value =
          _currentAudio!.audioPausedDateTime;

      // Prevent Windows sleep during playback
      WindowsSleepPreventionService.preventSleep();

      AndroidBatteryOptimizationService.startForegroundService();

      // Necessary so that the play/pause icon is updated after
      // clicking on it
      currentAudioPlayPauseNotifier.value = true; // true means the play/pause
      //                                             button will be set to pause
      currentAudioPositionNotifier.value = _currentAudioPosition;
    }
  }

  /// [resetCommentEndPositionInTenthOfSeconds] set to false solves playing comment whose end position correspond
  /// to the audio duration. In this case, the comment end position is not reset to -1 and the next audio does
  /// not start playing.
  Future<void> pause({
    bool resetCommentEndPositionInTenthOfSeconds = true,
  }) async {
    // Cancel comment timer when pausing
    _cancelCommentEndTimer(
      letAudioPlayTillItsEnd: !resetCommentEndPositionInTenthOfSeconds,
    );

    if (resetCommentEndPositionInTenthOfSeconds) {
      _commentEndPositionInTenthOfSeconds = -1;
    }

    // True if the user clicked on pause while the audio is still playing
    // till its end after the automatic end of a comment. In this case,
    // _wasAudioPlayersStopped is already true although the audio player
    // was not stopped.
    final bool mustStopPlayingAudio =
        resetCommentEndPositionInTenthOfSeconds && isPlaying;

    if (_wasAudioPlayersStopped && !mustStopPlayingAudio) {
      // Avoid executing _audioPlayer.stop() several times, which
      // causes an error due to an audioplayers is disposed exception
      // in the integration tests.
      return;
    }

    _wasAudioPlayersStopped = true;
    
    if (!_isCommentSequencePlaying) {
      AndroidBatteryOptimizationService.stopForegroundService();
    }
    // Restore normal sleep behavior when paused
    WindowsSleepPreventionService.allowSleep();

    // Storing the current audio position before stopping the audio
    // is necessary since after the audio is stopped, the audio
    // position is set to 0 in the AudioPlayer.onPositionChanged
    // listener.
    int currentAudioPositionSecondsBeforeAudioPlayerStop =
        _currentAudioPosition.inSeconds;

    // Calling _audioPlayer.stop() instead of _audioPlayer.pause()
    // avoids that the paused audio starts when an alarm or a call
    // happens on the smartphone. This requires to call _audioPlayer.
    // setSource() in the playCurrentAudio() method ...
    try {
      // Avoid also error in integration tests.
      await _audioPlayer.stop();
    } catch (e) {
      // ignore: avoid_print
      print('***** AudioPlayerVM.pause() error: $e');
      return;
    }

    if (_currentAudio !=
            null && // necessary to avoid the error when deleting a playing audio
        _currentAudio!.isPlayingOrPausedWithPositionBetweenAudioStartAndEnd) {
      _currentAudio!.isPaused = true;
      _currentAudio!.audioPositionSeconds =
          currentAudioPositionSecondsBeforeAudioPlayerStop;
      _currentAudio!.audioPausedDateTime = DateTime.now();
    }

    updateAndSaveCurrentAudio();
    _commentVM.undoAllRecordedCommentPlayCommands(
      playlistListVM: _playlistListVM,
    );

    // Necessary so that the play/pause icon is updated after
    // clicking on it
    currentAudioPlayPauseNotifier.value = false; // false means the play/pause
    //                                              button will be set to play

    // Necessary so that the listened on date time displayed in the
    // playlist download view is updated after clicking on pause
    currentAudioPausedDateTimeNotifier.value =
        _currentAudio?.audioPausedDateTime;
  }

  /// This method is useful when the playing comment reach its end and the application
  /// is in the background or the smartphone is turned off.
  void _startCommentEndTimer() {
    _cancelCommentEndTimer(); // Cancel any existing timer

    // Use _currentAudioPosition (updated by modifyAudioPlayerPosition) instead of
    // _currentAudio!.audioPositionSeconds which is only updated by onPositionChanged
    // while playing and therefore may not reflect a recent seek.
    double audioPlaySpeed = _currentAudio!.audioPlaySpeed;
    int currentPositionInTenths = _currentAudioPosition.inMilliseconds ~/ 100;
    int timeUntilEndInTenthsOfSeconds =
        _commentEndPositionInTenthOfSeconds - currentPositionInTenths;

    if (audioPlaySpeed != 1.0) {
      if (audioPlaySpeed <= 1.5) {
        timeUntilEndInTenthsOfSeconds += 10;
      } else if (audioPlaySpeed < 1.8) {
        timeUntilEndInTenthsOfSeconds += 12;
      } else {
        timeUntilEndInTenthsOfSeconds += 15;
      }
    }

    timeUntilEndInTenthsOfSeconds =
        ((timeUntilEndInTenthsOfSeconds / audioPlaySpeed).ceil());

    Duration timeUntilEnd = Duration(
      milliseconds: timeUntilEndInTenthsOfSeconds * 100,
    );

    if (timeUntilEndInTenthsOfSeconds > 0) {
      _commentEndTimer = Timer(timeUntilEnd, () {
        // If the comment ends at the audio end, pause() does not stop the
        // audio player (see _cancelCommentEndTimer()), so the audio keeps
        // playing till its end. In that case,
        // _commentEndPositionInTenthOfSeconds must not be reset to -1,
        // otherwise the onPlayerComplete listener starts the next audio.
        final bool isCommentEndingAtAudioEnd = _currentAudioPosition >=
            _currentAudioTotalDuration - const Duration(seconds: 2);

        pause(
          resetCommentEndPositionInTenthOfSeconds: !isCommentEndingAtAudioEnd,
        );
      });
    }
  }

  /// [letAudioPlayTillItsEnd] is true only if the playing comment reached
  /// its end by itself, and not if the user clicked on a pause button.
  void _cancelCommentEndTimer({
    bool letAudioPlayTillItsEnd = false,
  }) {
    if (_commentEndTimer != null) {
      _commentEndTimer!.cancel();
      _commentEndTimer = null;
    }

    // Useful in order to ensure that in this situation,
    // the audio position is correctly displayed as ended
    // in the PlaylistDownloadView screen.
    if (letAudioPlayTillItsEnd &&
        _commentEndPositionInTenthOfSeconds != -1 &&
        _currentAudio != null &&
        _currentAudioPosition >=
            _currentAudioTotalDuration - const Duration(seconds: 2)) {
      // The next line solves the bug which caused a comment whose end position
      // was equal to the audio duration to not play till its end but was
      // stopped 2 seconds before its end.
      _wasAudioPlayersStopped = true;

      _setCurrentAudioToEndPosition();
    }
  }

  /// Method called when the user clicks on the '<<' or '>>'
  /// 10 seconds or 1 minute buttons.
  ///
  /// {positiveOrNegativeDuration} is the duration to be added or
  /// subtracted to the current audio position.
  ///
  /// {isUndoRedo} is true when the method is called by the AudioPlayerVM
  /// undo or redo methods. In this case, the method does not add a
  /// command to the undo list.
  Future<void> changeAudioPlayPosition({
    required int posOrNegPositionModificationInSeconds,
    bool isUndoRedo = false,
  }) async {
    if (_wasAudioPlayersStopped) {
      // Set the source again since clicking on the pause icon
      // or reaching the audio end stopped the audio player.
      await _audioPlayer
          .setSource(DeviceFileSource(_currentAudio!.filePathName));

      // Setting the value to false avoids that the audioplayers source
      // is set again when the user clicks on another position button or
      // on the audio slider.
      _wasAudioPlayersStopped = false;
    }

    int correctedPosOrNegPositionModificationInMicroseconds =
        (posOrNegPositionModificationInSeconds *
                1000000 *
                _currentAudio!.audioPlaySpeed)
            .round();
    Duration newAudioPosition = _currentAudioPosition +
        Duration(
            microseconds: correctedPosOrNegPositionModificationInMicroseconds);

    // Check if the new audio position is within the audio duration.
    // If not, set the audio position to the beginning or the end
    // of the audio. This is necessary to avoid a slider error.
    //
    // This fixes the bug when clicking on >> after having clicked
    // on >| or clicking on << after having clicked on |<.
    //
    // Total duration of audio
    Duration currentAudioDuration = _currentAudio!.audioDuration;

    if (newAudioPosition < Duration.zero) {
      newAudioPosition = Duration.zero;
    } else if (newAudioPosition > currentAudioDuration) {
      newAudioPosition = currentAudioDuration;
    }

    _modifyCurrentAudioPlayingOrPausedWithPositionBetweenAudioStartAndEnd(
      newAudioPosition: newAudioPosition,
    );

    if (!isUndoRedo) {
      addUndoCommand(
        newDurationPosition: newAudioPosition,
      );
    }

    _currentAudioPosition = newAudioPosition;

    // necessary so that the audio position is stored on the
    // audio
    _currentAudio!.audioPositionSeconds = newAudioPosition.inSeconds;

    // setting the audio paused date time to now avoid that if you play the
    // audio after having changed its position by clicking on << or >>
    // button, the audio is rewinded maybe half a minute ...
    _currentAudio!.audioPausedDateTime = DateTime.now();

    await modifyAudioPlayerPosition(
      durationPosition: _currentAudioPosition,
    );

    // now, when clicking on position buttons, the playlist.json file
    // is updated
    updateAndSaveCurrentAudio();
  }

  /// Method called when the user clicks on the audio slider or on the
  /// audio position buttons (<<, >>, |<, >|). The utility of this method
  /// is to set the current audio
  /// isPlayingOrPausedWithPositionBetweenAudioStartAndEnd value. This
  /// instance variable is used to modify the inkwell audio play icon color
  /// in the AudioListItemWidget used in the PlaylistDownloadView.
  void _modifyCurrentAudioPlayingOrPausedWithPositionBetweenAudioStartAndEnd({
    required Duration newAudioPosition,
  }) {
    // The position is compared in whole seconds since it is stored this
    // way in Audio.audioPositionSeconds. This guarantees that the play
    // icon color is coherent with Audio.wasFullyListened().
    if (newAudioPosition > Duration.zero &&
        Duration(seconds: newAudioPosition.inSeconds) <
            (_currentAudio!.audioDuration -
                Duration(seconds: kFullyListenedBufferSeconds))) {
      _currentAudio!.isPlayingOrPausedWithPositionBetweenAudioStartAndEnd =
          true;
    } else {
      _currentAudio!.isPlayingOrPausedWithPositionBetweenAudioStartAndEnd =
          false;
    }
  }

  /// Method called when the user clicks on the audio slider.
  ///
  /// {durationPosition} is the new audio position.
  Future<void> slideToAudioPlayPosition({
    required Duration durationPosition,
    bool isUndoRedo = false,
  }) async {
    if (_wasAudioPlayersStopped) {
      // Set the source again since clicking on the pause icon
      // stopped the audio player.
      await _audioPlayer
          .setSource(DeviceFileSource(_currentAudio!.filePathName));

      // Setting the value to false avoids that the audioplayers source
      // is set again when the user clicks on another position button or
      // on the audio slider.
      _wasAudioPlayersStopped = false;
    }

    // setting the audio paused date time to now avoid that if you play the
    // audio after having changed the position clicking on the slider, the
    // audio is rewinded maybe half a minute ...
    _currentAudio!.audioPausedDateTime = DateTime.now();

    await goToAudioPlayPosition(
      durationPosition: durationPosition,
    );
  }

  /// Method called after clicking on the audio title or when
  /// the user clicks on the audio slider. Also called when
  /// clicking on the undo or redo buttons.
  ///
  /// {durationPosition} is the new audio position.
  ///
  /// {isUndoRedo} is true when the method is called by the
  /// AudioPlayerVM undo or redo methods as well as when the
  /// method is called after clicking on the audio title. In
  /// this case, the method does not add a command to the
  /// undo list.
  Future<void> goToAudioPlayPosition({
    required Duration durationPosition,
    bool isUndoRedo = false,
  }) async {
    _modifyCurrentAudioPlayingOrPausedWithPositionBetweenAudioStartAndEnd(
      newAudioPosition: durationPosition,
    );

    if (!isUndoRedo) {
      addUndoCommand(
        newDurationPosition: durationPosition,
      );
    }

    _currentAudioPosition = durationPosition; // Immediately update the position

    // necessary so that the audio position is stored on the
    // audio
    _currentAudio!.audioPositionSeconds = _currentAudioPosition.inSeconds;

    // This method must be executed even if the audio player plugin
    // position is set in the _rewindAudioPositionBasedOnPauseDuration()
    // method called by the playCurrentAudio() method. This is necessary
    // so that if we click on the slider or on an audio position button
    // while the audio is playing, the audio play position is changed.
    await modifyAudioPlayerPosition(
      durationPosition: durationPosition,
    );
  }

  /// This method is called also by CommentAddEditDialog, CommentListAddDialog and
  /// PlaylistCommentListDialog. In those cases, [addUndoCommand] is set to true
  /// so that the audio position modified by playing a comment can be undone by
  /// clicking on the audio player view undo button.
  ///
  /// The method is redefined in AudioPlayerVMTestVersion in order to avoid using
  /// the audio player plugin in unit tests.
  Future<void> modifyAudioPlayerPosition({
    required Duration durationPosition,
    bool isUndoCommandToAdd = false,
  }) async {
    if (isUndoCommandToAdd) {
      addUndoCommand(
        newDurationPosition: durationPosition,
      );
    }

    if (!File(_currentAudio!.filePathName).existsSync()) {
      // If File(audioFilePathName).existsSync() is false, this means
      // that the audio file was deleted. This can happen when the user
      // deletes the audio file in the file explorer or when the user
      // executes the 'Restore Playlists, Comments and Settings' menu.
      // In this situation, the displayed playlist audios are not
      // playable (no mp3 file available).

      return;
    }

    if (_wasAudioPlayersStopped) {
      // Set the source again since clicking on the pause icon
      // stopped the audio player.
      await _audioPlayer
          .setSource(DeviceFileSource(_currentAudio!.filePathName));

      // Setting the value to false avoids that the audioplayers source
      // is set again after it was re-set.
      _wasAudioPlayersStopped = false;
    }

    _currentAudioPosition = durationPosition;

    try {
      await _audioPlayer.seek(durationPosition);
    } catch (e) {
      // ignore: avoid_print
      print('***** AudioPlayerVM.modifyAudioPlayerPosition() error: $e');
    }

    // Necessary so that the audio position is updated in the
    // position text fields and the slider in the AudioPlayerView
    // screen.
    currentAudioPositionNotifier.value = durationPosition;
  }

  /// This method is not private since it is called in the mock subclass
  /// AudioPlayerVMTestVersion.
  void addUndoCommand({
    required Duration newDurationPosition,
  }) {
    Command command = SetAudioPositionCommand(
      audioPlayerVM: this,
      oldDurationPosition: _currentAudioPosition,
      newDurationPosition: newDurationPosition,
    );

    _undoList.add(command);
  }

  /// Method called when the user clicks on the |< icon.
  ///
  /// {isUndoRedo} is true when the method is called by the AudioPlayerVM
  /// undo or redo methods. In this case, the method does not add a
  /// command to the undo list.
  Future<void> skipToStart({
    bool isUndoRedo = false,
    bool isFromAudioPlayerView = false,
    bool isAfterRewindingAudioPosition = false,
  }) async {
    if (isFromAudioPlayerView && _wasAudioPlayersStopped) {
      // Set the source again since clicking on the pause icon
      // stopped the audio player.
      await _audioPlayer
          .setSource(DeviceFileSource(_currentAudio!.filePathName));

      // Setting the value to false avoids that the audioplayers source
      // is set again when the user clicks on another position button or
      // on the audio slider.
      _wasAudioPlayersStopped = false;
    }

    if (!isAfterRewindingAudioPosition && // in rewinding situation, setting
        // the current audio to the previous audio is an error
        _currentAudioPosition.inSeconds == 0) {
      // situation when the user clicks on |< when the audio
      // position is at audio start. The case if the user clicked
      // twice on the |< icon. In this case, the previous audio
      // is set.
      await _setPreviousAudio();

      currentAudioPositionNotifier.value = _currentAudioPosition;

      return;
    }

    if (!isUndoRedo) {
      addUndoCommand(
        newDurationPosition: Duration.zero,
      );
    }

    _currentAudioPosition = Duration.zero;

    // necessary so that the audio position is stored on the
    // audio
    _currentAudio!.audioPositionSeconds = _currentAudioPosition.inSeconds;

    _currentAudio!.isPlayingOrPausedWithPositionBetweenAudioStartAndEnd = false;

    updateAndSaveCurrentAudio();

    await modifyAudioPlayerPosition(
      durationPosition: _currentAudioPosition,
    );
  }

  /// Method called when the user clicks on the >| icon button located
  /// on the audio player view, either the first time or the second time.
  ///
  /// {isUndoRedo} is true when the method is called by the AudioPlayerVM
  /// undo or redo methods. In this case, the method does not add a
  /// command to the undo list.
  Future<void> skipToEndAndPlay({
    bool isUndoRedo = false,
  }) async {
    if (_currentAudio == null) {
      return;
    }

    if (_wasAudioPlayersStopped) {
      // Set the source again since clicking on the pause icon
      // stopped the audio player.
      await _audioPlayer
          .setSource(DeviceFileSource(_currentAudio!.filePathName));

      // Setting the value to false avoids that the audioplayers source
      // is set again when the user clicks on another position button or
      // on the audio slider.
      _wasAudioPlayersStopped = false;
    }

    if (_currentAudioPosition == _currentAudioTotalDuration) {
      // Situation when the user clicks on >| when the audio
      // position is at audio end. This is also the case when
      // the user clicks twice on the >| icon.
      //
      // Before playing the next audio, the current audio is
      // saved in its enclosed playlist json file ...
      await _playNextAudio();

      return;
    }

    // Part of method executed when the user click the first time
    // on the >| icon button

    if (!isUndoRedo) {
      addUndoCommand(
        newDurationPosition: _currentAudioTotalDuration,
      );
    }

    _currentAudioPosition = _currentAudioTotalDuration;

    _setCurrentAudioToEndPosition();
    updateAndSaveCurrentAudio();

    await modifyAudioPlayerPosition(
      durationPosition: _currentAudioTotalDuration,
    );
  }

  /// Method called when _audioPlayer.onPlayerComplete happens,
  /// i.e. when the current audio is terminated or when
  /// skipToEndAndPlay() is executed after the user clicked
  /// the second time on the >| icon button.
  Future<void> _playNextAudio() async {
    _setCurrentAudioToEndPosition();
    updateAndSaveCurrentAudio();

    if (_commentEndPositionInTenthOfSeconds != -1) {
      // In this situation, if a comment is playing and arrives to the
      // audio end, the next audio is not played.

      // necessary so that the play/pause icon is updated to play.
      // Otherwise, the icon remains at pause value.
      currentAudioPlayPauseNotifier.value = false;

      await modifyAudioPlayerPosition(
        durationPosition: _currentAudioTotalDuration,
      );

      return;
    }

    if (await _setNextNotFullyPlayedAudioAsCurrentAudio()) {
      await playCurrentAudio(
        // it makes sense that if the next played is partially played,
        // it is rewinded according to the time elapsed since it was
        // paused.
        rewindAudioPositionBasedOnPauseDuration: true,
      );
    }
  }

  void _setCurrentAudioToEndPosition() {
    // Solves the problem that once the audio reached its end,
    // clicking on the audio position buttons or on the audio
    // slider did not change the audio position.
    if (_commentEndPositionInTenthOfSeconds == -1) {
      _wasAudioPlayersStopped = true;
    }

    // since the current audio is no longer playing, the isPaused
    // attribute is set to true

    _currentAudio!.isPaused = true;
    _currentAudio!.audioPausedDateTime = DateTime.now();

    // This should fix the problem when the application plays an audio
    // till its end and due to a problem of the audioplayer plugin, the
    // next audio is not played. When reopening the smartphone after
    // a long time, the audio is not positioned at the end of the audio.
    _currentAudio!.audioPositionSeconds =
        _currentAudio!.audioDuration.inSeconds;

    // set to false since the audio playing position is set to
    // audio end
    _currentAudio!.isPlayingOrPausedWithPositionBetweenAudioStartAndEnd = false;
  }

  /// Method called in AudioPlayerView.didChangeAppLifecycleState(
  /// AppLifecycleState state) method when the app is paused (screen turns off
  /// oe user select another app) or becomes inactive (is closed).
  ///
  /// Method called as well in several AudioPlayerVM methods.
  void updateAndSaveCurrentAudio() {
    if (_currentAudio == null) {
      return; // the case if "No audio selected" audio title is displayed
      //         and the app becomes inactive
    }

    _currentAudioLastSaveDateTime = DateTime.now();

    Playlist? currentAudioPlaylist = _currentAudio!.enclosingPlaylist;

    JsonDataService.saveToFile(
      model: currentAudioPlaylist,
      path: currentAudioPlaylist!.getPlaylistDownloadFilePathName(),
    );
  }

  /// The returned list is ordered by download date if no sort/filter parms
  /// is applicable, placing the first downloaded audio at the begining of the
  /// list and the latest downloaded audio at end of list, so reversing
  /// the playlist playable audio list.
  ///
  /// If sort/filter parms are applicable, the list is ordered by the
  /// sort/filter parms.
  ///
  /// playableAudioLst order: [available audio last downloaded, ...,
  ///                          available audio first downloaded]
  ///
  /// Example:
  ///
  /// playableAudioList
  /// 24 nov
  /// 21 nov
  /// 5 nov
  /// 28 oct
  ///
  /// playable audio ordered by download date
  /// 28 oct
  /// 5 nov
  /// 21 nov
  /// 24 nov
  List<Audio> getPlayableAudiosApplyingSortFilterParameters({
    required AudioLearnAppViewType audioLearnAppViewType,
  }) {
    List<Playlist> selectedPlaylists = _playlistListVM.getSelectedPlaylists();

    if (selectedPlaylists.isEmpty) {
      // the case if no playlist is selected. Solves
      // AudioPlayerView integration test no playlist
      // selected or no playlist exist failure.
      return [];
    }

    return _playlistListVM
        .getSelectedPlaylistPlayableAudioApplyingSortFilterParameters(
      audioLearnAppViewType: audioLearnAppViewType,
    );
  }

  /// Method used by AudioPlayableListDialog if the 'Exclude fully played audio
  /// checkbox is checked in order to get the not fully played audios of the
  /// selected playlist.
  List<Audio> getNotFullyPlayedAudiosApplyingSortFilterParameters({
    required AudioLearnAppViewType audioLearnAppViewType,
  }) {
    return _playlistListVM
        .getSelectedPlaylistNotFullyPlayedAudioApplyingSortFilterParameters(
      audioLearnAppViewType: audioLearnAppViewType,
    );
  }

  List<SortingItem> getSortingItemLstForViewType(
      AudioLearnAppViewType audioLearnAppViewType) {
    return _playlistListVM.getSortingItemLstForViewType(audioLearnAppViewType);
  }

  String? getCurrentAudioTitleWithDuration() {
    if (_currentAudio == null) {
      return null;
    }

    return '${_currentAudio!.validVideoTitle}\n${_currentAudio!.durationImpactedByPlaySpeed().HHmmssZeroHH()}';
  }

  Future<void> changeAudioPlaySpeed(double speed) async {
    if (_currentAudio == null) return;
    _currentAudio!.audioPlaySpeed = speed;
    await _audioPlayer.setPlaybackRate(speed);
    // _currentAudioTotalDuration is raw audioDuration — unchanged by speed
    currentAudioTitleNotifier.value = getCurrentAudioTitleWithDuration();

    currentAudioPositionNotifier.value = _currentAudioPosition;
    updateAndSaveCurrentAudio();
  }

  void undo() {
    if (_undoList.isNotEmpty) {
      Command command = _undoList.removeLast();
      command.undo();
      _redoList.add(command);
    }
  }

  void redo() {
    if (_redoList.isNotEmpty) {
      Command command = _redoList.removeLast();
      command.redo();
      _undoList.add(command);
    }
  }

  /// Method used to activate or deactivate the AudioPlayerView
  /// undo button
  bool isUndoListEmpty() {
    return _undoList.isEmpty;
  }

  /// Method used to activate or deactivate the AudioPlayerView
  /// redo button
  bool isRedoListEmpty() {
    return _redoList.isEmpty;
  }

  void startCommentSequence() {
    _isCommentSequencePlaying = true;
  }

  void endCommentSequence() {
    if (!_isCommentSequencePlaying) {
      return;
    }

    _isCommentSequencePlaying = false;

    if (!isPlaying) {
      AndroidBatteryOptimizationService.stopForegroundService();
    }
  }  
}