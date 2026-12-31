// lib/viewmodels/audio_extractor_vm.dart
import 'dart:io';

import 'package:audiolearn/constants.dart';
import 'package:audiolearn/services/settings_data_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:logger/logger.dart';
import 'package:path/path.dart' as path;

import '../l10n/app_localizations.dart';
import '../models/audio.dart';
import '../models/audio_with_segments.dart';
import '../models/comment.dart';
import '../models/extract_mp3_audio_file.dart';
import '../models/audio_segment.dart';
import '../models/extraction_result.dart';
import '../models/playlist.dart';
import '../services/audio_extractor_service.dart';
import '../utils/time_format_util.dart';
import 'audio_download_vm.dart';
import 'comment_vm.dart';

class AudioExtractorVM extends ChangeNotifier {
  // ── Single-file mode (unchanged) ────────────────────────────────────────────
  ExtractMp3AudioFile _audioFile = ExtractMp3AudioFile();
  ExtractMp3AudioFile get audioFile => _audioFile;

  final List<AudioSegment> _segments = [];
  List<AudioSegment> get segments => List.unmodifiable(_segments);

  ExtractionResult _extractionResult = ExtractionResult.initial();
  ExtractionResult get extractionResult => _extractionResult;

  late Audio _currentAudio;
  Audio get currentAudio => _currentAudio;
  set currentAudio(Audio audio) {
    _currentAudio = audio;
  }

  late CommentVM _commentVMlistenTrue;
  set commentVMlistenTrue(CommentVM commentVMlistenTrue) {
    _commentVMlistenTrue = commentVMlistenTrue;
  }

  late List<Comment> _commentsLst;
  List<Comment> get commentsLst => _commentsLst;
  set commentsLst(List<Comment> commentsLst) {
    _commentsLst = commentsLst;
  }

  AudioSegment? _currentSegment;
  AudioSegment? get currentSegment => _currentSegment;
  set currentSegment(AudioSegment? segment) {
    _currentSegment = segment;
    notifyListeners();
  }

  double get totalDuration {
    return _segments
        .where((s) => !s.deleted) // Filtering the not deleted segments
        .fold(
          0.0,
          (sum, s) =>
              sum +
              TimeFormatUtil.normalizeToTenths(s.duration / s.playSpeed) +
              TimeFormatUtil.normalizeToTenths(s.silenceDuration),
        );
  }

  int get segmentCount => _segments.length;

  final List<AudioWithSegments> _multiAudios = [];
  List<AudioWithSegments> get multiAudios => List.unmodifiable(_multiAudios);
  bool get isMultiAudioMode => _multiAudios.isNotEmpty;
  double? _previewSegmentDuration;
  double? get previewSegmentDuration => _previewSegmentDuration;

  final Logger _logger = Logger();

  void setAudioFile({
    required String path,
    required String name,
    required double duration,
  }) {
    _audioFile = ExtractMp3AudioFile(
      path: path,
      name: name,
      duration: duration,
    );
    _segments.clear();
    _extractionResult = ExtractionResult(
      status: ExtractionStatus.none,
      message: 'File selected: $name',
    );

    notifyListeners();
  }

  void addSegment(AudioSegment segment) {
    final normalized = AudioSegment(
      startPosition: TimeFormatUtil.normalizeToTenths(
        segment.startPosition,
      ),
      endPosition: TimeFormatUtil.normalizeToTenths(
        segment.endPosition,
      ),
      silenceDuration: TimeFormatUtil.normalizeToTenths(
        segment.silenceDuration,
      ),
      playSpeed: segment.playSpeed,
      fadeInDuration: TimeFormatUtil.normalizeToTenths(
        // NEW
        segment.fadeInDuration,
      ),
      soundReductionPosition: TimeFormatUtil.normalizeToTenths(
        segment.soundReductionPosition,
      ),
      soundReductionDuration: TimeFormatUtil.normalizeToTenths(
        segment.soundReductionDuration,
      ),
      volume: segment.volume,
      commentId: segment.commentId,
      commentTitle: segment.commentTitle,
      deleted: segment.deleted,
    );
    _segments.add(normalized);

    notifyListeners();
  }

  void updateSegment({
    required int index,
    required AudioSegment segment,
    bool updateAudioCommentsLst = true,
  }) {
    if (index >= 0 && index < _segments.length) {
      final AudioSegment normalizedSegment = AudioSegment(
        startPosition: TimeFormatUtil.normalizeToTenths(
          segment.startPosition,
        ),
        endPosition: TimeFormatUtil.normalizeToTenths(
          segment.endPosition,
        ),
        silenceDuration: TimeFormatUtil.normalizeToTenths(
          segment.silenceDuration,
        ),
        playSpeed: segment.playSpeed,
        fadeInDuration: TimeFormatUtil.normalizeToTenths(
          // NEW
          segment.fadeInDuration,
        ),
        soundReductionPosition: TimeFormatUtil.normalizeToTenths(
          segment.soundReductionPosition,
        ),
        soundReductionDuration: TimeFormatUtil.normalizeToTenths(
          segment.soundReductionDuration,
        ),
        volume: segment.volume,
        commentId: segment.commentId,
        commentTitle: segment.commentTitle,
        deleted: segment.deleted,
      );

      _segments[index] = normalizedSegment;

      // Updating the corresponding comment

      Comment comment = _commentsLst.firstWhere(
        (c) => c.id == normalizedSegment.commentId,
      );
      comment.lastUpdateDateTime = DateTime.now();
      comment.title = normalizedSegment.commentTitle;
      comment.commentStartPositionInTenthOfSeconds =
          (normalizedSegment.startPosition * 10).toInt();
      comment.commentEndPositionInTenthOfSeconds =
          (normalizedSegment.endPosition * 10).toInt();
      comment.silenceDuration = normalizedSegment.silenceDuration;
      comment.playSpeed = normalizedSegment.playSpeed;
      comment.fadeInDuration = normalizedSegment.fadeInDuration;
      comment.soundReductionPosition = normalizedSegment.soundReductionPosition;
      comment.soundReductionDuration = normalizedSegment.soundReductionDuration;
      comment.volume = normalizedSegment.volume;
      comment.deleted = normalizedSegment.deleted;

      if (updateAudioCommentsLst) {
        _commentVMlistenTrue.updateAudioCommentsLst(
          commentedAudio: _currentAudio,
          updateCommentsLst: _commentsLst,
        );
      }

      notifyListeners();
    }
  }

  void removeSegment({
    required int segmentToRemoveIndex,
  }) {
    if (segmentToRemoveIndex >= 0 && segmentToRemoveIndex < _segments.length) {
      AudioSegment removedSegment = _segments[segmentToRemoveIndex];
      removedSegment.deleted = true;

      // Updating the corresponding comment
      updateSegment(
        index: segmentToRemoveIndex,
        segment: removedSegment,
      );

      _segments.removeAt(segmentToRemoveIndex);

      notifyListeners();
    }
  }

  void clearAllSegments() {
    int index = 0;

    for (final segment in _segments) {
      segment.deleted = true;
      updateSegment(
        index: index,
        segment: segment,
        updateAudioCommentsLst: false,
      );
      index++;
    }

    // Update the comments list which was not updated during the above
    // loop
    _commentVMlistenTrue.updateAudioCommentsLst(
      commentedAudio: _currentAudio,
      updateCommentsLst: _commentsLst,
    );

    _segments.clear();

    notifyListeners();
  }

  void setError(String errorMessage) {
    _extractionResult = ExtractionResult.error(errorMessage);
    notifyListeners();
  }

  Future<void> extractMP3ToDirectory({
    required SettingsDataService settingsDataService,
    required bool inMusicQuality,
    required String extractedMp3FileName,
  }) async {
    try {
      // Necessary so that the CircularProgressIndicator is displayed
      // in the audio extractor dialog
      startProcessing();

      // Clear preview duration for full extraction
      _previewSegmentDuration = null;

      final String actualTargetDir =
          "${settingsDataService.get(settingType: SettingType.dataLocation, settingSubType: DataLocation.appSettingsPath)}${path.separator}$kSavedPlaylistsDirName${path.separator}MP3";

      final Directory targetDirectory = Directory(actualTargetDir);

      if (!targetDirectory.existsSync()) {
        targetDirectory.createSync(recursive: true);
      }

      final String outputPathFileName =
          "$actualTargetDir${path.separator}$extractedMp3FileName";

      final Map<String, dynamic> result =
          await AudioExtractorService.extractAudioSegments(
        inputPath: _audioFile.path!,
        outputPathFileName: outputPathFileName,
        segments: _segments,
        inMusicQuality: inMusicQuality,
      );

      if (result['success'] == true) {
        _extractionResult = ExtractionResult.success(
          result['outputPath']!,
        );
      } else {
        _extractionResult = ExtractionResult.error(result['message']);
      }
      notifyListeners();
    } catch (e) {
      _extractionResult = ExtractionResult.error(
        'Error during extraction: $e',
      );
      notifyListeners();
    }
  }

  /// True is returned when the extracted audio file is added to the
  /// target playlist, false otherwise. False is returned if the audio
  /// file to add already exists in the target playlist directory.
  Future<bool> extractMP3ToPlaylist({
    required BuildContext context,
    required AudioDownloadVM audioDownloadVMlistenFalse,
    required Audio currentAudio,
    required Playlist targetPlaylist,
    required String extractedMp3FileName,
    required bool inMusicQuality,
    required double totalDuration,
  }) async {
    final String outputPathFileName =
        '${targetPlaylist.downloadPath}${Platform.pathSeparator}$extractedMp3FileName';

    try {
      // Necessary so that the CircularProgressIndicator is displayed
      // in the audio extractor dialog
      startProcessing();

      // Clear preview duration for full extraction
      _previewSegmentDuration = null;

      if (File(outputPathFileName).existsSync()) {
        // the case if the audio file to add already exist in the target
        // playlist directory
        return false;
      }

      final Map<String, dynamic> result =
          await AudioExtractorService.extractAudioSegments(
        inputPath: _audioFile.path!,
        outputPathFileName: outputPathFileName,
        segments: _segments,
        inMusicQuality: inMusicQuality,
      );

      if (result['success'] == true) {
        _extractionResult = ExtractionResult.success(
          result['outputPath']!,
        );
      } else {
        _extractionResult = ExtractionResult.error(result['message']);
      }
      notifyListeners();
    } catch (e) {
      _extractionResult = ExtractionResult.error(
        'Error during extraction: $e',
      );
      notifyListeners();
    }

    await audioDownloadVMlistenFalse.addExtractedAudioFileToPlaylist(
      currentAudio: currentAudio,
      targetPlaylist: targetPlaylist,
      filePathNameToAdd: outputPathFileName,
      inMusicQuality: inMusicQuality,
      totalDuration: totalDuration,
    );

    return true;
  }

  /// Enables to display the CircularProgressIndicator in the audio extractor dialog.
  void startProcessing() {
    _extractionResult = ExtractionResult.processing();
    notifyListeners();
  }

  /// Clears the processing state without overwriting a success or error result.
  void stopProcessing() {
    if (_extractionResult.isProcessing) {
      _extractionResult = ExtractionResult.initial();
      notifyListeners();
    }
  }

  void setMultiAudios(List<AudioWithSegments> audiosWithSegments) {
    _multiAudios.clear();
    _multiAudios.addAll(audiosWithSegments);
    notifyListeners();
  }

  void addMultiAudio(AudioWithSegments audioWithSegments) {
    _multiAudios.add(audioWithSegments);
    notifyListeners();
  }

  void updateMultiAudioSegments(int audioIndex, List<AudioSegment> segments) {
    if (audioIndex >= 0 && audioIndex < _multiAudios.length) {
      _multiAudios[audioIndex] = _multiAudios[audioIndex].copyWith(
        segments: segments,
      );
      notifyListeners();
    }
  }

  void updateMultiAudioSegment({
    required int audioIndex,
    required int segmentIndex,
    required AudioSegment segment,
    required CommentVM commentVMlistenTrue,
  }) {
    if (audioIndex >= 0 && audioIndex < _multiAudios.length) {
      final AudioWithSegments audioWithSegments = _multiAudios[audioIndex];

      if (segmentIndex >= 0 &&
          segmentIndex < audioWithSegments.segments.length) {
        final updatedSegments =
            List<AudioSegment>.from(audioWithSegments.segments);

        final String commentId = segment.commentId;
        final normalized = AudioSegment(
          startPosition:
              TimeFormatUtil.normalizeToTenths(segment.startPosition),
          endPosition: TimeFormatUtil.normalizeToTenths(segment.endPosition),
          silenceDuration:
              TimeFormatUtil.normalizeToTenths(segment.silenceDuration),
          playSpeed: segment.playSpeed,
          fadeInDuration:
              TimeFormatUtil.normalizeToTenths(segment.fadeInDuration),
          soundReductionPosition:
              TimeFormatUtil.normalizeToTenths(segment.soundReductionPosition),
          soundReductionDuration:
              TimeFormatUtil.normalizeToTenths(segment.soundReductionDuration),
          volume: segment.volume,
          commentId: commentId,
          commentTitle: segment.commentTitle,
          deleted: segment.deleted,
        );

        if (!commentId.contains('full_audio_')) {
          // Updating the corresponding comment

          Audio audio = audioWithSegments.audio;
          final List<Comment> commentsLst =
              commentVMlistenTrue.loadAudioComments(
            audio: audio,
          );

          Comment comment = commentsLst.firstWhere(
            (c) => c.id == commentId,
          );
          comment.lastUpdateDateTime = DateTime.now();
          comment.title = normalized.commentTitle;
          comment.commentStartPositionInTenthOfSeconds =
              (normalized.startPosition * 10).toInt();
          comment.commentEndPositionInTenthOfSeconds =
              (normalized.endPosition * 10).toInt();
          comment.silenceDuration = normalized.silenceDuration;
          comment.playSpeed = normalized.playSpeed;
          comment.fadeInDuration = normalized.fadeInDuration;
          comment.soundReductionPosition = normalized.soundReductionPosition;
          comment.soundReductionDuration = normalized.soundReductionDuration;
          comment.volume = normalized.volume;
          comment.deleted = normalized.deleted;

          commentVMlistenTrue.updateAudioCommentsLst(
            commentedAudio: audio,
            updateCommentsLst: commentsLst,
          );
        }

        updatedSegments[segmentIndex] = normalized;
        _multiAudios[audioIndex] =
            audioWithSegments.copyWith(segments: updatedSegments);
        notifyListeners();
      }
    }
  }

  /// Called when the user tap on the Delete text button located in the Remove
  /// Comment dialog of a segment in multi-audio mode.
  void removeMultiAudioSegment({
    required int audioIndex,
    required int segmentIndex,
  }) {
    if (audioIndex >= 0 && audioIndex < _multiAudios.length) {
      final AudioWithSegments audioWithSegments = _multiAudios[audioIndex];

      if (segmentIndex >= 0 &&
          segmentIndex < audioWithSegments.segments.length) {
        final List<AudioSegment> updatedSegments = List<AudioSegment>.from(
            audioWithSegments.segments); // Create a copy of the segments list
        updatedSegments[segmentIndex] =
            updatedSegments[segmentIndex].copyWith(deleted: true);
        _multiAudios[audioIndex] =
            audioWithSegments.copyWith(segments: updatedSegments);

        notifyListeners();
      }
    }
  }

  void clearMultiAudios() {
    _multiAudios.clear();
    notifyListeners();
  }

  double get totalDurationMultiAudio {
    return _multiAudios.fold(
      0.0,
      (sum, audioWithSeg) => sum + audioWithSeg.totalDuration,
    );
  }

  int get totalSegmentCountMultiAudio {
    return _multiAudios.fold<int>(
      0,
      (sum, audioWithSeg) =>
          sum + audioWithSeg.segments.where((s) => !s.deleted).length,
    );
  }

  /// Extract multiple audios into a single MP3 file
  Future<void> extractMultiAudioToDirectory({
    required BuildContext context,
    required SettingsDataService settingsDataService,
    required bool inMusicQuality,
    required String extractedMp3FileName,
  }) async {
    try {
      startProcessing();

      // Clear preview duration for full extraction
      _previewSegmentDuration = null;

      if (!await validateMultiAudioFiles(context: context)) {
        return;
      }

      final String actualTargetDir =
          "${settingsDataService.get(settingType: SettingType.dataLocation, settingSubType: DataLocation.appSettingsPath)}${path.separator}$kSavedPlaylistsDirName${path.separator}MP3";

      final Directory targetDirectory = Directory(actualTargetDir);

      if (!targetDirectory.existsSync()) {
        targetDirectory.createSync(recursive: true);
      }

      final String outputPathFileName =
          "$actualTargetDir${path.separator}$extractedMp3FileName";

      // Convert AudioWithSegments to InputSegments for the service
      final List<InputSegments> inputs = _multiAudios.map((audioWithSeg) {
        return InputSegments(
          inputPath: audioWithSeg.audio.filePathName,
          segments: audioWithSeg.segments
              .where((s) => !s.deleted)
              .toList(), // ✅ Filter deleted
          gainDb: 0.0,
        );
      }).toList();

      final bitrate = inMusicQuality ? '192k' : '64k';

      final result = await AudioExtractorService.extractFromMultipleInputs(
        inputs: inputs,
        outputPath: outputPathFileName,
        encoderBitrate: bitrate,
      );

      if (result['success'] == true) {
        _extractionResult = ExtractionResult.success(
          outputPathFileName, // ✅ FIX: Pass only the path, not the formatted message
        );
      } else {
        final message = result['message'] as String;

        // Check if it's a validation error
        if (message == 'VALIDATION_ERROR' &&
            result['validationError'] != null) {
          final error = result['validationError'] as SegmentValidationError;

          final localizedMessage =
              AppLocalizations.of(context)!.invalidReductionPositionError(
            error.commentTitle,
            TimeFormatUtil.formatSeconds(error.soundReductionPosition),
            TimeFormatUtil.formatSeconds(error.startPosition),
            TimeFormatUtil.formatSeconds(error.fadeStartRelative),
            TimeFormatUtil.formatSeconds(error.segmentDuration),
            TimeFormatUtil.formatSeconds(error.endPosition),
          );

          _extractionResult = ExtractionResult.error(localizedMessage);
        } else {
          _extractionResult = ExtractionResult.error(message);
        }
      }

      notifyListeners();
    } catch (e) {
      _extractionResult = ExtractionResult.error(
        'Error during extraction: $e',
      );

      notifyListeners();
    }
  }

  /// Extracts all multi-audio segments concatenated into one MP3
  /// and adds the result to [targetPlaylist], exactly like
  /// [extractMP3ToPlaylist] does for single-audio mode.
  Future<bool> extractMultiAudioToPlaylist({
    required BuildContext context,
    required AudioDownloadVM audioDownloadVMlistenFalse,
    required Audio currentAudio,
    required Playlist targetPlaylist,
    required String extractedMp3FileName,
    required bool inMusicQuality,
    required double totalDuration,
  }) async {
    startProcessing();

    try {
      // Convert AudioWithSegments to InputSegments for the service
      final List<InputSegments> inputs = _multiAudios.map((audioWithSeg) {
        return InputSegments(
          inputPath: audioWithSeg.audio.filePathName,
          segments: audioWithSeg.segments
              .where((s) => !s.deleted)
              .toList(), // ✅ Filter deleted
          gainDb: 0.0,
        );
      }).toList();

      final String outputPath =
          '${targetPlaylist.downloadPath}${Platform.pathSeparator}$extractedMp3FileName';

      final bitrate = inMusicQuality ? '192k' : '64k';

      final Map<String, dynamic> result =
          await AudioExtractorService.extractFromMultipleInputs(
        inputs: inputs,
        outputPath: outputPath,
        encoderBitrate: bitrate,
      );

      if (result['success'] != true) {
        setError(result['message'] ?? 'Multi-audio extraction failed');
        return false;
      }

      // Register the new audio in the target playlist, same as single-audio
      await audioDownloadVMlistenFalse.addExtractedAudioFileToPlaylist(
        sourcePlaylist: currentAudio.enclosingPlaylist,
        targetPlaylist: targetPlaylist,
        filePathNameToAdd: outputPath,
        inMusicQuality: inMusicQuality,
        totalDuration: totalDuration,
      );

      setExtractionSuccess(outputPath: outputPath);

      return true;
    } catch (e, stack) {
      _logger.e('extractMultiAudioToPlaylist error: $e\n$stack');
      setError('Multi-audio playlist extraction failed: $e');
      return false;
    } finally {
      stopProcessing();
    }
  }

  // ── Multi-input mode (with per-input gain) ─────────────────────────────────
  final List<InputSegments> _multiInputs = [];
  List<InputSegments> get multiInputs => List.unmodifiable(_multiInputs);
  bool get hasMultipleSources => _multiInputs.length > 1;

  void clearMultiInputs() {
    _multiInputs.clear();
    notifyListeners();
  }

  void addMultiInput({
    required String inputPath,
    required List<AudioSegment> segments,
    double gainDb = 0.0,
  }) {
    final normalized = segments
        .map(
          (s) => AudioSegment(
            startPosition: TimeFormatUtil.normalizeToTenths(
              s.startPosition,
            ),
            endPosition: TimeFormatUtil.normalizeToTenths(
              s.endPosition,
            ),
            silenceDuration: TimeFormatUtil.normalizeToTenths(
              s.silenceDuration,
            ),
            playSpeed: s.playSpeed,
            fadeInDuration: TimeFormatUtil.normalizeToTenths(
              // NEW
              s.fadeInDuration,
            ),
            soundReductionPosition: TimeFormatUtil.normalizeToTenths(
              s.soundReductionPosition,
            ),
            soundReductionDuration: TimeFormatUtil.normalizeToTenths(
              s.soundReductionDuration,
            ),
            volume: s.volume,
            commentId: s.commentId,
            commentTitle: s.commentTitle,
            deleted: s.deleted,
          ),
        )
        .toList();

    _multiInputs.add(
      InputSegments(
        inputPath: inputPath,
        segments: normalized,
        gainDb: gainDb,
      ),
    );
    notifyListeners();
  }

  void updateMultiInput(
    int index, {
    String? inputPath,
    List<AudioSegment>? segments,
    double? gainDb,
  }) {
    if (index < 0 || index >= _multiInputs.length) return;
    final cur = _multiInputs[index];
    _multiInputs[index] = InputSegments(
      inputPath: inputPath ?? cur.inputPath,
      segments: segments ?? cur.segments,
      gainDb: gainDb ?? cur.gainDb,
    );
    notifyListeners();
  }

  void updateMultiInputGain(int index, double gainDb) {
    if (index < 0 || index >= _multiInputs.length) return;
    final cur = _multiInputs[index];
    _multiInputs[index] = cur.copyWith(gainDb: gainDb);
    notifyListeners();
  }

  void updateMultiInputSegments(
    int index,
    List<AudioSegment> segments,
  ) {
    if (index < 0 || index >= _multiInputs.length) return;
    final normalized = segments
        .map(
          (s) => AudioSegment(
            startPosition: TimeFormatUtil.normalizeToTenths(
              s.startPosition,
            ),
            endPosition: TimeFormatUtil.normalizeToTenths(
              s.endPosition,
            ),
            silenceDuration: TimeFormatUtil.normalizeToTenths(
              s.silenceDuration,
            ),
            playSpeed: s.playSpeed,
            fadeInDuration: TimeFormatUtil.normalizeToTenths(
              // NEW
              s.fadeInDuration,
            ),
            soundReductionPosition: TimeFormatUtil.normalizeToTenths(
              s.soundReductionPosition,
            ),
            soundReductionDuration: TimeFormatUtil.normalizeToTenths(
              s.soundReductionDuration,
            ),
            volume: s.volume,
            commentId: s.commentId,
            commentTitle: s.commentTitle,
            deleted: s.deleted,
          ),
        )
        .toList();
    final cur = _multiInputs[index];
    _multiInputs[index] = cur.copyWith(segments: normalized);
    notifyListeners();
  }

  void removeMultiInput(int index) {
    if (index < 0 || index >= _multiInputs.length) return;
    _multiInputs.removeAt(index);
    notifyListeners();
  }

  double get totalDurationMulti {
    double sum = 0.0;
    for (final inp in _multiInputs) {
      for (final s in inp.segments) {
        sum += TimeFormatUtil.normalizeToTenths(s.duration) +
            TimeFormatUtil.normalizeToTenths(s.silenceDuration);
      }
    }
    return sum;
  }

  Future<void> extractMP3Multi(String outputPath) async {
    if (_multiInputs.isEmpty) {
      _extractionResult = ExtractionResult.error(
        'Please add at least one source',
      );
      notifyListeners();
      return;
    }
    try {
      // Necessary so that the CircularProgressIndicator is displayed
      // in the audio extractor dialog
      startProcessing();

      final result = await AudioExtractorService.extractFromMultipleInputs(
        inputs: _multiInputs,
        outputPath: outputPath,
      );
      if (result['success'] == true) {
        _extractionResult = ExtractionResult.success(
          result['outputPath']!,
        );
      } else {
        _extractionResult = ExtractionResult.error(result['message']);
      }
      notifyListeners();
    } catch (e) {
      _extractionResult = ExtractionResult.error(
        'Error during multi extraction: $e',
      );
      notifyListeners();
    }
  }

  bool existNotDeletedSegmentWithEndPositionGreaterThanAudioDuration() {
    final int audioDuration =
        (_currentAudio.audioDuration.inMilliseconds / 100).round();

    for (final segment in _segments) {
      if (!segment.deleted && segment.endPosition * 10 > audioDuration) {
        return true;
      }
    }

    return false;
  }

  int segmentsNotDeletedNumber() {
    int count = 0;

    for (final segment in _segments) {
      if (!segment.deleted) {
        count++;
      }
    }

    return count;
  }

  /// Validate all source audio files before extraction
  Future<bool> validateMultiAudioFiles({
    required BuildContext context,
  }) async {
    for (final audioWithSegments in _multiAudios) {
      final String filePath = audioWithSegments.audio.filePathName;

      // Check file exists
      if (!File(filePath).existsSync()) {
        _extractionResult = ExtractionResult.error(
          "${AppLocalizations.of(context)!.audioFileNotFoundError}: ${audioWithSegments.audio.validVideoTitle}",
        );
        notifyListeners();
        return false;
      }

      // Validate segments don't exceed audio duration
      final double audioDurationSeconds =
          ((audioWithSegments.audio.audioDuration.inMilliseconds / 100)
                  .round()) /
              10;

      for (final segment in audioWithSegments.segments) {
        if (!segment.deleted && segment.endPosition > audioDurationSeconds) {
          _extractionResult = ExtractionResult.error(
            "${AppLocalizations.of(context)!.segmentEndPositionError(TimeFormatUtil.formatSeconds(segment.endPosition), TimeFormatUtil.formatSeconds(audioDurationSeconds))} ${audioWithSegments.audio.validVideoTitle}.",
          );
          notifyListeners();
          return false;
        }
      }
    }

    return true;
  }

  /// Clear segments without updating comment list
  /// (Used when switching modes or when _commentsLst is not initialized)
  void clearSegmentsOnly() {
    _segments.clear();
    notifyListeners();
  }

  void setExtractionSuccess({
    required String outputPath,
    double? previewDuration,
  }) {
    _extractionResult = ExtractionResult.success(outputPath);
    _previewSegmentDuration = previewDuration; // ✅ Store preview duration
    notifyListeners();
  }

  void resetExtractionResult() {
    _extractionResult = ExtractionResult.initial();
    _previewSegmentDuration = null; // ✅ Clear preview duration
    notifyListeners();
  }

  /// Adds a default full-audio segment to a specific multi-audio
  void addDefaultSegmentToMultiAudio({
    required int audioIndex,
    required CommentVM commentVMlistenTrue,
  }) {
    if (audioIndex < 0 || audioIndex >= _multiAudios.length) return;

    final audioWithSegments = _multiAudios[audioIndex];
    final audio = audioWithSegments.audio;

    // Create default full-audio segment
    final double roundedEndPosition = TimeFormatUtil.roundToTenthOfSecond(
      toBeRounded: audio.audioDuration.inMilliseconds / 1000.0,
    );

    final defaultSegment = AudioSegment(
      startPosition: 0.0,
      endPosition: roundedEndPosition,
      silenceDuration: 1.0,
      playSpeed: audio.audioPlaySpeed,
      fadeInDuration: 0.0,
      soundReductionPosition: 0.0,
      soundReductionDuration: 0.0,
      volume: audio.audioPlayVolume,
      commentId:
          'full_audio_${audio.audioFileName}_${DateTime.now().microsecondsSinceEpoch}',
      commentTitle: audio.validVideoTitle,
      deleted: false,
    );

    // Add segment to multi-audio
    final updatedSegments = List<AudioSegment>.from(audioWithSegments.segments)
      ..add(defaultSegment);

    _multiAudios[audioIndex] = audioWithSegments.copyWith(
      segments: updatedSegments,
    );

    // Create corresponding comment
    final defaultComment = Comment(
      title: defaultSegment.commentTitle,
      content: '',
      commentStartPositionInTenthOfSeconds:
          (defaultSegment.startPosition * 10).toInt(),
      commentEndPositionInTenthOfSeconds:
          (defaultSegment.endPosition * 10).toInt(),
      silenceDuration: defaultSegment.silenceDuration,
      playSpeed: defaultSegment.playSpeed,
      fadeInDuration: defaultSegment.fadeInDuration,
      soundReductionPosition: defaultSegment.soundReductionPosition,
      soundReductionDuration: defaultSegment.soundReductionDuration,
      volume: defaultSegment.volume,
      deleted: false,
    );
    defaultComment.id = defaultSegment.commentId;

    // Save comment to audio's comment file
    commentVMlistenTrue.addComment(
      addedComment: defaultComment,
      audioToComment: audio,
    );

    notifyListeners();
  }
}
