// lib/views/widgets/add_segment_dialog.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../constants.dart';
import '../../l10n/app_localizations.dart';
import '../../models/audio_segment.dart';
import '../../utils/time_format_util.dart';
import '../../utils/time_text_input_formatter.dart';

class AddSegmentDialog extends StatefulWidget {
  final double maxDuration;
  final AudioSegment? existingSegment;
  final double currentAudioVolume; // NEW: audio.audioPlayVolume, used as preset

  const AddSegmentDialog({
    super.key,
    required this.maxDuration,
    this.existingSegment,
    this.currentAudioVolume = 1.0, // NEW
  });

  @override
  State<AddSegmentDialog> createState() => _AddSegmentDialogState();
}

class _AddSegmentDialogState extends State<AddSegmentDialog> {
  late final TextEditingController _startPositionController;
  late final TextEditingController _endPositionController;
  late final TextEditingController _silenceDurationController;
  late final TextEditingController _playSpeedController;
  late final TextEditingController _fadeInDurationController; // NEW
  late final TextEditingController _soundReductionPositionController;
  late final TextEditingController _soundReductionDurationController;
  late final TextEditingController _volumeController; // NEW

  /// Converts seconds to an integer number of tenths of a second, so that
  /// comparisons are not affected by binary floating-point rounding
  /// (e.g. 427.6 + 1.6 = 429.20000000000005 > 429.2).
  int _toTenths(double seconds) => (seconds * 10).round();

  @override
  void initState() {
    super.initState();
    _startPositionController = TextEditingController(
      text: TimeFormatUtil.formatSeconds(
        widget.existingSegment?.startPosition ?? 0,
      ),
    );
    _endPositionController = TextEditingController(
      text: TimeFormatUtil.formatSeconds(
        widget.existingSegment?.endPosition ?? 0,
      ),
    );
    _silenceDurationController = TextEditingController(
      text: TimeFormatUtil.formatSeconds(
        widget.existingSegment?.silenceDuration ?? 0,
      ),
    );
    _playSpeedController = TextEditingController(
      text: widget.existingSegment?.playSpeed.toString() ?? '1.0',
    );
    _fadeInDurationController = TextEditingController(
      text: TimeFormatUtil.formatSeconds(
        widget.existingSegment?.fadeInDuration ?? 0,
      ),
    );
    _soundReductionPositionController = TextEditingController(
      text: TimeFormatUtil.formatSeconds(
        widget.existingSegment?.soundReductionPosition ?? 0,
      ),
    );
    _soundReductionDurationController = TextEditingController(
      text: TimeFormatUtil.formatSeconds(
        widget.existingSegment?.soundReductionDuration ?? 0,
      ),
    );
    // NEW: preset to the segment's own volume if it has one, otherwise
    // to the audio's current play volume.
    _volumeController = TextEditingController(
      text: (widget.existingSegment?.volume ?? widget.currentAudioVolume)
          .toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _startPositionController.dispose();
    _endPositionController.dispose();
    _silenceDurationController.dispose();
    _playSpeedController.dispose();
    _fadeInDurationController.dispose();
    _soundReductionPositionController.dispose();
    _soundReductionDurationController.dispose();
    _volumeController.dispose(); // NEW
    super.dispose();
  }

  void _saveSegment() {
    final start = TimeFormatUtil.parseFlexible(_startPositionController.text);
    final end = TimeFormatUtil.parseFlexible(_endPositionController.text);
    final silence = TimeFormatUtil.parseFlexible(
      _silenceDurationController.text,
    );
    final playSpeed = double.tryParse(_playSpeedController.text) ??
        0.1; // the value 0.1 will cause an error to be displayed
    final fadeInDuration = TimeFormatUtil.parseFlexible(
      // NEW
      _fadeInDurationController.text,
    );
    final soundReductionPosition = TimeFormatUtil.parseFlexible(
      _soundReductionPositionController.text,
    );
    final soundReductionDuration = TimeFormatUtil.parseFlexible(
      _soundReductionDurationController.text,
    );
    final commentId = widget.existingSegment?.commentId ?? '';
    final commentTitle = widget.existingSegment?.commentTitle ?? '';
    final volume = double.tryParse(_volumeController.text) ?? -1.0; // NEW

    final int startT = _toTenths(start);
    final int endT = _toTenths(end);
    final int maxT = _toTenths(widget.maxDuration);

    if (start < 0 || startT > maxT - 1) {
      _showError(
        "${AppLocalizations.of(context)!.startPositionError(TimeFormatUtil.formatSeconds(widget.maxDuration - 0.1))}.",
      );
      return;
    }
    if (endT <= startT || endT > maxT) {
      _showError(
        "${AppLocalizations.of(context)!.endPositionError(TimeFormatUtil.formatSeconds(start))} ${TimeFormatUtil.formatSeconds(widget.maxDuration)}.",
      );
      return;
    }
    if (silence < 0) {
      _showError(
          "${AppLocalizations.of(context)!.negativeSilenceDurationError}.");
      return;
    }
    if (playSpeed < 0.5 || playSpeed > 2.0) {
      _showError("${AppLocalizations.of(context)!.invalidPlaySpeedError}.");
      return;
    }
    if (fadeInDuration < 0) {
      // NEW validation
      _showError("${AppLocalizations.of(context)!.fadeInDurationError}.");
      return;
    }
    if (_toTenths(fadeInDuration) > endT - startT) {      // NEW validation
      String errorDetail =
          "${TimeFormatUtil.formatSeconds(start)} + ${TimeFormatUtil.formatSeconds(fadeInDuration)} = ${TimeFormatUtil.formatSeconds(start + fadeInDuration)}";
      _showError(
          "${AppLocalizations.of(context)!.fadeInExceedsCommentDurationError(errorDetail)} (${TimeFormatUtil.formatSeconds(end)}).");
      return;
    }
    if (soundReductionPosition < 0) {
      _showError(
          "${AppLocalizations.of(context)!.negativeSoundPositionError}.");
      return;
    }
    if (soundReductionDuration < 0) {
      _showError(
          "${AppLocalizations.of(context)!.negativeSoundDurationError}.");
      return;
    }
    // Validate sound reduction position
    if (soundReductionPosition > 0 && soundReductionDuration > 0) {
      final int srPosT = _toTenths(soundReductionPosition);
      final int srEndT = srPosT + _toTenths(soundReductionDuration);

      if (srPosT < startT) {
        _showError(
            "${AppLocalizations.of(context)!.soundPositionBeforeStartError(TimeFormatUtil.formatSeconds(soundReductionPosition))} (${TimeFormatUtil.formatSeconds(start)}).");
        return;
      }
      if (srPosT >= endT) {
        _showError(
            "${AppLocalizations.of(context)!.soundPositionBeyondEndError(TimeFormatUtil.formatSeconds(soundReductionPosition))} (${TimeFormatUtil.formatSeconds(end)}).");
        return;
      }
      if (srEndT > endT) {
        double soundReductionEnd =
            soundReductionPosition + soundReductionDuration;
        String errorDetail =
            "${TimeFormatUtil.formatSeconds(soundReductionPosition)} + ${TimeFormatUtil.formatSeconds(soundReductionDuration)} = ${TimeFormatUtil.formatSeconds(soundReductionEnd)}";
        _showError(
            "${AppLocalizations.of(context)!.soundPositionPlusDurationBeyondEndError(errorDetail, TimeFormatUtil.formatSeconds(end))}.");
        return;
      }
    }

    // NEW validation, placed alongside the playSpeed check
    if (volume < kMinSegmentVolume || volume > kMaxSegmentVolume) {
      _showError(
        "${AppLocalizations.of(context)!.invalidVolumeError(kMinSegmentVolume.toStringAsFixed(1), kMaxSegmentVolume.toStringAsFixed(2))}.",
      );
      return;
    }

    Navigator.of(context).pop(
      AudioSegment(
        startPosition: start,
        endPosition: end,
        silenceDuration: silence,
        playSpeed: playSpeed,
        fadeInDuration: fadeInDuration,
        soundReductionPosition: soundReductionPosition,
        soundReductionDuration: soundReductionDuration,
        volume: volume, // NEW
        commentId: commentId,
        commentTitle: commentTitle,

        // When saving the edited segment, deleted must be set to false
        deleted: false,
      ),
    );
  }

  void _showError(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.error_outline, color: Colors.red, size: 32),
              const SizedBox(width: 8),
              Text(
                key: Key('segmentErrorDialogTitleKey'),
                AppLocalizations.of(context)!.errorTitle,
                style: TextStyle(color: Colors.red),
              ),
            ],
          ),
          content: Text(
            key: Key('segmentErrorDialogMessageKey'),
            message,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.red,
            ),
          ),
          actions: [
            TextButton(
              key: Key('segmentErrorDialogOkButtonKey'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Ok',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    AudioSegment? existingSegment = widget.existingSegment;
    String dialogTitle = '';

    if (existingSegment != null) {
      if (existingSegment.commentId.contains('full_audio_')) {
        dialogTitle = AppLocalizations.of(context)!.editAudioTitle;
      } else {
        dialogTitle = AppLocalizations.of(context)!.editCommentDialogTitle;
      }
    }

    return Actions(
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _saveSegment();
            return null;
          },
        ),
      },
      child: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        },
        child: Focus(
          autofocus: true,
          child: AlertDialog(
            title: Text(
              key: const Key('segmentDialogTitleKey'),
              existingSegment != null
                  ? dialogTitle
                  : AppLocalizations.of(context)!.addCommentDialogTitle,
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.existingSegment!.commentTitle,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700, // bold
                      fontSize: 15,
                    ),
                    maxLines: 4,
                  ),
                  const SizedBox(height: 12),
                  (widget.existingSegment!.deleted)
                      ? Container(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Tooltip(
                            message: AppLocalizations.of(context)!
                                .commentWasDeletedTooltip,
                            child: Text(
                              AppLocalizations.of(context)!.commentWasDeleted,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700, // bold
                                fontSize: 14,
                                fontStyle: FontStyle.italic,
                                color: Colors.red,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                  Tooltip(
                    message: AppLocalizations.of(context)!.maxDurationTooltip,
                    child: Text(
                      key: const Key('maxDurationTextKey'),
                      // Displays the total audio duration
                      "${AppLocalizations.of(context)!.maxDuration}: ${TimeFormatUtil.formatSeconds(widget.maxDuration)}",
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('startPositionTextField'),
                    controller: _startPositionController,
                    inputFormatters: [TimeTextInputFormatter()],
                    decoration: InputDecoration(
                      labelText:
                          AppLocalizations.of(context)!.startPositionLabel,
                      hintText: '0:00.0',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('endPositionTextField'),
                    controller: _endPositionController,
                    inputFormatters: [TimeTextInputFormatter()],
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)!.endPositionLabel,
                      hintText: '0:00.0',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('silenceDurationTextField'),
                    controller: _silenceDurationController,
                    inputFormatters: [TimeTextInputFormatter()],
                    decoration: InputDecoration(
                      labelText:
                          AppLocalizations.of(context)!.silenceDurationLabel,
                      hintText: '0:00.0',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('playSpeedTextField'),
                    controller: _playSpeedController,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)!.playSpeedLabel,
                      hintText: '1.0',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('volumeTextField'),
                    controller: _volumeController,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context)!.volumeEditLabel,
                      hintText: '1.0',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const SizedBox(height: 12),
                  Text(
                    AppLocalizations.of(context)!.volumeFadeInOptional,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('fadeInDurationTextField'),
                    controller: _fadeInDurationController,
                    inputFormatters: [TimeTextInputFormatter()],
                    decoration: InputDecoration(
                      labelText:
                          AppLocalizations.of(context)!.fadeInDurationLabel,
                      hintText: '0:00.0',
                      border: OutlineInputBorder(),
                      helperText: AppLocalizations.of(context)!
                          .fadeInDurationHelperText,
                      helperMaxLines: 2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    AppLocalizations.of(context)!.volumeFadeOutOptional,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('soundReductionPositionTextField'),
                    controller: _soundReductionPositionController,
                    inputFormatters: [TimeTextInputFormatter()],
                    decoration: InputDecoration(
                      labelText:
                          AppLocalizations.of(context)!.fadeStartPositionLabel,
                      hintText: AppLocalizations.of(context)!
                          .fadeStartPositionHintText,
                      border: OutlineInputBorder(),
                      helperText: AppLocalizations.of(context)!
                          .fadeStartPositionHelperText,
                      helperMaxLines: 2,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('soundReductionDurationTextField'),
                    controller: _soundReductionDurationController,
                    inputFormatters: [TimeTextInputFormatter()],
                    decoration: InputDecoration(
                      labelText:
                          AppLocalizations.of(context)!.fadeDurationLabel,
                      hintText: "0:00.0",
                      border: OutlineInputBorder(),
                      helperText:
                          AppLocalizations.of(context)!.fadeDurationHelperText,
                      helperMaxLines: 2,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    key: Key('saveEditedSegmentButton'),
                    onPressed: _saveSegment,
                    child: Text(AppLocalizations.of(context)!.saveButton),
                  ),
                  TextButton(
                    key: Key('cancelEditedSegmentButton'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(AppLocalizations.of(context)!.cancelButton),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
