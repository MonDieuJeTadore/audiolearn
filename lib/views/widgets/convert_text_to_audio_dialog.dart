import 'package:audiolearn/utils/ui_util.dart';
import 'package:audiolearn/viewmodels/audio_download_vm.dart';
import 'package:audiolearn/viewmodels/date_format_vm.dart';
import 'package:audiolearn/viewmodels/playlist_list_vm.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../constants.dart';
import '../../models/audio.dart';
import '../../models/text_to_mp3_audio_file.dart';
import '../../models/playlist.dart';
import '../../models/sort_filter_parameters.dart';
import '../../viewmodels/theme_provider_vm.dart';
import '../../viewmodels/audio_player_vm.dart';
import '../../viewmodels/comment_vm.dart';
import '../../viewmodels/text_to_speech_vm.dart';
import '../../viewmodels/warning_message_vm.dart';
import '../screen_mixin.dart';
import '../../services/settings_data_service.dart';
import 'confirm_action_dialog.dart';

class ConvertTextToAudioDialog extends StatefulWidget {
  final Playlist targetPlaylist;
  final FocusNode focusNode;
  final WarningMessageVM warningMessageVMlistenFalse;
  final SettingsDataService settingsDataService;

  const ConvertTextToAudioDialog({
    super.key,
    required this.settingsDataService,
    required this.warningMessageVMlistenFalse,
    required this.targetPlaylist,
    required this.focusNode,
  });

  @override
  // ignore: library_private_types_in_public_api
  _ConvertTextToAudioDialogState createState() =>
      _ConvertTextToAudioDialogState();
}

class _ConvertTextToAudioDialogState extends State<ConvertTextToAudioDialog>
    with ScreenMixin {
  final TextEditingController _textToConvertController =
      TextEditingController();
  String _textToConvert = '';

  final _textToConvertFocusNode = FocusNode();

  Color _textToConvertIconColor = kDarkAndLightDisabledIconColor;

  // Voice selection state
  bool _isVoiceMan = true; // Default to masculine voice

  // Clear end line characters state
  bool _clearEndLineChars = false; // Default to masculine voice

  bool _isAnythingPlaying = false;

  @override
  void initState() {
    super.initState();

    // Add this line to request focus on the TextField after the build
    // method has been called
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusScope.of(context).requestFocus(
        _textToConvertFocusNode,
      );
    });

    /// In this method, the context is available.
    Future.delayed(Duration.zero, () {
      _textToConvertController.text = '';
      _textToConvert = '';
      _textToConvertIconColor = kDarkAndLightDisabledIconColor;
    });
  }

  @override
  void dispose() {
    _textToConvertController.dispose();
    _textToConvertFocusNode.dispose();

    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final ThemeProviderVM themeProviderVMlistenFalse =
        Provider.of<ThemeProviderVM>(
      context,
      listen: false,
    );
    final DateFormatVM dateFormatVMlistenFalse = Provider.of<DateFormatVM>(
      context,
      listen: false,
    );
    final TextToSpeechVM textToSpeechVMlistenTrue = Provider.of<TextToSpeechVM>(
      context,
      listen: true,
    );

    // Check if the keyboard is visible by checking if the bottom
    // view inset is greater than zero. This will determine the
    // maxLines of the TextField to avoid it being too small when
    // the keyboard is not visible and too big when the keyboard is
    // visible.
    final bool isKeyboardVisible = MediaQuery.of(context).viewInsets.bottom > 0;

    // This avoids that after reopening the text to audio dialog,
    // the previous text is still listenable. It is very important
    // that notify is false, otherwise an exception happens and
    // the dialog does not work correctly.
    textToSpeechVMlistenTrue.updateInputText(
      text: _textToConvert,
      notify: false,
    );

    return Theme(
      data: themeProviderVMlistenFalse.currentTheme == AppTheme.dark
          ? ScreenMixin.themeDataDark
          : ScreenMixin.themeDataLight,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          leading: IconButton(
            key: const Key('convertTextToAudioBackButton'),
            icon: const Icon(Icons.arrow_back),
            onPressed: () => onCloseOrBackButton(
              context: context,
              textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
            ),
            tooltip: AppLocalizations.of(context)!.backButtonTooltip,
          ),
          title: Text(
            key: const Key('convertTextToAudioDialogTitleKey'),
            AppLocalizations.of(context)!.convertTextToAudioDialogTitle,
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center, // Centered multi lines text
            maxLines: 2,
          ),
          centerTitle: true,
          actions: [
            IconButton(
              icon: IconTheme(
                data: (themeProviderVMlistenFalse.currentTheme == AppTheme.dark
                        ? ScreenMixin.themeDataDark
                        : ScreenMixin.themeDataLight)
                    .iconTheme,
                child: const Icon(
                  Icons.help_outline,
                  size: 39.0, // 40 is too big for french version
                ),
              ),
              onPressed: () {
                UiUtil.displayHelp(
                    context: context,
                    categoryId: "text_to_speech_conversion",
                    categoryIdTitle: "Conversion de texte en audio",
                    categoryIdDescription:
                        "Convertir un texte en audio. Par exemple, transformer une prière écrite en prière écoutable.");
              },
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(0.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildTextToConvertFieldAndDeleteButton(
                      context: context,
                      textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
                      isKeyboardVisible: isKeyboardVisible,
                    ),
                    const SizedBox(
                      height: kDialogTextFieldVerticalSeparation,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(0.0),
                      child: textToSpeechVMlistenTrue.isConverting
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                  Text(
                                    AppLocalizations.of(context)!.creatingMp3,
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    style: kDialogTitlesStyle,
                                    key: const Key('conversionTextKey'),
                                  ),
                                  SizedBox(width: 20.0),
                                  SizedBox(
                                    width: 24, // taille souhaitée
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                    ),
                                  ),
                                ])
                          : Center(
                              child: Text(
                                AppLocalizations.of(context)!
                                    .conversionVoiceSelection,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: kDialogTitlesStyle,
                                key: const Key('voiceSelectionTitleKey'),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            _buildVoiceSelectionCheckboxes(
              context: context,
            ),
            _buildClearEndLineCharsCheckbox(
              context: context,
            ),
            _buildActionButtonsLine(
              context: context,
              themeProviderVM: themeProviderVMlistenFalse,
              dateFormatVMlistenFalse: dateFormatVMlistenFalse,
              textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextToConvertFieldAndDeleteButton({
    required BuildContext context,
    required TextToSpeechVM textToSpeechVMlistenTrue,
    required bool isKeyboardVisible,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Tooltip(
                message:
                    AppLocalizations.of(context)!.textToConvertTextFieldTooltip,
                child: Text(
                  AppLocalizations.of(context)!.textToConvert('{'),
                  style: kDialogTitlesStyle,
                  maxLines: 2,
                  key: const Key('textToConvertTitleKey'),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(
          height: 5,
        ),
        Row(
          children: [
            Flexible(
              child: TextField(
                key: const Key('textToConvertTextField'),
                focusNode: _textToConvertFocusNode,
                style: kDialogTextFieldStyle,
                maxLines: isKeyboardVisible ? 10 : 19,
                decoration: getDialogTextFieldInputDecoration(
                  hintText:
                      AppLocalizations.of(context)!.textToConvertTextFieldHint,
                ),
                controller: _textToConvertController,
                keyboardType: TextInputType
                    .multiline, // Enable clicking on Enter to create a new line
                onChanged: (text) {
                  _textToConvert = text;
                  textToSpeechVMlistenTrue.updateInputText(
                    text: text,
                    notify: true,
                  );

                  // setting the Delete button color according to the
                  // TextField content ...
                  _textToConvertIconColor = _textToConvert.isNotEmpty
                      ? kDarkAndLightEnabledIconColor
                      : kDarkAndLightDisabledIconColor;

                  setState(() {}); // necessary to update Delete button color
                },
              ),
            ),
            SizedBox(
              width: kSmallIconButtonWidth,
              child: IconButton(
                key: const Key('deleteTextToConvertIconButton'),
                onPressed: () async {
                  _clearTextToConvertField();
                  _textToConvertFocusNode.requestFocus();
                  setState(() {}); // necessary to update Delete button color
                },
                padding: const EdgeInsets.all(0),
                style: ButtonStyle(
                  // Highlight button when pressed
                  padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
                    const EdgeInsets.symmetric(
                        horizontal: kSmallButtonInsidePadding, vertical: 0),
                  ),
                  overlayColor: iconButtonTapModification, // Tap feedback color
                ),
                icon: Icon(
                  Icons.clear,
                  // since in the Dialog the disabled IconButton color
                  // is not grey, we need to set it manually. Additionally,
                  // the sentence TextField onChanged callback must execute
                  // setState() to update the IconButton color
                  color: _textToConvertIconColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _clearTextToConvertField() {
    _textToConvertController.clear();
    _textToConvert = '';
    _textToConvertIconColor = kDarkAndLightDisabledIconColor;
  }

  /// Create Reset (X), Save or Apply, Delete and Cancel buttons.
  ///
  /// Save button is displayed when the sort filter name is defined.
  /// If the sort filter name is empty, the Apply button is displayed.
  Column _buildActionButtonsLine({
    required BuildContext context,
    required ThemeProviderVM themeProviderVM,
    required DateFormatVM dateFormatVMlistenFalse,
    required TextToSpeechVM textToSpeechVMlistenTrue,
  }) {
    final AudioDownloadVM audioDownloadVMlistenFalse =
        Provider.of<AudioDownloadVM>(
      context,
      listen: false,
    );

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildListenTextButton(
              context: context,
              themeProviderVM: themeProviderVM,
              textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
            ),
            _buildCreateMP3Button(
              context: context,
              themeProviderVM: themeProviderVM,
              textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
              audioDownloadVMlistenFalse: audioDownloadVMlistenFalse,
              selectedPlaylistDownloadPath: widget.targetPlaylist.downloadPath,
            ),
            SizedBox(
              height: kNormalButtonHeight,
              child: TextButton(
                key: const Key('convertTextToAudioCloseButton'),
                style: ButtonStyle(
                  shape: getButtonRoundedShape(
                      currentTheme: themeProviderVM.currentTheme,
                      isButtonEnabled: true,
                      context: context),
                  padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
                    const EdgeInsets.symmetric(
                      horizontal: kSmallButtonInsidePadding,
                      vertical: 0,
                    ),
                  ),
                  overlayColor: textButtonTapModification, // Tap feedback color
                ),
                onPressed: () {
                  onCloseOrBackButton(
                    context: context,
                    textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
                  );
                },
                child: Text(
                  AppLocalizations.of(context)!.closeTextButton,
                  style: (themeProviderVM.currentTheme == AppTheme.dark)
                      ? kTextButtonStyleDarkMode
                      : kTextButtonStyleLightMode,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(
          height: 10,
        ),
      ],
    );
  }

  void onCloseOrBackButton({
    required BuildContext context,
    required TextToSpeechVM textToSpeechVMlistenTrue,
  }) {
    _stopAllAudio(
      textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
    );

    // Calling this method ensures that if the user re-converts
    // an existing converted audio file, the audio player will
    // play the new version of the audio file with the right
    // duration and not the old one, which would uncorrectly
    // position the audio player view audio slider and set the
    // audio end position field incorrectly.
    Provider.of<AudioPlayerVM>(
      context,
      listen: false,
    ).clearCurrentAudio();

    Provider.of<AudioDownloadVM>(
      context,
      listen: false,
    ).doNotifyListeners();

    Navigator.of(context).pop();
  }

  Widget _buildListenTextButton({
    required BuildContext context,
    required ThemeProviderVM themeProviderVM,
    required TextToSpeechVM textToSpeechVMlistenTrue,
  }) {
    // Check if either TTS is speaking OR audio file is playing
    _isAnythingPlaying = textToSpeechVMlistenTrue.isSpeaking;

    return SizedBox(
      // Dynamic width: increase when showing "Stop playing" text
      width: _isAnythingPlaying
          ? kGreaterButtonWidth + 20 // Increased width for "Stop playing"
          : kGreaterButtonWidth + 20, // Original width for "Listen"
      height: kNormalButtonHeight,
      child: Tooltip(
        message: _isAnythingPlaying
            ? AppLocalizations.of(context)!.stopListeningTextButtonTooltip
            : AppLocalizations.of(context)!.listenTextButtonTooltip,
        child: TextButton(
          key: const Key('listen_text_button'),
          style: ButtonStyle(
            shape: getButtonRoundedShape(
                currentTheme: themeProviderVM.currentTheme,
                isButtonEnabled:
                    textToSpeechVMlistenTrue.inputText.trim().isNotEmpty,
                context: context),
            padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
              const EdgeInsets.symmetric(
                horizontal: kSmallButtonInsidePadding,
                vertical: 0,
              ),
            ),
            overlayColor: textButtonTapModification, // Tap feedback color
          ),
          onPressed: textToSpeechVMlistenTrue.inputText.trim().isEmpty
              ? null // This will disable the button and apply disabled styling
              : () {
                  if (_isAnythingPlaying) {
                    _stopAllAudio(
                        textToSpeechVMlistenTrue: textToSpeechVMlistenTrue);
                  } else {
                    textToSpeechVMlistenTrue.speakText(
                      isVoiceMan: _isVoiceMan,
                      clearEndLineChars: _clearEndLineChars,
                    );
                  }
                },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                _isAnythingPlaying ? Icons.stop : Icons.volume_up,
                size: 18,
              ),
              const SizedBox(
                  width: 4), // Add small spacing between icon and text
              Flexible(
                // Add Flexible to prevent text overflow
                child: Text(
                  _isAnythingPlaying
                      ? AppLocalizations.of(context)!.stopListeningTextButton
                      : AppLocalizations.of(context)!.listenTextButton,
                  style: textToSpeechVMlistenTrue.inputText.trim().isEmpty
                      ? const TextStyle(
                          fontSize: kTextButtonFontSize) // Disabled style
                      : (themeProviderVM.currentTheme == AppTheme.dark)
                          ? kTextButtonStyleDarkMode
                          : kTextButtonStyleLightMode,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Method to stop all audio (both TTS and audio file playback)
  void _stopAllAudio({
    required TextToSpeechVM textToSpeechVMlistenTrue,
  }) {
    // Stop TTS speaking
    textToSpeechVMlistenTrue.stopSpeaking();
  }

  Widget _buildCreateMP3Button({
    required BuildContext context,
    required ThemeProviderVM themeProviderVM,
    required TextToSpeechVM textToSpeechVMlistenTrue,
    required AudioDownloadVM audioDownloadVMlistenFalse,
    required String selectedPlaylistDownloadPath,
  }) {
    return SizedBox(
      // sets the rounded TextButton size improving the distance
      // between the button text and its boarder
      width: kGreaterButtonWidth * 1.4,
      height: kNormalButtonHeight,
      child: Tooltip(
        message: AppLocalizations.of(context)!.createAudioFileButtonTooltip,
        child: TextButton(
          key: const Key('create_audio_file_button'),
          style: ButtonStyle(
            shape: getButtonRoundedShape(
                currentTheme: themeProviderVM.currentTheme,
                isButtonEnabled:
                    textToSpeechVMlistenTrue.inputText.trim().isNotEmpty,
                context: context),
            padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
              const EdgeInsets.symmetric(
                horizontal: kSmallButtonInsidePadding,
                vertical: 0,
              ),
            ),
            overlayColor: textButtonTapModification, // Tap feedback color
          ),
          onPressed: textToSpeechVMlistenTrue.inputText.trim().isEmpty
              ? null
              : () => _showFileNameDialog(
                    context: context,
                    themeProviderVM: themeProviderVM,
                    textToSpeechVMlistenTrue: textToSpeechVMlistenTrue,
                    audioDownloadVMlistenFalse: audioDownloadVMlistenFalse,
                    targetPlaylist: widget.targetPlaylist,
                  ),
          child: Text(
            AppLocalizations.of(context)!.createAudioFileButton,
            style: textToSpeechVMlistenTrue.inputText.trim().isEmpty
                ? const TextStyle(
                    fontSize: kTextButtonFontSize) // Disabled style
                : (themeProviderVM.currentTheme == AppTheme.dark)
                    ? kTextButtonStyleDarkMode
                    : kTextButtonStyleLightMode,
          ),
        ),
      ),
    );
  }

  Future<void> _showFileNameDialog({
    required BuildContext context,
    required ThemeProviderVM themeProviderVM,
    required TextToSpeechVM textToSpeechVMlistenTrue,
    required AudioDownloadVM audioDownloadVMlistenFalse,
    required Playlist targetPlaylist,
  }) async {
    final PlaylistListVM playlistListVMlistenFalse =
        Provider.of<PlaylistListVM>(
      context,
      listen: false,
    );
    final TextEditingController fileNameController = TextEditingController();

    // Used to give the focus back to the file name TextField after
    // the Select existing file dialog was closed, so that pressing
    // Enter twice (Confirm, then Create MP3) works.
    final FocusNode fileNameFocusNode = FocusNode();

    final List<String> existingMp3FileNames =
        playlistListVMlistenFalse.getConvertedAudioFileNamesInPlaylist(
      playlist: targetPlaylist,
    );

    final fileName = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        // Same action as the 'Create MP3' button. Used by the button,
        // by the Enter key (Windows) and by the soft keyboard 'done'
        // action (Android).
        void submitFileName() {
          final name = fileNameController.text.trim();
          if (name.isNotEmpty) {
            Navigator.of(context).pop(name);
          }
        }

        // The TextField is autofocused, so the CallbackShortcuts
        // subtree has the focus and receives the Enter key. Since the
        // Enter key event is handled here, it is not forwarded to the
        // TextField, so submitFileName() is not executed twice.
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter): submitFileName,
            const SingleActivator(LogicalKeyboardKey.numpadEnter):
                submitFileName,
          },
          child: AlertDialog(
            title: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    AppLocalizations.of(context)!.mp3FileName,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                  ),
                ),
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
                    UiUtil.displayHelp(
                        context: context,
                        categoryId: "text_to_speech_conversion",
                        categoryIdTitle: "Conversion de texte en audio",
                        categoryIdDescription:
                            "Convertir un texte en audio. Par exemple, transformer une prière écrite en prière écoutable.");
                  },
                ),
              ],
            ),
            // ✅ Envelopper le contenu dans SingleChildScrollView
            content: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    (existingMp3FileNames.isEmpty)
                        // if no converted files exist in the playlist, the
                        // select file to replace button is not displayed and
                        // the user can directly enter the new file name
                        ? const SizedBox.shrink()
                        : Center(
                            child: Column(
                              children: [
                                Tooltip(
                                  message: AppLocalizations.of(context)!
                                      .selectMp3FileToReplaceTooltip,
                                  child: ElevatedButton(
                                    key: const Key(
                                        'select_mp3_file_to_replace_button_key'),
                                    onPressed: () async {
                                      final selectedFileName =
                                          await showDialog<String>(
                                        context: context,
                                        barrierDismissible: false,
                                        builder: (dialogContext) =>
                                            _Mp3FileSelectionDialog(
                                          themeProviderVM: themeProviderVM,
                                          mp3FileNames: existingMp3FileNames,
                                          textToSpeechVM:
                                              textToSpeechVMlistenTrue,
                                          targetPlaylist: targetPlaylist,
                                        ),
                                      );

                                      if (selectedFileName != null &&
                                          selectedFileName.isNotEmpty) {
                                        fileNameController.value =
                                            TextEditingValue(
                                          text: selectedFileName,
                                          // Place the cursor at the start
                                          selection:
                                              const TextSelection.collapsed(
                                            offset: 0,
                                          ),
                                        );
                                      }

                                      // Make the file name TextField the
                                      // current field (also after Cancel),
                                      // so that the next Enter key press
                                      // executes Create MP3. The request
                                      // is done after the next frame,
                                      // otherwise the Navigator focus
                                      // restoration, which gives the focus
                                      // back to the Select existing file
                                      // button, overrides it.
                                      WidgetsBinding.instance
                                          .addPostFrameCallback((_) {
                                        fileNameFocusNode.requestFocus();

                                        // On desktop, a TextField gaining
                                        // the focus selects its whole
                                        // content. Once this is done, the
                                        // selection is replaced by a cursor
                                        // at the start position.
                                        WidgetsBinding.instance
                                            .addPostFrameCallback((_) {
                                          fileNameController.selection =
                                              const TextSelection.collapsed(
                                            offset: 0,
                                          );
                                        });
                                      });
                                    },
                                    child: Text(
                                      AppLocalizations.of(context)!
                                          .selectMp3FileToReplace,
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                    SizedBox(height: 16),
                    Text(AppLocalizations.of(context)!.enterMp3FileName),
                    SizedBox(height: 16),
                    TextField(
                      key: const Key('mp3FileNameTextFieldKey'),
                      controller: fileNameController,
                      focusNode: fileNameFocusNode,
                      decoration: InputDecoration(
                        hintText: AppLocalizations.of(context)!.myMp3FileName,
                        border: OutlineInputBorder(),
                        suffixText: '.mp3',
                      ),
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      // Android soft keyboard 'done' action
                      onSubmitted: (_) => submitFileName(),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton(
                    key: const Key('create_mp3_button_key'),
                    onPressed: submitFileName,
                    child: Text(AppLocalizations.of(context)!.createMP3),
                  ),
                  TextButton(
                    key: const Key('cancel_mp3_creation_button_key'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(AppLocalizations.of(context)!.cancelButton),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    bool cancelTextToAudioCreation = false;

    if (fileName != null && fileName.trim().isNotEmpty) {
      final AudioPlayerVM audioPlayerVMlistenFalse = Provider.of<AudioPlayerVM>(
        context,
        listen: false,
      );

      Audio? existingAudio = targetPlaylist.getAudioByFileNameNoExt(
        audioFileNameNoExt: fileName.replaceFirst('.mp3', ''),
      );

      if (existingAudio != null) {
        await showDialog<dynamic>(
          context: context,
          barrierDismissible:
              false, // This line prevents the dialog from closing when
          //            tapping outside the dialog
          builder: (BuildContext context) {
            return ConfirmActionDialog(
              actionFunction: returnConfirmAction,
              actionFunctionArgs: [],
              dialogTitleOne:
                  AppLocalizations.of(context)!.replaceMp3FileDialogTitle,
              dialogTitleOneReducedFontSize: true,
              dialogContent:
                  AppLocalizations.of(context)!.replaceExistingAudioInPlaylist(
                fileName,
                targetPlaylist.title,
              ),
            );
          },
        ).then((result) {
          if (result == ConfirmAction.cancel) {
            cancelTextToAudioCreation = true;
          }
        });
      }

      if (cancelTextToAudioCreation) {
        return;
      }

      if (existingAudio != null) {
        // The replaced MP3 may be open in the audio player (Windows file
        // lock), which would make writing the new version fail.
        await audioPlayerVMlistenFalse.releaseAudioFileHandle();
      }

      // Pass voice selection to MP3 conversion
      await textToSpeechVMlistenTrue.convertTextToMP3WithFileName(
        audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
        warningMessageVMlistenFalse: widget.warningMessageVMlistenFalse,
        fileName: fileName,
        mp3FileDirectory: targetPlaylist.downloadPath,
        isVoiceMan: _isVoiceMan,
        clearEndLineChars: _clearEndLineChars,
      );

      TextToMp3AudioFile? currentAudioFile =
          textToSpeechVMlistenTrue.currentAudioFile;

      if (currentAudioFile != null) {
        if (!context.mounted) return;

        await audioDownloadVMlistenFalse.importConvertedAudioFileInPlaylist(
          commentVMlistenFalse: Provider.of<CommentVM>(
            context,
            listen: false,
          ),
          targetPlaylist: targetPlaylist,
          currentAudioFile: currentAudioFile,
          commentTitle: AppLocalizations.of(context)!.speech,
          wasConvertedAudioAdded:
              existingAudio == null, // if false (existingAudio != null),
          //                            the converted audio was replaced
        );
      }
    }
  }

  ConfirmAction returnConfirmAction() {
    return ConfirmAction.confirm;
  }

  Row _buildVoiceSelectionCheckboxes({
    required BuildContext context,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(AppLocalizations.of(context)!.masculineVoice),
        Checkbox(
          key: const Key('masculineVoiceCheckbox'),
          value: _isVoiceMan,
          onChanged: (bool? newValue) {
            if (newValue == true) {
              setState(() {
                _isVoiceMan = true;
              });
            }

            // now clicking on Enter in the field containing the text
            // to convert works since the Checkbox isn't focused anymore
            _textToConvertFocusNode.requestFocus();
          },
        ),
        Text(AppLocalizations.of(context)!.femineVoice),
        Checkbox(
          key: const Key('femineVoiceCheckbox'),
          value: !_isVoiceMan,
          onChanged: (bool? newValue) {
            if (newValue == true) {
              setState(() {
                _isVoiceMan = false;
              });
            }

            // now clicking on Enter in the field containing the text
            // to convert works since the Checkbox isn't focused anymore
            _textToConvertFocusNode.requestFocus();
          },
        ),
      ],
    );
  }

  Row _buildClearEndLineCharsCheckbox({
    required BuildContext context,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Tooltip(
          message: AppLocalizations.of(context)!.clearEndLineSelectionTooltip,
          child: Text(AppLocalizations.of(context)!.clearEndLineSelection),
        ),
        Checkbox(
          key: const Key('clearEndLineCheckbox'),
          value: _clearEndLineChars,
          onChanged: (bool? newValue) {
            if (newValue == true) {
              setState(() {
                _clearEndLineChars = true;
              });
            } else {
              setState(() {
                _clearEndLineChars = false;
              });
            }

            // now clicking on Enter works since the
            // Checkbox is not focused anymore
            _textToConvertFocusNode.requestFocus();
          },
        ),
      ],
    );
  }
}

class FilterAndSortAudioParameters {
  final List<SortingOption> _sortingOptionLst;
  List<SortingOption> get sortingOptionLst => _sortingOptionLst;

  final String _videoTitleAndDescriptionSearchWords;
  String get videoTitleAndDescriptionSearchWords =>
      _videoTitleAndDescriptionSearchWords;

  bool ignoreCase;
  bool searchInVideoCompactDescription;
  bool asc;

  FilterAndSortAudioParameters({
    required List<SortingOption> sortingOptionLst,
    required String videoTitleAndDescriptionSearchWords,
    required this.ignoreCase,
    required this.searchInVideoCompactDescription,
    required this.asc,
  })  : _videoTitleAndDescriptionSearchWords =
            videoTitleAndDescriptionSearchWords,
        _sortingOptionLst = sortingOptionLst;
}

class _Mp3FileSelectionDialog extends StatefulWidget {
  final ThemeProviderVM themeProviderVM;
  final List<String> mp3FileNames;
  final TextToSpeechVM textToSpeechVM;
  final Playlist targetPlaylist;

  const _Mp3FileSelectionDialog({
    required this.themeProviderVM,
    required this.mp3FileNames,
    required this.textToSpeechVM,
    required this.targetPlaylist,
  });

  @override
  State<_Mp3FileSelectionDialog> createState() =>
      _Mp3FileSelectionDialogState();
}

class _Mp3FileSelectionDialogState extends State<_Mp3FileSelectionDialog> {
  String? _selectedFileName;
  final ScrollController _scrollController = ScrollController();

  @override
  initState() {
    super.initState();

    _selectedFileName = widget.textToSpeechVM.getFileToUpdateName(
      playlist: widget.targetPlaylist,
      mp3FileNames: widget.mp3FileNames,
    );

    // Scroll to the selected item after the widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_selectedFileName != null) {
        final selectedIndex = widget.mp3FileNames.indexOf(_selectedFileName!);

        if (selectedIndex > 0) {
          // Estimate item height - adjust kEstimatedItemHeight to match
          // your actual CheckboxListTile height
          const double kEstimatedItemHeight = 72.0;

          _scrollController.animateTo(
            selectedIndex * kEstimatedItemHeight,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose(); // Don't forget to dispose
    super.dispose();
  }

  /// Same action as the 'Confirm' button. Used by the button and by
  /// the Enter key (Windows). Does nothing if no file is selected,
  /// like the disabled Confirm button.
  void _confirmSelection() {
    if (_selectedFileName == null) {
      return;
    }

    // Remove .mp3 extension if present
    final String nameWithoutExtension = _selectedFileName!.endsWith('.mp3')
        ? _selectedFileName!.substring(0, _selectedFileName!.length - 4)
        : _selectedFileName!;

    Navigator.of(context).pop(nameWithoutExtension);
  }

  @override
  Widget build(BuildContext context) {
    // The CallbackShortcuts is placed nearer to the focused widget than
    // the app level Shortcuts, so Enter confirms the selection instead
    // of toggling a focused CheckboxListTile.
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.enter): _confirmSelection,
        const SingleActivator(LogicalKeyboardKey.numpadEnter):
            _confirmSelection,
      },
      // Autofocus is required so that the dialog subtree has the focus
      // and receives the Enter key without the user clicking first.
      child: Focus(
        autofocus: true,
        child: AlertDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  AppLocalizations.of(context)!.selectMp3FileToReplace,
                  textAlign: TextAlign.center, // Centered multi lines text
                  maxLines: 2,
                ),
              ),
              IconButton(
                icon: IconTheme(
                  data: (widget.themeProviderVM.currentTheme == AppTheme.dark
                          ? ScreenMixin.themeDataDark
                          : ScreenMixin.themeDataLight)
                      .iconTheme,
                  child: const Icon(
                    Icons.help_outline,
                    size: 40.0,
                  ),
                ),
                onPressed: () {
                  UiUtil.displayHelp(
                      context: context,
                      categoryId: "text_to_speech_conversion",
                      categoryIdTitle: "Conversion de texte en audio",
                      categoryIdDescription:
                          "Convertir un texte en audio. Par exemple, transformer une prière écrite en prière écoutable.");
                },
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              controller: _scrollController,
              itemCount: widget.mp3FileNames.length,
              itemBuilder: (context, index) {
                final fileName = widget.mp3FileNames[index];
                final isSelected = _selectedFileName == fileName;

                return CheckboxListTile(
                  key: Key('mp3_file_checkbox_$index'),
                  title: Text(fileName),
                  value: isSelected,
                  onChanged: (bool? value) {
                    setState(() {
                      if (value == true) {
                        _selectedFileName = fileName;
                      } else {
                        _selectedFileName = null;
                      }
                    });
                  },
                  controlAffinity: ListTileControlAffinity.leading,
                );
              },
            ),
          ),
          actions: [
            ElevatedButton(
              key: const Key('confirm_selection_button_key'),
              onPressed: _selectedFileName != null
                  ? _confirmSelection
                  : null, // Button disabled when nothing selected
              child: Text(AppLocalizations.of(context)!.confirmButton),
            ),
            TextButton(
              key: const Key('cancel_selection_button_key'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(AppLocalizations.of(context)!.cancelButton),
            ),
          ],
        ),
      ),
    );
  }
}
