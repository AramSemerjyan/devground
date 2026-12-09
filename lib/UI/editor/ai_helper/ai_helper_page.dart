import 'package:dartpad_lite/UI/editor/ai_helper/ai_state.dart';
import 'package:dartpad_lite/UI/editor/ai_helper/ui/bubble/ai_chat_bubble.dart';
import 'package:dartpad_lite/UI/editor/ai_helper/ui/bubble/user_chat_bubble.dart';
import 'package:dartpad_lite/UI/editor/ai_helper/ui/think_animation_view.dart';
import 'package:dartpad_lite/UI/editor/editor/language_editor/language_editor_controller.dart';
import 'package:dartpad_lite/core/services/event_service/event_service.dart';
import 'package:dartpad_lite/core/services/save_file/file_service.dart';
import 'package:dartpad_lite/utils/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../command_palette/command_palette.dart';
import 'ai_helper_vm.dart';

class AiHelperPage extends StatefulWidget {
  final LanguageEditorControllerInterface editorController;
  final FileServiceInterface fileService;

  const AiHelperPage({
    super.key,
    required this.editorController,
    required this.fileService,
  });

  @override
  State<AiHelperPage> createState() => _AiHelperPageState();
}

class _AiHelperPageState extends State<AiHelperPage> {
  late final AIHelperVMInterface _vm = AIHelperVM(
    widget.editorController,
    widget.fileService,
  );

  final TextEditingController _controller = TextEditingController();
  late final _fieldFocus = FocusNode(
    onKeyEvent: (FocusNode node, KeyEvent evt) {
      if (!HardwareKeyboard.instance.isShiftPressed &&
          evt.logicalKey == LogicalKeyboardKey.enter) {
        if (evt is KeyDownEvent) {
          _sendMessage();
        }
        return KeyEventResult.handled;
      } else {
        return KeyEventResult.ignored;
      }
    },
  );

  @override
  void initState() {
    super.initState();

    _fieldFocus.addListener(_onChange);
  }

  @override
  void dispose() {
    _fieldFocus.removeListener(_onChange);
    _fieldFocus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onChange() {
    if (_fieldFocus.hasFocus) {
      EventService.emit(type: EventType.dropEditorFocus);
    }
  }

  void _sendMessage() async {
    _vm.generate(text: _controller.text.trim());
    _controller.clear();
  }

  void _fullResponseSave(AIMessage message) async {
    final name = await CommandPalette.showRename(context);

    _vm.fullFileSave(message: message, name: name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Pair programming',
          style: TextStyle(color: AppColor.mainGreyLighter),
        ),
        backgroundColor: AppColor.mainGrey,
        toolbarHeight: 40,
      ),
      backgroundColor: AppColor.mainGreyDark,
      body: Column(
        children: [
          Expanded(
            child: ValueListenableBuilder(
              valueListenable: _vm.onMessagesUpdate,
              builder: (_, messages, __) {
                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (c, index) {
                    final msg = messages.toList()[index];

                    return Column(
                      key: ValueKey(msg.id),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UseChatBubble(text: msg.userMessage.text),
                        if (msg.response != null)
                          AiChatBubble(
                            message: msg.response!,
                            providerInfo: _vm.providerInfo,
                            onCodeReplace: (code) =>
                                _vm.moveToEditor(code: code),
                            onFullResponseSave: (message) {
                              _fullResponseSave(msg);
                            },
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _vm.aiState,
            builder: (_, state, __) {
              if (state == AIState.idle || state == AIState.done) {
                return SizedBox();
              }

              switch (state) {
                case AIState.thinking:
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: const Row(
                      spacing: 5,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.account_tree_outlined,
                          size: 14,
                          color: Colors.white54,
                        ),
                        ThinkingText(
                          text: 'Thinking',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColor.mainGreyLighter,
                          ),
                        ),
                      ],
                    ),
                  );
                case AIState.generating:
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: const Row(
                      spacing: 5,
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.generating_tokens_outlined,
                          size: 14,
                          color: Colors.white54,
                        ),
                        ThinkingText(
                          text: 'Generating',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColor.mainGreyLighter,
                          ),
                        ),
                      ],
                    ),
                  );
                default:
                  return const SizedBox();
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: AppColor.mainGreyLighter.withValues(alpha: 0.35),
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 3,
                    focusNode: _fieldFocus,
                    onTapOutside: (_) => _fieldFocus.unfocus(),
                    style: TextStyle(color: AppColor.mainGreyLighter),
                    onSubmitted: (_) => _sendMessage(),
                    decoration: const InputDecoration(
                      hintText: 'Type your message...',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 2, 6, 6),
                    child: Row(
                      children: [
                        Text(
                          'Model: ${_vm.providerInfo.name}',
                          style: TextStyle(
                            color: AppColor.mainGreyLighter.withValues(
                              alpha: 0.6,
                            ),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Spacer(),
                        ValueListenableBuilder<bool>(
                          valueListenable: _vm.readFromEditor,
                          builder: (_, value, __) {
                            return Container(
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: value
                                    ? AppColor.mainGreyBlack.withValues(
                                        alpha: 0.3,
                                      )
                                    : AppColor.mainGrey,
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(4),
                                ),
                              ),
                              child: Tooltip(
                                message: 'Use editor code',
                                child: IconButton(
                                  onPressed: () =>
                                      _vm.readFromEditor.value = !value,
                                  icon: Icon(
                                    Icons.edit_note,
                                    color: AppColor.mainGreyLighter,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: AppColor.mainGrey,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(4),
                            ),
                          ),
                          child: Tooltip(
                            message: 'Send message',
                            child: IconButton(
                              onPressed: _sendMessage,
                              icon: Icon(
                                Icons.send,
                                color: AppColor.mainGreyLighter,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
