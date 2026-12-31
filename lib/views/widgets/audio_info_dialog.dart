import 'package:audiolearn/viewmodels/comment_vm.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';

import '../../services/settings_data_service.dart';
import '../../utils/duration_expansion.dart';
import '../../viewmodels/date_format_vm.dart';
import '../../viewmodels/theme_provider_vm.dart';
import '../../views/screen_mixin.dart';
import '../../constants.dart';
import '../../models/audio.dart';
import '../../utils/ui_util.dart';

/// This dialog is used to display audio informations. It is used
/// in the AudioListItemWidget left (leading:) menu.
class AudioInfoDialog extends StatelessWidget with ScreenMixin {
  final Audio audio;
  final FocusNode focusNodeDialog = FocusNode();

  AudioInfoDialog({
    required this.audio,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // Required so that clicking on Enter closes the dialog
    FocusScope.of(context).requestFocus(
      focusNodeDialog,
    );

    final ThemeProviderVM themeProviderVM =
        Provider.of<ThemeProviderVM>(context); // by default, listen is true
    final DateFormatVM dateFormatVMlistenFalse = Provider.of<DateFormatVM>(
      context,
      listen: false,
    );

    return KeyboardListener(
      // Using FocusNode to enable clicking on Enter to close
      // the dialog
      focusNode: focusNodeDialog,
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) {
            // executing the same code as in the 'Ok'
            // TextButton onPressed callback
            Navigator.of(context).pop();
          }
        }
      },
      child: AlertDialog(
        title: Tooltip(
          message: 
            switch (audio.audioType) {
              AudioType.downloaded =>
                AppLocalizations.of(context)!.audioInfoDialogTitleTooltip,
              AudioType.imported =>
                AppLocalizations.of(context)!.audioImportedInfoDialogTitleTooltip,
              AudioType.textToSpeech =>
                AppLocalizations.of(context)!.audioTextToSpeechInfoDialogTitleTooltip,
              AudioType.extracted =>
                AppLocalizations.of(context)!.audioExtractedInfoDialogTitleTooltip,
            },
          child: Text(
            switch (audio.audioType) {
              AudioType.downloaded =>
                AppLocalizations.of(context)!.audioInfoDialogTitle,
              AudioType.imported =>
                AppLocalizations.of(context)!.audioImportedInfoDialogTitle,
              AudioType.textToSpeech =>
                AppLocalizations.of(context)!.audioTextToSpeechInfoDialogTitle,
              AudioType.extracted =>
                AppLocalizations.of(context)!.audioExtractedInfoDialogTitle,
            },
            key: const Key(
              'audioInfoDialogTitleKey',
            ),
            textAlign: TextAlign.center,
            maxLines: 3,
          ),
        ),
        actionsPadding: kDialogActionsPadding,
        content: SingleChildScrollView(
          child: ListBody(
            children: switch (audio.audioType) {
              AudioType.downloaded => _createDownloadedAudioInfoLines(
                  context: context,
                  dateFormatVMlistenFalse: dateFormatVMlistenFalse,
                ),
              AudioType.imported => _createImportedAudioInfoLines(
                  context: context,
                  dateFormatVMlistenFalse: dateFormatVMlistenFalse,
                ),
              AudioType.textToSpeech => _createTextToSpeechAudioInfoLines(
                  context: context,
                  dateFormatVMlistenFalse: dateFormatVMlistenFalse,
                ),
              AudioType.extracted => _createExtractedAudioInfoLines(
                  context: context,
                  dateFormatVMlistenFalse: dateFormatVMlistenFalse,
                ),
            },
          ),
        ),
        actions: <Widget>[
          TextButton(
            key: const Key('audio_info_close_button_key'),
            child: Text(
              AppLocalizations.of(context)!.closeTextButton,
              style: (themeProviderVM.currentTheme == AppTheme.dark)
                  ? kTextButtonStyleDarkMode
                  : kTextButtonStyleLightMode,
            ),
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }

  /// Creates the list of audio information lines for downloaded audio.
  List<Widget> _createDownloadedAudioInfoLines({
    required BuildContext context,
    required DateFormatVM dateFormatVMlistenFalse,
  }) {
    final CommentVM commentVMlistenFalse = Provider.of<CommentVM>(
      context,
      listen: false,
    );
    final bool isAudioPlayable = UiUtil.isAudioPlayable(audio: audio);
    final String playableEveryNDaysStr = audio.playableEveryNDays.toString();

    return <Widget>[
      createInfoRowFunction(
          valueTextWidgetKey: const Key('youtubeChannelKey'),
          context: context,
          label: AppLocalizations.of(context)!.youtubeChannelLabel,
          value: audio.youtubeVideoChannel),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('originalVideoTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.originalVideoTitleLabel,
          value: audio.originalVideoTitle),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('videoUploadDateKey'),
          context: context,
          label: AppLocalizations.of(context)!.videoUploadDateLabel,
          value: dateFormatVMlistenFalse.formatDate(audio.videoUploadDate!)),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioDownloadDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioDownloadDateTimeLabel,
          value: dateFormatVMlistenFalse
              .formatDateTime(audio.audioDownloadDateTime)),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('isAudioPlayableKey'),
        context: context,
        label: AppLocalizations.of(context)!.isPlayableLabel,
        value: (isAudioPlayable)
            ? AppLocalizations.of(context)!.yes
            : AppLocalizations.of(context)!.no,
        infoRowTooltip: (isAudioPlayable)
            ? ''
            : AppLocalizations.of(context)!.isPlayableTooltip,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('lastListenDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPausedDateTimeLabel,
          value: (audio.audioPausedDateTime != null)
              ? dateFormatVMlistenFalse
                  .formatDateTime(audio.audioPausedDateTime!)
              : ''),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('playableOnlyWeekDaysLabelKey'),
        context: context,
        label: AppLocalizations.of(context)!.playableEveryNDaysLabel,
        value: playableEveryNDaysStr,
        infoRowTooltip:
            AppLocalizations.of(context)!.definePlayableEveryNDaysMenuTooltip,
      ),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('videoUrlKey'),
        context: context,
        label: AppLocalizations.of(context)!.videoUrlLabel,
        value: audio.videoUrl,
        isValueSelectable: true,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('compactVideoDescriptionKey'),
          context: context,
          label: AppLocalizations.of(context)!.compactVideoDescription,
          value: audio.compactVideoDescription),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('validVideoTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.validVideoTitleLabel,
          value: audio.validVideoTitle),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('enclosingPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.enclosingPlaylistLabel,
          value: (audio.enclosingPlaylist == null)
              ? ''
              : audio.enclosingPlaylist!.title),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedFromPlaylistLabel,
          value: (audio.movedFromPlaylistTitle == null)
              ? ''
              : audio.movedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedToPlaylistLabel,
          value: (audio.movedToPlaylistTitle == null)
              ? ''
              : audio.movedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedFromPlaylistLabel,
          value: (audio.copiedFromPlaylistTitle == null)
              ? ''
              : audio.copiedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedToPlaylistLabel,
          value: (audio.copiedToPlaylistTitle == null)
              ? ''
              : audio.copiedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('extractedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.extractedFromPlaylistLabel,
          value: (audio.extractedFromPlaylistTitle == null)
              ? ''
              : audio.extractedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioDownloadDurationKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioDownloadDurationLabel,
          value: audio.audioDownloadDuration!.HHmmss()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioDownloadSpeedKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioDownloadSpeedLabel,
          value: formatDownloadSpeed(
            context: context,
            audio: audio,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioDurationKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioDurationLabel,
          value: audio.durationImpactedByPlaySpeed().HHmmss(
                addRemainingOneDigitTenthOfSecond: true,
              )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPositionKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPositionLabel,
          value: _createAudioPositionDuration()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioStateKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioStateLabel,
          value: defineAudioStateStr(
            context: context,
            audio: audio,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileNameKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileNameLabel,
          value: audio.audioFileName),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileSizeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileSizeLabel,
          value: UiUtil.formatLargeSizeToKbOrMb(
            context: context,
            sizeInBytes: audio.audioFileSize,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioInfoQualityKey'),
          context: context,
          label: AppLocalizations.of(context)!.isMusicQualityLabel,
          value: (audio.isAudioMusicQuality)
              ? AppLocalizations.of(context)!.yes
              : AppLocalizations.of(context)!.no),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPlaySpeedKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlaySpeedLabel,
          value: audio.audioPlaySpeed.toString()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioVolumeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlayVolumeLabel,
          value: '${(audio.audioPlayVolume * 100).toStringAsFixed(1)} %'),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('commentsNumberKey'),
          context: context,
          label: AppLocalizations.of(context)!.commentsDialogTitle,
          value:
              commentVMlistenFalse.getCommentNumber(audio: audio).toString()),
    ];
  }

  /// Creates the list of audio information lines for imported audio.
  List<Widget> _createImportedAudioInfoLines({
    required BuildContext context,
    required DateFormatVM dateFormatVMlistenFalse,
  }) {
    CommentVM commentVMlistenFalse =
        Provider.of<CommentVM>(context, listen: false);
    final bool isAudioPlayable = UiUtil.isAudioPlayable(audio: audio);
    final String playableEveryNDaysStr = audio.playableEveryNDays.toString();

    return <Widget>[
      createInfoRowFunction(
          valueTextWidgetKey: const Key('importedAudioTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioTitleLabel,
          value: audio.validVideoTitle),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('importedAudioDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.importedAudioDateTimeLabel,
          value: dateFormatVMlistenFalse
              .formatDateTime(audio.audioDownloadDateTime)),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('isAudioPlayableKey'),
        context: context,
        label: AppLocalizations.of(context)!.isPlayableLabel,
        value: (isAudioPlayable)
            ? AppLocalizations.of(context)!.yes
            : AppLocalizations.of(context)!.no,
        infoRowTooltip: (isAudioPlayable)
            ? ''
            : AppLocalizations.of(context)!.isPlayableTooltip,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('lastListenDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPausedDateTimeLabel,
          value: (audio.audioPausedDateTime != null)
              ? dateFormatVMlistenFalse
                  .formatDateTime(audio.audioPausedDateTime!)
              : ''),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('playableOnlyWeekDaysLabelKey'),
        context: context,
        label: AppLocalizations.of(context)!.playableEveryNDaysLabel,
        value: playableEveryNDaysStr,
        infoRowTooltip:
            AppLocalizations.of(context)!.definePlayableEveryNDaysMenuTooltip,
      ),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('videoUrlKey'),
        context: context,
        label: AppLocalizations.of(context)!.videoUrlLabel,
        value: audio.videoUrl,
        isValueSelectable: true,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('enclosingPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.enclosingPlaylistLabel,
          value: (audio.enclosingPlaylist == null)
              ? ''
              : audio.enclosingPlaylist!.title),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedFromPlaylistLabel,
          value: (audio.movedFromPlaylistTitle == null)
              ? ''
              : audio.movedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedToPlaylistLabel,
          value: (audio.movedToPlaylistTitle == null)
              ? ''
              : audio.movedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedFromPlaylistLabel,
          value: (audio.copiedFromPlaylistTitle == null)
              ? ''
              : audio.copiedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedToPlaylistLabel,
          value: (audio.copiedToPlaylistTitle == null)
              ? ''
              : audio.copiedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('extractedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.extractedFromPlaylistLabel,
          value: (audio.extractedFromPlaylistTitle == null)
              ? ''
              : audio.extractedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioDurationKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioDurationLabel,
          value: audio.durationImpactedByPlaySpeed().HHmmss(
                addRemainingOneDigitTenthOfSecond: true,
              )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPositionKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPositionLabel,
          value: _createAudioPositionDuration()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioStateKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioStateLabel,
          value: defineAudioStateStr(
            context: context,
            audio: audio,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileNameKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileNameLabel,
          value: audio.audioFileName),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileSizeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileSizeLabel,
          value: UiUtil.formatLargeSizeToKbOrMb(
            context: context,
            sizeInBytes: audio.audioFileSize,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioInfoQualityKey'),
          context: context,
          label: AppLocalizations.of(context)!.isMusicQualityLabel,
          value: (audio.isAudioMusicQuality)
              ? AppLocalizations.of(context)!.yes
              : AppLocalizations.of(context)!.no),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPlaySpeedKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlaySpeedLabel,
          value: audio.audioPlaySpeed.toString()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioVolumeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlayVolumeLabel,
          value: '${(audio.audioPlayVolume * 100).toStringAsFixed(1)} %'),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('commentsNumberKey'),
          context: context,
          label: AppLocalizations.of(context)!.commentsDialogTitle,
          value:
              commentVMlistenFalse.getCommentNumber(audio: audio).toString()),
    ];
  }

  /// Creates the list of audio information lines for text to speech audio.
  List<Widget> _createTextToSpeechAudioInfoLines({
    required BuildContext context,
    required DateFormatVM dateFormatVMlistenFalse,
  }) {
    CommentVM commentVMlistenFalse =
        Provider.of<CommentVM>(context, listen: false);
    final bool isAudioPlayable = UiUtil.isAudioPlayable(audio: audio);
    final String playableEveryNDaysStr = audio.playableEveryNDays.toString();

    return <Widget>[
      createInfoRowFunction(
          valueTextWidgetKey: const Key('convertedAudioTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioTitleLabel,
          value: audio.validVideoTitle),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('convertedAudioDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.convertedAudioDateTimeLabel,
          value: dateFormatVMlistenFalse
              .formatDateTime(audio.audioDownloadDateTime),
          infoRowTooltip:
              AppLocalizations.of(context)!.convertedAudioDateTimeLabelTooltip),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('isAudioPlayableKey'),
        context: context,
        label: AppLocalizations.of(context)!.isPlayableLabel,
        value: (isAudioPlayable)
            ? AppLocalizations.of(context)!.yes
            : AppLocalizations.of(context)!.no,
        infoRowTooltip: (isAudioPlayable)
            ? ''
            : AppLocalizations.of(context)!.isPlayableTooltip,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('lastListenDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPausedDateTimeLabel,
          value: (audio.audioPausedDateTime != null)
              ? dateFormatVMlistenFalse
                  .formatDateTime(audio.audioPausedDateTime!)
              : ''),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('playableOnlyWeekDaysLabelKey'),
        context: context,
        label: AppLocalizations.of(context)!.playableEveryNDaysLabel,
        value: playableEveryNDaysStr,
        infoRowTooltip:
            AppLocalizations.of(context)!.definePlayableEveryNDaysMenuTooltip,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('enclosingPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.enclosingPlaylistLabel,
          value: (audio.enclosingPlaylist == null)
              ? ''
              : audio.enclosingPlaylist!.title),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedFromPlaylistLabel,
          value: (audio.movedFromPlaylistTitle == null)
              ? ''
              : audio.movedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedToPlaylistLabel,
          value: (audio.movedToPlaylistTitle == null)
              ? ''
              : audio.movedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedFromPlaylistLabel,
          value: (audio.copiedFromPlaylistTitle == null)
              ? ''
              : audio.copiedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedToPlaylistLabel,
          value: (audio.copiedToPlaylistTitle == null)
              ? ''
              : audio.copiedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('extractedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.extractedFromPlaylistLabel,
          value: (audio.extractedFromPlaylistTitle == null)
              ? ''
              : audio.extractedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioDurationKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioDurationLabel,
          value: audio.durationImpactedByPlaySpeed().HHmmss(
                addRemainingOneDigitTenthOfSecond: true,
              )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPositionKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPositionLabel,
          value: _createAudioPositionDuration()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioStateKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioStateLabel,
          value: defineAudioStateStr(
            context: context,
            audio: audio,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileNameKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileNameLabel,
          value: audio.audioFileName),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileSizeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileSizeLabel,
          value: UiUtil.formatLargeSizeToKbOrMb(
            context: context,
            sizeInBytes: audio.audioFileSize,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioInfoQualityKey'),
          context: context,
          label: AppLocalizations.of(context)!.isMusicQualityLabel,
          value: (audio.isAudioMusicQuality)
              ? AppLocalizations.of(context)!.yes
              : AppLocalizations.of(context)!.no),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPlaySpeedKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlaySpeedLabel,
          value: audio.audioPlaySpeed.toString()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioVolumeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlayVolumeLabel,
          value: '${(audio.audioPlayVolume * 100).toStringAsFixed(1)} %'),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('commentsNumberKey'),
          context: context,
          label: AppLocalizations.of(context)!.commentsDialogTitle,
          value:
              commentVMlistenFalse.getCommentNumber(audio: audio).toString()),
    ];
  }

  /// Creates the list of audio information lines for extracted audio.
  List<Widget> _createExtractedAudioInfoLines({
    required BuildContext context,
    required DateFormatVM dateFormatVMlistenFalse,
  }) {
    CommentVM commentVMlistenFalse =
        Provider.of<CommentVM>(context, listen: false);
    final bool isAudioPlayable = UiUtil.isAudioPlayable(audio: audio);
    final String playableEveryNDaysStr = audio.playableEveryNDays.toString();

    return <Widget>[
      createInfoRowFunction(
          valueTextWidgetKey: const Key('extractedAudioTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioTitleLabel,
          value: audio.validVideoTitle),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('extractedAudioDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.extractedAudioDateTimeLabel,
          value: dateFormatVMlistenFalse
              .formatDateTime(audio.audioDownloadDateTime)),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('isAudioPlayableKey'),
        context: context,
        label: AppLocalizations.of(context)!.isPlayableLabel,
        value: (isAudioPlayable)
            ? AppLocalizations.of(context)!.yes
            : AppLocalizations.of(context)!.no,
        infoRowTooltip: (isAudioPlayable)
            ? ''
            : AppLocalizations.of(context)!.isPlayableTooltip,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('lastListenDateTimeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPausedDateTimeLabel,
          value: (audio.audioPausedDateTime != null)
              ? dateFormatVMlistenFalse
                  .formatDateTime(audio.audioPausedDateTime!)
              : ''),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('playableOnlyWeekDaysLabelKey'),
        context: context,
        label: AppLocalizations.of(context)!.playableEveryNDaysLabel,
        value: playableEveryNDaysStr,
        infoRowTooltip:
            AppLocalizations.of(context)!.definePlayableEveryNDaysMenuTooltip,
      ),
      createInfoRowFunction(
        valueTextWidgetKey: const Key('videoUrlKey'),
        context: context,
        label: AppLocalizations.of(context)!.videoUrlLabel,
        value: audio.videoUrl,
        isValueSelectable: true,
      ),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('enclosingPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.enclosingPlaylistLabel,
          value: (audio.enclosingPlaylist == null)
              ? ''
              : audio.enclosingPlaylist!.title),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedFromPlaylistLabel,
          value: (audio.movedFromPlaylistTitle == null)
              ? ''
              : audio.movedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('movedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.movedToPlaylistLabel,
          value: (audio.movedToPlaylistTitle == null)
              ? ''
              : audio.movedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedFromPlaylistLabel,
          value: (audio.copiedFromPlaylistTitle == null)
              ? ''
              : audio.copiedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('copiedToPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.copiedToPlaylistLabel,
          value: (audio.copiedToPlaylistTitle == null)
              ? ''
              : audio.copiedToPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('extractedFromPlaylistTitleKey'),
          context: context,
          label: AppLocalizations.of(context)!.extractedFromPlaylistLabel,
          value: (audio.extractedFromPlaylistTitle == null)
              ? ''
              : audio.extractedFromPlaylistTitle!),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioDurationKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioDurationLabel,
          value: audio.durationImpactedByPlaySpeed().HHmmss(
                addRemainingOneDigitTenthOfSecond: true,
              )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPositionKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPositionLabel,
          value: _createAudioPositionDuration()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioStateKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioStateLabel,
          value: defineAudioStateStr(
            context: context,
            audio: audio,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileNameKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileNameLabel,
          value: audio.audioFileName),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioFileSizeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioFileSizeLabel,
          value: UiUtil.formatLargeSizeToKbOrMb(
            context: context,
            sizeInBytes: audio.audioFileSize,
          )),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioInfoQualityKey'),
          context: context,
          label: AppLocalizations.of(context)!.isMusicQualityLabel,
          value: (audio.isAudioMusicQuality)
              ? AppLocalizations.of(context)!.yes
              : AppLocalizations.of(context)!.no),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioPlaySpeedKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlaySpeedLabel,
          value: audio.audioPlaySpeed.toString()),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('audioVolumeKey'),
          context: context,
          label: AppLocalizations.of(context)!.audioPlayVolumeLabel,
          value: '${(audio.audioPlayVolume * 100).toStringAsFixed(1)} %'),
      createInfoRowFunction(
          valueTextWidgetKey: const Key('commentsNumberKey'),
          context: context,
          label: AppLocalizations.of(context)!.commentsDialogTitle,
          value:
              commentVMlistenFalse.getCommentNumber(audio: audio).toString()),
    ];
  }

  String _createAudioPositionDuration() {
    final double diff = audio.audioPositionSeconds -
        (audio.audioDuration.inSeconds / audio.audioPlaySpeed);

    if (diff < 1.0 && diff >= 0.0) {
      // This the case if the audio is at the end, i.e. if the
      // AudioPlayerVM._setCurrentAudioToEndPosition() method was
      // called (in case next audio started playing or if the user
      // clicked on the 'Set audio to end position' button in the
      // audio player view).)
      return Duration(seconds: (audio.audioPositionSeconds)).HHmmss(
        addRemainingOneDigitTenthOfSecond: true,
      );
    } else {
      return Duration(
              milliseconds:
                  ((audio.audioPositionSeconds / audio.audioPlaySpeed) * 1000)
                      .round())
          .HHmmss(
        addRemainingOneDigitTenthOfSecond: true,
      );
    }
  }

  String formatDownloadSpeed({
    required BuildContext context,
    required Audio audio,
  }) {
    int audioDownloadSpeed = audio.audioDownloadSpeed;
    String audioDownloadSpeedStr;

    if (audioDownloadSpeed.isInfinite) {
      audioDownloadSpeedStr =
          AppLocalizations.of(context)!.infiniteBytesPerSecond;
    } else {
      audioDownloadSpeedStr =
          '${UiUtil.formatLargeSizeToKbOrMb(context: context, sizeInBytes: audioDownloadSpeed)}/sec';
    }

    return audioDownloadSpeedStr;
  }

  String defineAudioStateStr({
    required BuildContext context,
    required Audio audio,
  }) {
    if (audio.audioPositionSeconds == 0) {
      return AppLocalizations.of(context)!.audioStateNotListened;
    } else if (audio.wasFullyListened()) {
      return AppLocalizations.of(context)!.audioStateTerminated;
    } else if (audio.isPaused) {
      return AppLocalizations.of(context)!.audioStatePaused;
    } else {
      return AppLocalizations.of(context)!.audioStatePlaying;
    }
  }
}
