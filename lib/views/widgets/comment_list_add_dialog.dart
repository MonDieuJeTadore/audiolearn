import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../l10n/app_localizations.dart';
import 'package:provider/provider.dart';

import '../../constants.dart';
import '../../models/audio.dart';
import '../../models/comment.dart';
import '../../utils/duration_expansion.dart';
import '../../services/settings_data_service.dart';
import '../../viewmodels/audio_player_vm.dart';
import '../../viewmodels/comment_vm.dart';
import '../../viewmodels/date_format_vm.dart';
import '../../viewmodels/picture_vm.dart';
import '../../viewmodels/theme_provider_vm.dart';
import '../screen_mixin.dart';
import 'audio_extractor_screen.dart';
import 'comment_add_edit_dialog.dart';

/// A global manager class for handling comment dialog overlays throughout the application.
///
/// This utility class manages display, replacement, and dismissal of comment dialogs
/// that are presented as overlays. It ensures only one comment dialog overlay exists
/// at any given time, preventing unintended UI stacking and providing centralized
/// overlay control.
///
/// The class uses static members to maintain a singleton-like pattern, allowing
/// any part of the application to access the same overlay state.
class CommentDialogManager {
  // Stores the currently active overlay entry.
  //
  // This static variable holds a reference to the currently
  // displayed comment dialog overlay. When null, no comment
  // dialog overlay is currently displayed.
  static OverlayEntry? _currentOverlay;

  // **NEW**: Callback to notify when overlay is closed
  static VoidCallback? _onOverlayClosed;

  /// Closes and removes the currently active overlay if one exists.
  ///
  /// This method safely removes any active overlay from the widget tree and
  /// resets the reference to null. If no overlay is currently active,
  /// this method has no effect.
  ///
  /// Usage example:
  /// ```dart
  /// // When needing to dismiss the comment dialog
  /// CommentDialogManager.closeCurrentOverlay();
  /// ```
  static void closeCurrentOverlay() {
    if (_currentOverlay != null) {
      _currentOverlay!.remove();
      _currentOverlay = null;

      // **NEW**: Notify that overlay was closed
      if (_onOverlayClosed != null) {
        _onOverlayClosed!();
        _onOverlayClosed = null;
      }
    }
  }

  /// Sets a new overlay as the current active overlay.
  ///
  /// This method first closes any existing overlay using [closeCurrentOverlay],
  /// then assigns the provided [entry] as the new current overlay.
  ///
  /// This ensures that only one comment dialog overlay is displayed at a time,
  /// preventing UI clutter and potential memory leaks.
  ///
  /// Parameters:
  ///   * [entry] - The new OverlayEntry to be set as the current overlay.
  ///   * [onClosed] - **NEW**: Optional callback to be called when overlay is closed.
  ///
  /// Usage example:
  /// ```dart
  /// final overlayEntry = OverlayEntry(
  ///   builder: (context) => CommentDialog(...),
  /// );
  /// CommentDialogManager.setCurrentOverlay(overlayEntry, onClosed: () {
  ///   print('Overlay was closed');
  /// });
  /// overlayState.insert(overlayEntry);
  /// ```
  static void setCurrentOverlay(OverlayEntry entry, {VoidCallback? onClosed}) {
    // Close any previous overlay before opening a new one
    closeCurrentOverlay();
    _currentOverlay = entry;
    _onOverlayClosed = onClosed;
  }

  // Indicates whether there is currently an active overlay.
  //
  // Returns true if there is an active comment dialog overlay,
  // false otherwise.
  //
  // This getter can be used to check if a comment dialog is
  // currently being displayed before attempting to show a
  // new one or to determine which UI behavior to use.
  //
  // Usage example:
  // ```dart
  // if (CommentDialogManager.hasActiveOverlay) {
  //   // Use the overlay-specific closing mechanism
  //   CommentDialogManager.closeCurrentOverlay();
  // } else {
  //   // Use standard dialog navigation
  //   Navigator.of(context).pop();
  // }
  // ```
  static bool get hasActiveOverlay => _currentOverlay != null;
}

class CommentDeleteConfirmActionDialog extends StatefulWidget {
  final Function actionFunction;
  final List<dynamic> actionFunctionArgs;
  final String dialogTitle;
  final String dialogContent;
  final VoidCallback? onCancel;

  const CommentDeleteConfirmActionDialog({
    super.key,
    required this.actionFunction,
    required this.actionFunctionArgs,
    required this.dialogTitle,
    required this.dialogContent,
    this.onCancel,
  });

  @override
  State<CommentDeleteConfirmActionDialog> createState() =>
      _CommentDeleteConfirmActionDialogState();
}

class _CommentDeleteConfirmActionDialogState
    extends State<CommentDeleteConfirmActionDialog> {
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Request focus after the widget is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        FocusScope.of(context).requestFocus(_focusNode);
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDarkTheme = Theme.of(context).brightness == Brightness.dark;

    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: (event) async {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) {
            // Execute the action function with its arguments
            await _executeActionFunction();

            // If we don't use the onCancel callback, close with Navigator
            if (widget.onCancel == null) {
              if (mounted) {
                Navigator.of(context).pop();
              }
            }
          }
        }
      },
      child: AlertDialog(
        title: Text(
          key: const Key('dialogTitle'),
          widget.dialogTitle,
          textAlign: TextAlign.center,
          maxLines: 2,
        ),
        content: Text(
          key: const Key('dialogContent'),
          widget.dialogContent,
        ),
        actions: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                key: const Key('confirmButton'),
                child: Text(
                  AppLocalizations.of(context)!.confirmButton,
                  style: (isDarkTheme)
                      ? kTextButtonStyleDarkMode
                      : kTextButtonStyleLightMode,
                ),
                onPressed: () async {
                  // Execute the action function with its arguments
                  await _executeActionFunction();

                  // If we don't use the onCancel callback, close with Navigator
                  if (widget.onCancel == null) {
                    Navigator.of(context).pop();
                  }
                  // Otherwise, the overlay will be closed by the modified actionFunction
                },
              ),
              TextButton(
                key: const Key('cancelButtonKey'),
                child: Text(
                  AppLocalizations.of(context)!.cancelButton,
                  style: (isDarkTheme)
                      ? kTextButtonStyleDarkMode
                      : kTextButtonStyleLightMode,
                ),
                onPressed: () {
                  // If onCancel exists, call it, otherwise use Navigator.pop
                  if (widget.onCancel != null) {
                    widget.onCancel!();
                  } else {
                    Navigator.of(context).pop();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _executeActionFunction() async {
    if (widget.actionFunctionArgs.isNotEmpty) {
      await Function.apply(widget.actionFunction, widget.actionFunctionArgs);
    } else {
      await widget.actionFunction();
    }
  }
}

/// This widget displays a dialog with the list of positionned
/// comment added to the current audio.
///
/// When a comment is clicked, this opens a dialog to edit the
/// comment.
///
/// Additionally, a button 'plus' is displayed to add a new
/// positionned comment.
class CommentListAddDialog extends StatefulWidget {
  final SettingsDataService settingsDataService;
  final Audio currentAudio;

  const CommentListAddDialog({
    super.key,
    required this.settingsDataService,
    required this.currentAudio,
  });

  @override
  State<CommentListAddDialog> createState() => _CommentListAddDialogState();

  /// Method to display the dialog without darkening the screen when minimized
  /// **ENHANCED**: Now supports auto-refresh when audio changes and callback when closed
  static void showCommentDialog({
    required BuildContext context,
    required SettingsDataService settingsDataservice,
    required Audio currentAudio,
    bool isCalledByAudioListItem = false,
    VoidCallback? onClosed, // **NEW**: Optional callback when dialog is closed
  }) {
    OverlayState? overlayState = Overlay.of(context);

    // Creating the overlay entry
    final overlayEntry = OverlayEntry(
      builder: (context) => Material(
        color: Colors.transparent,
        child: Stack(
          children: [
            // Gesture detector that ignores taps on the background
            // Now clicking outside will not close the dialog
            Positioned.fill(
              child: GestureDetector(
                // Absorb clicks without any action
                onTap: () {
                  // Do nothing when clicking outside
                },
                // Transparent color to capture events
                // without making the background visible
                child: Container(color: Colors.transparent),
              ),
            ),
            // **NEW**: Auto-refreshing dialog widget
            Center(
              child: Builder(builder: (context) {
                return AutoRefreshCommentDialog(
                  settingsDataService: settingsDataservice,
                  initialAudio: currentAudio,
                  isCalledByAudioListItem: isCalledByAudioListItem,
                );
              }),
            ),
          ],
        ),
      ),
    );

    // Register in our global manager with callback
    CommentDialogManager.setCurrentOverlay(overlayEntry, onClosed: onClosed);

    // Insert into the overlay
    overlayState.insert(overlayEntry);
  }
}

/// **NEW**: Simple state class for CommentListAddDialog that just delegates to the auto-refresh content
class _CommentListAddDialogState extends State<CommentListAddDialog> {
  @override
  Widget build(BuildContext context) {
    // This is just a simple wrapper that displays the current audio content
    // The actual auto-refresh logic is handled in AutoRefreshCommentDialog
    return _CommentListAddDialogContent(
      settingsDataService: widget.settingsDataService,
      currentAudio: widget.currentAudio,
    );
  }
}

/// **NEW**: Auto-refreshing wrapper for CommentListAddDialog
/// This widget listens for audio changes and automatically updates the dialog content
class AutoRefreshCommentDialog extends StatefulWidget {
  final SettingsDataService settingsDataService;
  final Audio initialAudio;
  final bool isCalledByAudioListItem;

  const AutoRefreshCommentDialog({
    super.key,
    required this.settingsDataService,
    required this.initialAudio,
    this.isCalledByAudioListItem = false,
  });

  @override
  State<AutoRefreshCommentDialog> createState() =>
      _AutoRefreshCommentDialogState();
}

class _AutoRefreshCommentDialogState extends State<AutoRefreshCommentDialog> {
  late Audio _currentAudio;
  StreamSubscription? _audioChangeSubscription;

  // **NEW**: Store provider references to avoid accessing them during disposal
  AudioPlayerVM? _audioPlayerVM;
  CommentVM? _commentVM;

  @override
  void initState() {
    super.initState();
    _currentAudio = widget.initialAudio;
    _setupAudioChangeListener();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // **NEW**: Store provider references safely during didChangeDependencies
    _audioPlayerVM = Provider.of<AudioPlayerVM>(context, listen: false);
    _commentVM = Provider.of<CommentVM>(context, listen: false);
  }

  /// **NEW**: Sets up listener for automatic audio changes
  void _setupAudioChangeListener() {
    // Use a post-frame callback to ensure providers are available
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final AudioPlayerVM audioPlayerVM = Provider.of<AudioPlayerVM>(
          context,
          listen: false,
        );
        audioPlayerVM.setCurrentAudio(audio: _currentAudio);
        final CommentVM commentVM = Provider.of<CommentVM>(
          context,
          listen: false,
        );

        // Store references for later cleanup
        _audioPlayerVM = audioPlayerVM;
        _commentVM = commentVM;

        // Listen for audio changes from AudioPlayerVM
        audioPlayerVM.currentAudioChangedNotifier.addListener(_onAudioChanged);

        // Also listen for refresh notifications from CommentVM
        commentVM.commentDialogRefreshNotifier.addListener(_onRefreshRequested);
      }
    });
  }

  void _onAudioChanged() {
    // **NEW**: Check if widget is still mounted and we have valid references
    if (!mounted || _audioPlayerVM == null) return;

    final Audio? newAudio = _audioPlayerVM!.currentAudioChangedNotifier.value;
    if (newAudio != null && newAudio != _currentAudio && mounted) {
      setState(() {
        _currentAudio = newAudio;
      });
    }
  }

  void _onRefreshRequested() {
    // **NEW**: Check if widget is still mounted and we have valid references
    if (!mounted || _commentVM == null) return;

    final Audio? newAudio = _commentVM!.commentDialogRefreshNotifier.value;
    if (newAudio != null && newAudio != _currentAudio && mounted) {
      setState(() {
        _currentAudio = newAudio;
      });
    }
  }

  @override
  void dispose() {
    // **NEW**: Use stored references instead of Provider.of() during disposal
    // Clean up listeners using stored references
    if (_audioPlayerVM != null) {
      _audioPlayerVM!.currentAudioChangedNotifier
          .removeListener(_onAudioChanged);
    }

    if (_commentVM != null) {
      _commentVM!.commentDialogRefreshNotifier
          .removeListener(_onRefreshRequested);
    }

    _audioChangeSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Build the actual dialog content with the current audio
    return _CommentListAddDialogContent(
      settingsDataService: widget.settingsDataService,
      currentAudio: _currentAudio,
      isCalledByAudioListItem: widget.isCalledByAudioListItem,
    );
  }
}

/// **NEW**: Extracted dialog content as a separate widget for better organization
class _CommentListAddDialogContent extends StatefulWidget {
  final SettingsDataService settingsDataService;
  final Audio currentAudio;

  // If true, avoids the presence of the minimize comment list add
  // dialog icon if the comment list add dialog is opened from the
  // audio list item 'Audio Comments' menu
  final bool isCalledByAudioListItem;

  const _CommentListAddDialogContent({
    required this.settingsDataService,
    required this.currentAudio,
    this.isCalledByAudioListItem = false,
  });

  @override
  State<_CommentListAddDialogContent> createState() =>
      _CommentListAddDialogContentState();
}

class _CommentListAddDialogContentState
    extends State<_CommentListAddDialogContent> with ScreenMixin {
  final FocusNode _focusNodeDialog = FocusNode();
  Comment? _playingComment;

  // Variables to manage the scrolling of the dialog
  final ScrollController _scrollController = ScrollController();
  int _audioCommentsLinesNumber = 0;

  bool _isMinimized = false;

  // Add a listener for position changes
  ValueNotifier<Duration>? _positionNotifier;

  final TextEditingController _playAllFromController = TextEditingController();
  final FocusNode _playAllFromFocusNode =
      FocusNode(); // dispose it in dispose()

  // "Play all" state
  bool _isPlayingAll = false;

  // Incremented each time a "play all" sequence starts or is stopped, so
  // that an older sequence still waiting in its loop stops by itself.
  int _playAllSessionId = 0;

  // Stored since the context can not be used in dispose()
  AudioPlayerVM? _audioPlayerVM;

  @override
  void initState() {
    super.initState();
    // Set up position monitoring when the widget is created
    _setupPositionMonitoring();

    // Selects the whole number each time the field gets the focus, so
    // that typing a new number replaces the existing one.
    _playAllFromFocusNode.addListener(_selectAllPlayAllFromText);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _playAllFromFocusNode.requestFocus();
      }
    });
  }

  /// Stops the current "play all" sequence, if any.
  void _stopPlayAll() {
    _isPlayingAll = false;
    _playAllSessionId++;
    _audioPlayerVM?.endCommentSequence();
  }

  void _selectAllPlayAllFromText() {
    if (_playAllFromFocusNode.hasFocus) {
      _playAllFromController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _playAllFromController.text.length,
      );
    }
  }

  @override
  void didUpdateWidget(_CommentListAddDialogContent oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.currentAudio != widget.currentAudio) {
      _stopPlayAll(); // the running sequence belongs to the old audio
      _playingComment = null;

      // Emptying the field causes build() to reload the "play all from"
      // number saved for the new audio.
      _playAllFromController.clear();

      // Avoids registering the listener twice
      _positionNotifier?.removeListener(_checkCommentEndPosition);
      _setupPositionMonitoring();
    }
  }

  void _setupPositionMonitoring() {
    final audioPlayerVM = Provider.of<AudioPlayerVM>(context, listen: false);
    _audioPlayerVM = audioPlayerVM;

    // Store a reference to the position notifier
    _positionNotifier = audioPlayerVM.currentAudioPositionNotifier;

    // Add a listener that will be called whenever the position changes
    _positionNotifier?.addListener(_checkCommentEndPosition);
  }

  void _checkCommentEndPosition() {
    // Skip if no comment is playing
    if (_playingComment == null) return;

    final audioPlayerVMlistenFalse =
        Provider.of<AudioPlayerVM>(context, listen: false);
    final currentAudio = widget.currentAudio;
    final currentAudioPosition = _positionNotifier?.value;

    // Only proceed if we have valid position data
    if (currentAudioPosition == null) return;

    // This is the same code from your ValueListenableBuilder
    // When the current comment end position is reached, schedule a pause
    if (_playingComment != null &&
        audioPlayerVMlistenFalse.isPlaying &&
        (currentAudioPosition >=
                Duration(
                  milliseconds:
                      _playingComment!.commentEndPositionInTenthOfSeconds * 100,
                ) ||
            // The 'or' test below is necessary to enable
            // the pause of a comment whose end position
            // is the same as the audio end position. For
            // a reason I don't know, without this
            // condition, playing such a comment on the
            // Android smartphone does not call the
            // audioPlayerVMlistenFalse.pause() method!
            currentAudioPosition >=
                currentAudio.audioDuration -
                    const Duration(milliseconds: 1400))) {
      // Must not be called in addPostFrameCallback(): on Android, no
      // frame is drawn when the screen is turned off, so the callback
      // would not be executed and the comment would not be stopped.
      unawaited(audioPlayerVMlistenFalse.pause(
        resetCommentEndPositionInTenthOfSeconds:
            false, // if the comment end position equals the audio
        //            duration, the next audio does not start playing.
      ));
    }
  }

  @override
  void dispose() {
    // Remove the listener when the widget is disposed
    if (_positionNotifier != null) {
      _positionNotifier!.removeListener(_checkCommentEndPosition);
      _positionNotifier = null;
    }

    _focusNodeDialog.dispose();
    _scrollController.dispose();
    _playAllFromController.dispose();
    _playAllFromFocusNode.removeListener(_selectAllPlayAllFromText);
    _playAllFromFocusNode.dispose();

    _stopPlayAll(); // stop any ongoing "play all" sequence when disposing
    //                 the dialog

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeProviderVM themeProviderVM =
        Provider.of<ThemeProviderVM>(context);
    final AudioPlayerVM audioPlayerVMlistenFalse = Provider.of<AudioPlayerVM>(
      context,
      listen: false,
    );
    final CommentVM commentVMlistenTrue = Provider.of<CommentVM>(
      context,
      listen: true,
    );
    final PictureVM pictureVMlistenFalse = Provider.of<PictureVM>(
      context,
      listen: false,
    );
    final bool isDarkTheme = themeProviderVM.currentTheme == AppTheme.dark;
    final Audio currentAudio = widget.currentAudio;

    if (_playAllFromController.text.isEmpty) {
      _playAllFromController.text = String.fromCharCodes(
        commentVMlistenTrue
                .loadPlayAllFromNumber(commentedAudio: currentAudio)
                ?.playAllFromNumber
                .toString()
                .codeUnits ??
            '1'.codeUnits,
      );
    }

    if (_isMinimized) {
      return Stack(
        children: [
          Positioned.fill(
            child: Container(color: Colors.transparent),
          ),
          Align(
            alignment: Alignment.bottomLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 40, bottom: 275),
              child: FloatingActionButton(
                key: const Key('maximizeCommentListAddDialogKey'),
                mini: true,
                backgroundColor:
                    Theme.of(context).primaryColor.withOpacity(0.01),
                child: const Icon(Icons.expand_less, color: Colors.white),
                onPressed: () {
                  setState(() {
                    _isMinimized = false;
                  });
                },
              ),
            ),
          ),
        ],
      );
    }

    final List<Comment> loadedAudioComments =
        commentVMlistenTrue.loadAudioComments(
      audio: currentAudio,
    );

    return KeyboardListener(
      // Using FocusNode to enable clicking on Enter to close
      // the dialog
      focusNode: _focusNodeDialog,
      onKeyEvent: (event) async {
        if (event is KeyDownEvent &&
            !_playAllFromFocusNode.hasFocus &&
            (event.logicalKey == LogicalKeyboardKey.enter ||
                event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
          await _whenClosingStopAudioIfPlaying(
            audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
            commentVMlistenTrue: commentVMlistenTrue,
            currentAudio: currentAudio,
          );

          if (CommentDialogManager.hasActiveOverlay) {
            CommentDialogManager.closeCurrentOverlay();
          } else {
            Navigator.of(context).pop();
          }
        }
      },
      child: AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // The FittedBox will scale the text to fit the available space
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  AppLocalizations.of(context)!.commentsDialogTitle,
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center, // Centered multi lines text
                  maxLines: 2,
                ),
              ),
            ),
            const SizedBox(width: 10),
            (pictureVMlistenFalse.getLastAddedAudioPictureFile(
                          audio: currentAudio,
                        ) !=
                        null &&
                    CommentDialogManager.hasActiveOverlay &&
                    !widget.isCalledByAudioListItem)
                // Showing the minimize icon happens only if the comment list
                // add dialog was opened in the audio player view by the
                // CommentDialogManager.
                ? IconButton(
                    key: const Key('minimizeCommentListAddDialogKey'),
                    icon: const Icon(
                      Icons.expand_more,
                      size: 30,
                    ),
                    onPressed: () {
                      setState(() {
                        _isMinimized = true;
                      });
                    },
                  )
                : const SizedBox(width: 0),
            Tooltip(
              message:
                  AppLocalizations.of(context)!.addPositionedCommentTooltip,
              child: IconButton(
                // add comment icon button
                key: const Key('addPositionedCommentIconButtonKey'),
                style: ButtonStyle(
                  // Highlight button when pressed
                  padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
                    const EdgeInsets.symmetric(
                        horizontal: kSmallButtonInsidePadding, vertical: 0),
                  ),
                  overlayColor: iconButtonTapModification, // Tap feedback color
                ),
                icon: IconTheme(
                  data: (isDarkTheme
                          ? ScreenMixin.themeDataDark
                          : ScreenMixin.themeDataLight)
                      .iconTheme,
                  child: const Icon(
                    Icons.add_circle_outline,
                    size: 40.0,
                  ),
                ),
                onPressed: () {
                  _closeDialogAndOpenCommentAddEditDialog(
                    context: context,
                    currentAudio: currentAudio,
                  );
                },
              ),
            ),
          ],
        ),
        actionsPadding: kDialogActionsPadding,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // "Play all from" row: kept outside the scroll view so that it
            // stays visible when the comments list is scrolled.
            ValueListenableBuilder<bool>(
              valueListenable:
                  audioPlayerVMlistenFalse.currentAudioPlayPauseNotifier,
              builder: (context, isPaused, child) {
                return (loadedAudioComments.length > 1) // if no comments or
                    //      only one comment, don't show the "Play all from" row
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                AppLocalizations.of(context)!.commentsPlayAll,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          SizedBox(
                            width: 45,
                            child: TextField(
                              key: const Key('commentsPlayAllFromTextField'),
                              controller: _playAllFromController,
                              style: kDialogTextFieldBoldStyle,
                              textAlign: TextAlign.center,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              decoration: getDialogTextFieldInputDecoration(),
                              focusNode: _playAllFromFocusNode,
                              onTapOutside: (_) =>
                                  _focusNodeDialog.requestFocus(),
                              onSubmitted: (value) {
                                // TODO: lancer la lecture de tous les commentaires
                                _focusNodeDialog
                                    .requestFocus(); // tapping a second time on
                                //                      Enter closes the dialog
                              },
                            ),
                          ),
                          IconButton(
                            key: const Key('play_all_play_pause_button_key'),
                            iconSize: 45,
                            onPressed: () async {
                              if (_isPlayingAll ||
                                  audioPlayerVMlistenFalse.isPlaying) {
                                // Pause button: stops the "play all" sequence (if any) and the
                                // audio, whether it was started by "play all" or by a single
                                // comment play button.
                                _stopPlayAll();

                                if (audioPlayerVMlistenFalse.isPlaying) {
                                  await audioPlayerVMlistenFalse.pause();
                                }

                                return;
                              }

                              if (loadedAudioComments.isEmpty) {
                                return; // no comment to play
                              }

                              final int startIndex = _getPlayAllFromIndex(
                                commentsNumber: loadedAudioComments.length,
                              );

                              await _playAllCommentsFromCommentPosition(
                                audioPlayerVMlistenFalse:
                                    audioPlayerVMlistenFalse,
                                currentAudio: currentAudio,
                                loadedAudioComments: loadedAudioComments,
                                startIndex: startIndex,
                              );
                            },
                            style: ButtonStyle(
                              fixedSize: WidgetStateProperty.all<Size>(
                                const Size.square(kPlayAllRowButtonSize),
                              ),
                              padding:
                                  WidgetStateProperty.all<EdgeInsetsGeometry>(
                                const EdgeInsets.symmetric(
                                    horizontal: kSmallButtonInsidePadding,
                                    vertical: 0),
                              ),
                              overlayColor: iconButtonTapModification,
                            ),
                            icon:
                                Icon(isPaused ? Icons.pause : Icons.play_arrow),
                          ),
                          Tooltip(
                            message: AppLocalizations.of(context)!
                                .savePlayAllFromNumberTooltip,
                            child: IconButton(
                              key: const Key('save_button_key'),
                              iconSize: 27,
                              onPressed: () async {
                                final int enteredNumberToSave = int.tryParse(
                                        _playAllFromController.text.trim()) ??
                                    1;

                                commentVMlistenTrue.savePlayAllFromNumber(
                                  playAllFromNumber: enteredNumberToSave,
                                  commentedAudio: currentAudio,
                                );
                              },
                              style: ButtonStyle(
                                fixedSize: WidgetStateProperty.all<Size>(
                                  const Size.square(kPlayAllRowButtonSize),
                                ),
                                padding:
                                    WidgetStateProperty.all<EdgeInsetsGeometry>(
                                  const EdgeInsets.symmetric(
                                      horizontal: kSmallButtonInsidePadding,
                                      vertical: 0),
                                ),
                                overlayColor: iconButtonTapModification,
                              ),
                              icon: const Icon(Icons.save),
                            ),
                          ),
                        ],
                      )
                    : // empty
                    Container();
              },
            ),
            // Only the comments list is scrollable.
            Flexible(
              child: SingleChildScrollView(
                controller: _scrollController,
                child: ListBody(
                  key: const Key('audioCommentsListKey'),
                  children: _buildAudioCommentsLst(
                    themeProviderVM: themeProviderVM,
                    audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
                    commentVMlistenTrue: commentVMlistenTrue,
                    commentsLst: loadedAudioComments,
                    currentAudio: currentAudio,
                    isDarkTheme: isDarkTheme,
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              (loadedAudioComments.isNotEmpty)
                  ? TextButton(
                      key: const Key('extractCommentsToMp3TextButton'),
                      child: Tooltip(
                        message: AppLocalizations.of(context)!
                            .extractCommentsToMp3TextButtonTooltip,
                        child: Text(
                          AppLocalizations.of(context)!
                              .extractCommentsToMp3TextButton,
                          style: (isDarkTheme)
                              ? kTextButtonStyleDarkMode
                              : kTextButtonStyleLightMode,
                        ),
                      ),
                      onPressed: () async {
                        showDialog<void>(
                          context: context,
                          barrierDismissible:
                              false, // This line prevents the dialog from
                          // closing when tapping outside the dialog
                          builder: (BuildContext context) {
                            return AudioExtractorScreen(
                              settingsDataService: widget.settingsDataService,
                              currentAudio: currentAudio,
                              commentVMlistenTrue: commentVMlistenTrue,
                            );
                          },
                        );

                        if (CommentDialogManager.hasActiveOverlay) {
                          // Close the dialog if an overlay is active
                          CommentDialogManager.closeCurrentOverlay();
                        } else {
                          // Otherwise, close the normal dialog
                          Navigator.of(context).pop();
                        }
                      },
                    )
                  : const SizedBox(width: 0),
              TextButton(
                key: const Key('closeDialogTextButton'),
                child: Text(
                  AppLocalizations.of(context)!.closeTextButton,
                  style: (isDarkTheme)
                      ? kTextButtonStyleDarkMode
                      : kTextButtonStyleLightMode,
                ),
                onPressed: () async {
                  await _whenClosingStopAudioIfPlaying(
                    audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
                    commentVMlistenTrue: commentVMlistenTrue,
                    currentAudio: currentAudio,
                  );

                  if (CommentDialogManager.hasActiveOverlay) {
                    // Close the dialog if an overlay is active
                    CommentDialogManager.closeCurrentOverlay();
                  } else {
                    // Otherwise, close the normal dialog
                    Navigator.of(context).pop();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Returns the 0-based index of the comment from which "Play all"
  /// must start, based on the 1-based number entered in the
  /// commentsPlayAllFromTextField. The value is clamped to the
  /// available comments.
  int _getPlayAllFromIndex({
    required int commentsNumber,
  }) {
    final int enteredNumber =
        int.tryParse(_playAllFromController.text.trim()) ?? 1;
    final int commentIndex = (enteredNumber - 1).clamp(0, commentsNumber - 1);

    // Useful if the entered number was out of bounds, it ensures
    // the text field displays a valid comment number.
    _playAllFromController.text = (commentIndex + 1).toString();

    return commentIndex;
  }

  /// Method called when clicking on dialog close button or on enter (on Windows).
  Future<void> _whenClosingStopAudioIfPlaying({
    required AudioPlayerVM audioPlayerVMlistenFalse,
    required CommentVM commentVMlistenTrue,
    required Audio currentAudio,
  }) async {
    _stopPlayAll(); // stop any ongoing "play all" sequence when closing
    //                 the dialog

    // Calling setCurrentAudio() when closing the comment
    // list dialog is necessary, otherwise, on Android,
    // clicking on position buttons or audio slider will
    // not work after a comment was played.

    // Since playing a comment changes the audio player
    // position, avoiding to clear the undo/redo lists
    // enables the user to undo the audio position change.
    //
    // Checking if _playingComment is not null avoids to
    // stop playing the audio in case the user opened the
    // comment list dialog and then closed it without having
    // played a comment.
    if (_playingComment != null && audioPlayerVMlistenFalse.isPlaying) {
      await audioPlayerVMlistenFalse.pause();
    }

    await audioPlayerVMlistenFalse.setCurrentAudio(
      audio: currentAudio,
    );

    // Useful in order to redisplay the second line play/pause
    // icon in the audio player view containing a picture when
    // the comment list dialog is closed.
    commentVMlistenTrue.wasCommentDialogOpened = false;
  }

  List<Widget> _buildAudioCommentsLst({
    required ThemeProviderVM themeProviderVM,
    required AudioPlayerVM audioPlayerVMlistenFalse,
    required CommentVM commentVMlistenTrue,
    required List<Comment> commentsLst,
    required Audio currentAudio,
    required bool isDarkTheme,
  }) {
    const TextStyle commentTitleTextStyle = TextStyle(
      fontSize: kAudioTitleFontSize,
      fontWeight: FontWeight.bold,
    );

    const TextStyle commentContentTextStyle = TextStyle(
      fontSize: kAudioTitleFontSize,
    );

    // List of widgets corresponding to the audio comments
    List<Widget> widgetsLst = [];
    int commentNumber = 1;
    int commentsNumber = commentsLst.length;

    for (Comment comment in commentsLst) {
      // Adding the calculated lines number occupied by the comment
      // title
      _audioCommentsLinesNumber +=
          (1 + // 2 dates + position line after the comment title
              computeTextLineNumber(
                context: context,
                textStyle: commentTitleTextStyle,
                text: comment.title,
              ));

      // Adding the calculated lines number occupied by the comment
      // content
      _audioCommentsLinesNumber += computeTextLineNumber(
        context: context,
        textStyle: commentContentTextStyle,
        text: comment.content,
      );

      widgetsLst.add(
        GestureDetector(
          // This GestureDetector allows to click anywhere on the comment
          // item to edit the comment, not just on the title
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: _buildCommentTitlePlusIconsAndCommentDatesAndPosition(
                  themeProviderVM: themeProviderVM,
                  audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
                  dateFormatVMlistenFalse: Provider.of<DateFormatVM>(
                    context,
                    listen: false,
                  ),
                  commentVMlistenTrue: commentVMlistenTrue,
                  currentAudio: currentAudio,
                  comment: comment,
                  commentTitleTextStyle: commentTitleTextStyle,
                  isDarkTheme: isDarkTheme,
                  commentNumber: commentNumber,
                  commentsNumber: commentsNumber,
                ),
              ),
              if (comment.content.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  // comment content Text
                  child: Text(
                    key: const Key('commentTextKey'),
                    comment.content,
                  ),
                ),
            ],
          ),
          onTap: () async {
            if (audioPlayerVMlistenFalse.isPlaying &&
                _playingComment != comment) {
              // if the user clicks on a comment title while another
              // comment is playing, the playing comment is paused.
              // Otherwise, the edited comment keeps playing.
              await audioPlayerVMlistenFalse.pause();
            }

            _closeDialogAndOpenCommentAddEditDialog(
              context: context,
              currentAudio: currentAudio,
              comment: comment,
            );
          },
        ),
      );

      commentNumber++;
    }

    _scrollToCurrentAudioItem();

    return widgetsLst;
  }

  Widget _buildCommentTitlePlusIconsAndCommentDatesAndPosition({
    required ThemeProviderVM themeProviderVM,
    required AudioPlayerVM audioPlayerVMlistenFalse,
    required DateFormatVM dateFormatVMlistenFalse,
    required CommentVM commentVMlistenTrue,
    required Audio currentAudio,
    required Comment comment,
    required TextStyle commentTitleTextStyle,
    required bool isDarkTheme,
    required int commentNumber,
    required int
        commentsNumber, // Total number of comments for the current audio
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: SizedBox(
                // comment title Text
                child: Text(
                  key: const Key('commentTitleKey'),
                  (commentsNumber > 1)
                      ? "$commentNumber ${comment.title}"
                      : comment.title, // if only 1 comment exist, no number
                  //                  is added to its title
                  style: commentTitleTextStyle,
                ),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: kSmallestButtonWidth,
                  child: IconButton(
                    // Play/Pause icon button
                    key: const Key('playPauseIconButton'),
                    onPressed: () async {
                      _stopPlayAll(); // a single comment play/pause ends "play all"

                      // this logic enables that when we
                      // click on the play button of a comment,
                      // if an other comment is playing, it is
                      // paused
                      if (_playingComment != null &&
                          _playingComment == comment &&
                          audioPlayerVMlistenFalse.isPlaying) {
                        // clicked on currently playing comment pause button
                        await audioPlayerVMlistenFalse.pause();
                      } else {
                        // clicked on other comment play button: the played comment
                        // number is displayed in the "Play all from" field
                        _playAllFromController.text = commentNumber.toString();

                        await _playFromCommentPosition(
                          audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
                          currentAudio: currentAudio,
                          comment: comment,
                        );
                      }
                    },
                    style: ButtonStyle(
                      // Highlight button when pressed
                      padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
                        const EdgeInsets.symmetric(
                            horizontal: kSmallButtonInsidePadding, vertical: 0),
                      ),
                      overlayColor:
                          iconButtonTapModification, // Tap feedback color
                    ),
                    // Use a simpler ValueListenableBuilder just for the icon state
                    icon: ValueListenableBuilder<Duration>(
                      valueListenable:
                          audioPlayerVMlistenFalse.currentAudioPositionNotifier,
                      builder: (context, currentAudioPosition, child) {
                        if (_playingComment != null &&
                            _playingComment == comment &&
                            audioPlayerVMlistenFalse.currentAudio!
                                .isPlayingOrPausedWithPositionBetweenAudioStartAndEnd &&
                            (currentAudioPosition >=
                                    Duration(
                                        milliseconds: comment
                                                .commentEndPositionInTenthOfSeconds *
                                            100) ||
                                // This 'or' addition is necessary to enable
                                // replaying a comment whose end position
                                // is the same as the audio end position. For
                                // a reason I don't know, without this
                                // condition, re-playing such a comment on the
                                // Android smartphone does not work !
                                currentAudioPosition >=
                                    currentAudio.audioDuration -
                                        const Duration(milliseconds: 1400))) {
                          // You can not await here, but you can trigger an
                          // action which will not block the widget tree
                          // rendering.
                          WidgetsBinding.instance
                              .addPostFrameCallback((_) async {
                            await audioPlayerVMlistenFalse.pause(
                              resetCommentEndPositionInTenthOfSeconds:
                                  false, // if the comment end position whose end position
                              //            equals the audio duration is reached, the
                              //            next audio does not start playing.
                            );
                          });
                        }

                        // This logic avoids that when the user clicks on
                        // the play button of a comment, the play button
                        // of the other comment is updated to 'pause'.
                        return ValueListenableBuilder<bool>(
                          valueListenable: audioPlayerVMlistenFalse
                              .currentAudioPlayPauseNotifier,
                          builder: (context, isPlaying, child) {
                            return IconTheme(
                              data: (isDarkTheme
                                      ? ScreenMixin.themeDataDark
                                      : ScreenMixin.themeDataLight)
                                  .iconTheme,
                              child: Icon(
                                // Display pause if this comment is playing and the audio is playing;
                                // otherwise, display the play_arrow icon.
                                (_playingComment != null &&
                                        _playingComment == comment &&
                                        isPlaying)
                                    ? Icons.pause
                                    : Icons.play_arrow,
                              ),
                            );
                          },
                        );
                      },
                    ),
                    iconSize: kSmallestButtonWidth,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(), // Ensure the button
                    //                                      takes minimal space
                  ),
                ),
                SizedBox(
                  width: kSmallestButtonWidth,
                  child: IconButton(
                    // delete comment icon button
                    key: const Key('deleteCommentIconButton'),
                    onPressed: () async {
                      await _confirmDeleteComment(
                        audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
                        commentVMlistenTrue: commentVMlistenTrue,
                        currentAudio: currentAudio,
                        comment: comment,
                      );
                    },
                    style: ButtonStyle(
                      // Highlight button when pressed
                      padding: WidgetStateProperty.all<EdgeInsetsGeometry>(
                        const EdgeInsets.symmetric(
                            horizontal: kSmallButtonInsidePadding, vertical: 0),
                      ),
                      overlayColor:
                          iconButtonTapModification, // Tap feedback color
                    ),
                    icon: IconTheme(
                      // IconTheme usage is required otherwise when
                      // the CommentListAddDialog is opened from the
                      // AudioPlayerScreen left appbar menu, the icon
                      // color is not the one defined in the theme and
                      // so is different from the icon color set when
                      // opening the CommentListAddDialog from the
                      // AudioPlayerScreen inkwell button or the playlist
                      // Audio Comments menu item.
                      data: (isDarkTheme
                              ? ScreenMixin.themeDataDark
                              : ScreenMixin.themeDataLight)
                          .iconTheme,
                      child: const Icon(
                        Icons.clear,
                      ),
                    ),
                    iconSize: kSmallestButtonWidth - 5,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(), // Ensure the button
                    //                                      takes minimal space
                  ),
                ),
              ],
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Tooltip(
                  message: AppLocalizations.of(context)!
                      .commentCreationDateTooltip(dateFormatVMlistenFalse
                          .formatDateTime(comment.creationDateTime)),
                  child: Text(
                    // comment creation date Text. This date is
                    // displayed with 2 chars for the year in order
                    // reduce the used space. This is useful on a
                    // smartphone screen where space is limited.
                    key: const Key('creation_date_key'),
                    style: const TextStyle(fontSize: 13),
                    dateFormatVMlistenFalse
                        .formatDateYy(comment.creationDateTime),
                  ),
                ),
                const SizedBox(
                  width: 5,
                ),
                (comment.lastUpdateDateTime != comment.creationDateTime)
                    ? Tooltip(
                        message: AppLocalizations.of(context)!
                            .commentUpdateDateTooltip(dateFormatVMlistenFalse
                                .formatDateTime(comment.lastUpdateDateTime)),
                        child: Text(
                          // comment update date Text. This date is
                          // displayed with 2 chars for the year in order
                          // reduce the used space. This is useful on a
                          // smartphone screen where space is limited.
                          key: const Key('last_update_date_key'),
                          style: const TextStyle(fontSize: 13),
                          dateFormatVMlistenFalse
                              .formatDateYy(comment.lastUpdateDateTime),
                        ),
                      )
                    : Container(),
              ],
            ),
            SizedBox(
              width: 10,
            ),
            Row(
              children: [
                Tooltip(
                  message:
                      AppLocalizations.of(context)!.commentStartPositionTooltip,
                  child: Text(
                    // comment start position Text — adapted to current play speed
                    key: const Key('commentStartPositionKey'),
                    style: const TextStyle(fontSize: 13),
                    Duration(
                      milliseconds:
                          (comment.commentStartPositionInTenthOfSeconds *
                                  100.0 *
                                  comment.playSpeed /
                                  currentAudio.audioPlaySpeed)
                              .round(),
                    ).HHmmssZeroHH(),
                  ),
                ),
                const SizedBox(width: 5),
                Tooltip(
                  message:
                      AppLocalizations.of(context)!.commentEndPositionTooltip,
                  child: Text(
                    // comment end position Text — adapted to current play speed
                    key: const Key('commentEndPositionKey'),
                    style: const TextStyle(fontSize: 13),
                    Duration(
                      milliseconds:
                          (comment.commentEndPositionInTenthOfSeconds *
                                  100.0 *
                                  comment.playSpeed /
                                  currentAudio.audioPlaySpeed)
                              .round(),
                    ).HHmmssZeroHH(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// In order to avoid keyboard opening and closing continuously after
  /// opening the CommentAddEditDialog, the current dialog must be
  /// closed before opening the CommentAddEditDialog.
  void _closeDialogAndOpenCommentAddEditDialog({
    required BuildContext context,
    required Audio currentAudio,
    Comment? comment,
  }) {
    if (CommentDialogManager.hasActiveOverlay) {
      // Fermer le dialogue si un overlay est actif
      CommentDialogManager.closeCurrentOverlay();
    } else {
      // Sinon, fermer le dialogue normal
      Navigator.of(context).pop();
    }

    showDialog<void>(
      context: context,
      barrierDismissible:
          false, // This line prevents the dialog from closing when
      //            tapping outside the dialog.

      // Instanciating CommentAddEditDialog without passing a comment
      // opens it in 'add' mode
      builder: (context) => CommentAddEditDialog(
        settingsDataService: widget.settingsDataService,
        callerDialog: CallerDialog.commentListAddDialog,
        commentableAudio: currentAudio,
        comment: comment,
      ),
    );
  }

  Future<void> _confirmDeleteComment({
    required AudioPlayerVM audioPlayerVMlistenFalse,
    required CommentVM commentVMlistenTrue,
    required Audio currentAudio,
    required Comment comment,
  }) async {
    // Use overlay to display confirmation dialog
    OverlayState? overlayState = Overlay.of(context);
    OverlayEntry? confirmOverlayEntry;

    // Completer to wait for user response
    Completer<bool> confirmCompleter = Completer<bool>();

    confirmOverlayEntry = OverlayEntry(
      builder: (context) => Material(
        color: Colors.black54, // Darkens the background
        child: Center(
          child: CommentDeleteConfirmActionDialog(
            actionFunction: (id, audio) async {
              // Delete the comment
              commentVMlistenTrue.deleteCommentFunction(id, audio);

              // Close the confirmation dialog
              confirmOverlayEntry?.remove();

              // Complete with true (action confirmed)
              confirmCompleter.complete(true);
            },
            actionFunctionArgs: [
              comment.id,
              currentAudio,
            ],
            dialogTitle:
                AppLocalizations.of(context)!.deleteCommentConfirmTitle,
            dialogContent: AppLocalizations.of(context)!
                .deleteCommentConfirnBody(comment.title),
            onCancel: () {
              // Close the confirmation dialog
              confirmOverlayEntry?.remove();

              // Complete with false (action canceled)
              confirmCompleter.complete(false);
            },
          ),
        ),
      ),
    );

    // Insert the confirmation dialog into the overlay
    overlayState.insert(confirmOverlayEntry);

    // Wait for user response
    bool confirmed = await confirmCompleter.future;

    // If the action is confirmed, pause playback
    if (confirmed && audioPlayerVMlistenFalse.isPlaying) {
      await audioPlayerVMlistenFalse.pause();
    }
  }

  Future<void> _playFromCommentPosition({
    required AudioPlayerVM audioPlayerVMlistenFalse,
    required Audio currentAudio,
    required Comment comment,
  }) async {
    _playingComment = comment;

    await audioPlayerVMlistenFalse.modifyAudioPlayerPosition(
      durationPosition: Duration(
          milliseconds: comment.commentStartPositionInTenthOfSeconds * 100),
      isUndoCommandToAdd: true,
    );

    if (audioPlayerVMlistenFalse.currentAudio != currentAudio) {
      // Adding the test fixes the problem of playing audio comments
      // from the comment list add dialog.
      await audioPlayerVMlistenFalse.setCurrentAudio(
        audio: currentAudio,
      );
    }

    await audioPlayerVMlistenFalse.playCurrentAudio(
      rewindAudioPositionBasedOnPauseDuration: false,
      // Raw audio position: the play speed is taken into account
      // in AudioPlayerVM._startCommentEndTimer().
      commentEndPositionInTenthOfSeconds:
          comment.commentEndPositionInTenthOfSeconds,
    );
  }

  Future<void> _playAllCommentsFromCommentPosition({
    required AudioPlayerVM audioPlayerVMlistenFalse,
    required Audio currentAudio,
    required List<Comment> loadedAudioComments,
    required int startIndex,
  }) async {
    final int sessionId = ++_playAllSessionId;
    _isPlayingAll = true;
    audioPlayerVMlistenFalse.startCommentSequence();

    for (int i = startIndex; i < loadedAudioComments.length; i++) {
      if (!mounted || !_isPlayingAll || sessionId != _playAllSessionId) {
        return; // stopped by the user or replaced by a new sequence
      }

      // Shows which comment is currently played
      _playAllFromController.text = (i + 1).toString();

      await _playFromCommentPosition(
        audioPlayerVMlistenFalse: audioPlayerVMlistenFalse,
        currentAudio: currentAudio,
        comment: loadedAudioComments[i],
      );

      // Wait until the comment end is reached (the audio is paused by
      // _checkCommentEndPosition) or until the user pauses the audio.
      await _waitUntilAudioIsPaused(audioPlayerVMlistenFalse);

      // Wait a short duration before playing the next comment to avoid
      // abrupt transitions.
      await Future.delayed(const Duration(milliseconds: 1500));
    }

    if (sessionId == _playAllSessionId) {
      _isPlayingAll = false;
      audioPlayerVMlistenFalse.endCommentSequence();
    }
  }

  /// Returns a Future which completes when the audio is no longer playing.
  Future<void> _waitUntilAudioIsPaused(AudioPlayerVM audioPlayerVM) {
    if (!audioPlayerVM.isPlaying) {
      return Future.value();
    }

    final Completer<void> completer = Completer<void>();
    final ValueNotifier<bool> notifier =
        audioPlayerVM.currentAudioPlayPauseNotifier;

    void listener() {
      if (!audioPlayerVM.isPlaying && !completer.isCompleted) {
        notifier.removeListener(listener);
        completer.complete();
      }
    }

    notifier.addListener(listener);

    return completer.future;
  }

  void _scrollToCurrentAudioItem() {
    double offset = _audioCommentsLinesNumber * 135.0;

    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0.0);
      _scrollController.animateTo(
        offset,
        duration: kScrollDuration,
        curve: Curves.easeInOut,
      );
    } else {
      // The scroll controller isn't attached to any scroll views.
      // Schedule a callback to try again after the next frame.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _scrollToCurrentAudioItem());
    }
  }
}
