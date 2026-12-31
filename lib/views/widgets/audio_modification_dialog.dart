import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../models/help_item.dart';
import '../../viewmodels/date_format_vm.dart';
import '../../views/screen_mixin.dart';
import '../../constants.dart';
import '../../models/audio.dart';
import '../../services/settings_data_service.dart';
import '../../viewmodels/audio_download_vm.dart';
import '../../viewmodels/theme_provider_vm.dart';
import 'help_dialog.dart';

enum AudioModificationType {
  renameAudioFile,
  modifyAudioTitle,
  modifyAudioUrl,
  playableEveryNDays,
  modifyAudioListenedDate,
}

/// This dialog allows the user to rename the audio file, modify its title, modify the URL of
/// its Youtube video or modify its playable every day number.
class AudioModificationDialog extends StatefulWidget {
  final Audio audio;
  final AudioModificationType audioModificationType;
  final List<HelpItem> helpItemsLst;

  const AudioModificationDialog({
    required this.audio,
    required this.audioModificationType,
    this.helpItemsLst = const [],
    super.key,
  });

  @override
  State<AudioModificationDialog> createState() =>
      _AudioModificationDialogState();
}

class _AudioModificationDialogState extends State<AudioModificationDialog>
    with ScreenMixin {
  final TextEditingController _audioModificationTextEditingController =
      TextEditingController();
  final FocusNode _focusNodeDialog = FocusNode();
  final FocusNode _focusNodeAudioModificationTextField = FocusNode();

  @override
  void initState() {
    super.initState();

    // This enable the Modify or Rename button to be disabled when
    // the text field is empty
    _audioModificationTextEditingController.addListener(() {
      setState(() {}); // Rebuild when text changes
    });

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      switch (widget.audioModificationType) {
        case AudioModificationType.renameAudioFile:
          _audioModificationTextEditingController.text =
              widget.audio.audioFileName;
          break;
        case AudioModificationType.modifyAudioTitle:
          _audioModificationTextEditingController.text =
              widget.audio.validVideoTitle;
          break;
        case AudioModificationType.modifyAudioUrl:
          _audioModificationTextEditingController.text = widget.audio.videoUrl;
          break;
        case AudioModificationType.playableEveryNDays:
          _audioModificationTextEditingController.text =
              widget.audio.playableEveryNDays.toString();
          break;
        case AudioModificationType.modifyAudioListenedDate:
          DateTime? audioPausedDateTime = widget.audio.audioPausedDateTime;
          audioPausedDateTime ??= DateTime.now();

          final DateFormatVM dateFormatVMlistenFalse =
              Provider.of<DateFormatVM>(
            context,
            listen: false,
          );

          _audioModificationTextEditingController.text =
              dateFormatVMlistenFalse.formatDate(audioPausedDateTime);
          break;
      }

      _focusNodeAudioModificationTextField.requestFocus();
      // Select the text in the TextField
      _audioModificationTextEditingController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _audioModificationTextEditingController.text.length,
      );
    });
  }

  @override
  void dispose() {
    _audioModificationTextEditingController.removeListener(() {});
    _audioModificationTextEditingController.dispose();
    _focusNodeDialog.dispose();
    _focusNodeAudioModificationTextField.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeProviderVM themeProviderVM =
        Provider.of<ThemeProviderVM>(context); // by default, listen is true

    FocusScope.of(context).requestFocus(
      _focusNodeAudioModificationTextField,
    );

    String titleStr;
    String commentStr;
    String labelStr;
    String labelAndTextFieldTooltipStr;
    String modificationButtonStr;
    int flexibleValue;
    bool isInactive = false;

    switch (widget.audioModificationType) {
      case AudioModificationType.renameAudioFile:
        titleStr = AppLocalizations.of(context)!.renameAudioFileDialogTitle;
        commentStr = AppLocalizations.of(context)!.renameAudioFileDialogComment;
        labelStr = AppLocalizations.of(context)!.renameAudioFileLabel;
        labelAndTextFieldTooltipStr =
            AppLocalizations.of(context)!.renameAudioFileTooltip;
        modificationButtonStr =
            AppLocalizations.of(context)!.renameAudioFileButton;
        flexibleValue = 6;

        if (_audioModificationTextEditingController.text.trim().isEmpty) {
          isInactive = true;
        }
        break;
      case AudioModificationType.modifyAudioTitle:
        titleStr = AppLocalizations.of(context)!.modifyAudioTitleDialogTitle;
        commentStr =
            AppLocalizations.of(context)!.modifyAudioTitleDialogComment;
        labelStr = AppLocalizations.of(context)!.modifyAudioTitleLabel;
        labelAndTextFieldTooltipStr =
            AppLocalizations.of(context)!.modifyAudioTitleTooltip;
        modificationButtonStr =
            AppLocalizations.of(context)!.modifyAudioTitleButton;
        flexibleValue = 6;

        if (_audioModificationTextEditingController.text.trim().isEmpty) {
          isInactive = true;
        }
        break;
      case AudioModificationType.modifyAudioUrl:
        titleStr = AppLocalizations.of(context)!.modifyAudioUrlDialogTitle;
        commentStr = AppLocalizations.of(context)!.modifyAudioUrlDialogComment;
        labelStr = AppLocalizations.of(context)!.modifyAudioUrlLabel;
        labelAndTextFieldTooltipStr =
            AppLocalizations.of(context)!.modifyAudioUrlTooltip;
        modificationButtonStr =
            AppLocalizations.of(context)!.modifyAudioUrlButton;
        flexibleValue = 6;
        break;
      case AudioModificationType.playableEveryNDays:
        titleStr = AppLocalizations.of(context)!.playableEveryNDays;
        DateTime? audioPausedDateTime = widget.audio.audioPausedDateTime;
        final DateFormatVM dateFormatVMlistenFalse = Provider.of<DateFormatVM>(
          context,
          listen: false,
        );

        commentStr =
            AppLocalizations.of(context)!.modifyPlayableEveryNDaysDialogComment(
          audioPausedDateTime != null
              ? dateFormatVMlistenFalse.formatDate(
                  audioPausedDateTime,
                )
              : AppLocalizations.of(context)!.notYetPlayed,
        );
        labelStr = AppLocalizations.of(context)!.modifyPlayableEveryNDaysLabel;
        labelAndTextFieldTooltipStr =
            AppLocalizations.of(context)!.modifyPlayableEveryNDaysTooltip;
        modificationButtonStr =
            AppLocalizations.of(context)!.modifyPlayableEveryNDaysButton;
        flexibleValue = 1;
        break;
      case AudioModificationType.modifyAudioListenedDate:
        titleStr = AppLocalizations.of(context)!.modifyAudioListenedDate;
        DateTime? audioPausedDateTime = widget.audio.audioPausedDateTime;
        final DateFormatVM dateFormatVMlistenFalse = Provider.of<DateFormatVM>(
          context,
          listen: false,
        );

        commentStr =
            AppLocalizations.of(context)!.modifyAudioListenedDateDialogComment(
          audioPausedDateTime != null
              ? dateFormatVMlistenFalse.formatDate(
                  audioPausedDateTime,
                )
              : AppLocalizations.of(context)!.notYetPlayed,
        );
        labelStr = AppLocalizations.of(context)!.listenedDateLabel;
        labelAndTextFieldTooltipStr =
            AppLocalizations.of(context)!.modifyAudioListenedDateTooltip;
        modificationButtonStr =
            AppLocalizations.of(context)!.modifyAudioListenedDateButton;
        flexibleValue = 1;
        break;
    }

    return KeyboardListener(
      // Using FocusNode to enable clicking on Enter to close
      // the dialog
      focusNode: _focusNodeDialog,
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) {
            // executing the same code as in the audioModification
            // TextButton onPressed callback
            bool wasWarningDisplayed = _handleAudioModification(context);

            if (!wasWarningDisplayed) {
              Navigator.of(context)
                  .pop(_audioModificationTextEditingController.text);
            }
          }
        }
      },
      child: AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                key: const Key('audioModificationDialogTitleKey'),
                titleStr,
                textAlign: TextAlign.center,
                maxLines: 2,
              ),
            ),
            if (widget.helpItemsLst.isNotEmpty)
              IconButton(
                icon: IconTheme(
                  data: (themeProviderVM.currentTheme == AppTheme.dark
                          ? ScreenMixin.themeDataDark
                          : ScreenMixin.themeDataLight)
                      .iconTheme,
                  child: const Icon(
                    Icons.help_outline,
                    size: 40.0,
                  ),
                ),
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (context) => HelpDialog(
                      helpItemsLst: widget.helpItemsLst,
                    ),
                  );
                },
              ),
          ],
        ),
        actionsPadding: kDialogActionsPadding,
        content: SingleChildScrollView(
          child: ListBody(
            children: <Widget>[
              (commentStr.isNotEmpty)
                  ? createTitleCommentRowFunction(
                      titleTextWidgetKey:
                          const Key('audioModificationTitleCommentKey'),
                      context: context,
                      commentStr: commentStr,
                    )
                  : const SizedBox.shrink(),
              createFlexibleEditableRowFunction(
                valueTextFieldWidgetKey:
                    const Key('audioModificationTextField'),
                context: context,
                label: labelStr,
                labelAndTextFieldTooltip: labelAndTextFieldTooltipStr,
                controller: _audioModificationTextEditingController,
                textFieldFocusNode: _focusNodeAudioModificationTextField,
                editableFieldFlexValue: flexibleValue,
                isCursorAtStart:
                    false, // if true, cursor set at start at every text modification
              ),
            ],
          ),
        ),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                key: const Key('audioModificationButton'),
                onPressed: isInactive
                    ? null // This disables the button
                    : () {
                        bool wasWarningDisplayed =
                            _handleAudioModification(context);

                        if (!wasWarningDisplayed) {
                          Navigator.of(context).pop(
                              _audioModificationTextEditingController.text);
                        }
                      },
                child: Text(
                  modificationButtonStr,
                  style: _audioModificationTextEditingController.text
                          .trim()
                          .isEmpty
                      ? const TextStyle(
                          fontSize: kTextButtonFontSize) // Disabled style
                      : (themeProviderVM.currentTheme == AppTheme.dark)
                          ? kTextButtonStyleDarkMode
                          : kTextButtonStyleLightMode,
                ),
              ),
              TextButton(
                key: const Key('audioModificationCancelButton'),
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: Text(
                  AppLocalizations.of(context)!.cancelButton,
                  style: (themeProviderVM.currentTheme == AppTheme.dark)
                      ? kTextButtonStyleDarkMode
                      : kTextButtonStyleLightMode,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Returns true if a warning was displayed, false otherwise. The warning is displayed if the user
  /// enters an error when defining the playable only week days or month days. IIn this case, after
  /// the warning is displayed, the audio modification dialog is not closed and the user can correct
  /// the error. If no warning is displayed, the audio modification dialog is closed.
  bool _handleAudioModification(BuildContext context) {
    bool isWarningDisplayed = false;

    switch (widget.audioModificationType) {
      case AudioModificationType.renameAudioFile:
        isWarningDisplayed = _renameAudioFile(context);
        break;
      case AudioModificationType.modifyAudioTitle:
        _modifyAudioTitle(context);
        break;
      case AudioModificationType.modifyAudioUrl:
        _modifyAudioUrl(context);
        break;
      case AudioModificationType.playableEveryNDays:
        isWarningDisplayed = _modifyPlayableEveryDays(
          context: context,
        );
        break;
      case AudioModificationType.modifyAudioListenedDate:
        isWarningDisplayed = _modifyAudioListenedDate(
          context: context,
        );
        break;
    }

    return isWarningDisplayed;
  }

  /// Returns true if a warning was displayed by the AudioDownloadVM, false otherwise. The warning
  /// is displayed if the user adds ':', '/', or '\' in the audio file name.
  /// 
  /// In this case, after the warning is displayed, the audio modification dialog is not
  /// closed and the user can correct the error. If no warning is displayed, the audio modification
  /// dialog is closed.
  bool _renameAudioFile(BuildContext context) {
    String audioFileName = _audioModificationTextEditingController.text;
    AudioDownloadVM audioDownloadVMlistenFalse = Provider.of<AudioDownloadVM>(
      context,
      listen: false,
    );

    return audioDownloadVMlistenFalse.renameAudioFile(
      audio: widget.audio,
      audioModifiedFileName: audioFileName,
    );
  }

  void _modifyAudioTitle(BuildContext context) {
    String audioTitle = _audioModificationTextEditingController.text;
    AudioDownloadVM audioDownloadVMlistenFalse = Provider.of<AudioDownloadVM>(
      context,
      listen: false,
    );

    audioDownloadVMlistenFalse.modifyAudioTitle(
      audio: widget.audio,
      modifiedAudioTitle: audioTitle,
    );
  }

  void _modifyAudioUrl(BuildContext context) {
    String audioUrl = _audioModificationTextEditingController.text;
    AudioDownloadVM audioDownloadVMlistenFalse = Provider.of<AudioDownloadVM>(
      context,
      listen: false,
    );

    audioDownloadVMlistenFalse.modifyAudioUrl(
      audio: widget.audio,
      modifiedAudioUrl: audioUrl,
    );
  }

  /// Returns true if a warning was displayed by the AudioDownloadVM, false otherwise. The warning
  /// is displayed if the user enters an error when defining the playable only week days or month
  /// days. In this case, after the warning is displayed, the audio modification dialog is not
  /// closed and the user can correct the error. If no warning is displayed, the audio modification
  /// dialog is closed.
  bool _modifyPlayableEveryDays({
    required BuildContext context,
  }) {
    String playableOnlyWeekDaysStr =
        _audioModificationTextEditingController.text;
    AudioDownloadVM audioDownloadVMlistenFalse = Provider.of<AudioDownloadVM>(
      context,
      listen: false,
    );

    return audioDownloadVMlistenFalse.modifyPlayableEveryDaysValue(
      audio: widget.audio,
      modifiedPlayableEveryDaysValueStr: playableOnlyWeekDaysStr,
    );
  }

  /// Returns true if a warning was displayed by the AudioDownloadVM, false otherwise. The warning
  /// is displayed if the user enters an error when defining the playable only week days or month
  /// days. IIn this case, after the warning is displayed, the audio modification dialog is not
  /// closed and the user can correct the error. If no warning is displayed, the audio modification
  /// dialog is closed.
  bool _modifyAudioListenedDate({
    required BuildContext context,
  }) {
    String modifiedAudioListenedDate =
        _audioModificationTextEditingController.text;
    AudioDownloadVM audioDownloadVMlistenFalse = Provider.of<AudioDownloadVM>(
      context,
      listen: false,
    );

    return audioDownloadVMlistenFalse.modifyAudioListenedDate(
      dateFormatVMlistenFalse: Provider.of<DateFormatVM>(
        context,
        listen: false,
      ),
      audio: widget.audio,
      modifiedAudioListenedDateStr: modifiedAudioListenedDate,
    );
  }
}
