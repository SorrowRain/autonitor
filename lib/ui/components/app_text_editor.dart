import 'package:autonitor/theme/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A multiline editor for literal text. The caller validates and persists the
/// input, and supplies safe messages for errors that may contain private data.
class AppTextEditor extends StatefulWidget {
  const AppTextEditor({
    super.key,
    required this.title,
    required this.cancel,
    required this.accept,
    required this.onSave,
    required this.errorMessage,
    this.initialValue = '',
    this.placeholder,
    this.helper,
    this.emptyError,
    this.style,
    this.copy,
  });

  final String title;
  final String cancel;
  final String accept;
  final String initialValue;
  final String? placeholder;
  final String? helper;
  final String? emptyError;
  final TextStyle? style;
  final String? copy;
  final Future<void> Function(String) onSave;
  final String Function(Object) errorMessage;

  Future<bool?> show(BuildContext context) => AppUi.isIOS
      ? ios.showCupertinoDialog<bool>(context: context, builder: (_) => this)
      : showDialog<bool>(context: context, builder: (_) => this);

  @override
  State<AppTextEditor> createState() => _AppTextEditorState();
}

class _AppTextEditorState extends State<AppTextEditor> {
  late final _controller = TextEditingController(text: widget.initialValue);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || ModalRoute.of(context)?.isCurrent != true) return;
    if (widget.emptyError != null && _controller.text.trim().isEmpty) {
      setState(() => _error = widget.emptyError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_controller.text);
      if (!mounted) return;
      final route = ModalRoute.of(context)!;
      if (route.isCurrent) {
        Navigator.pop(context, true);
      } else if (route.isActive) {
        Navigator.of(context).removeRoute(route, true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = widget.errorMessage(error);
      });
    }
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _controller.text));
    } catch (error) {
      if (mounted) setState(() => _error = widget.errorMessage(error));
    }
  }

  void _cancel() {
    if (!_saving && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (AppUi.isIOS) ...[
          const SizedBox(height: AppMetrics.smallGap),
          ios.CupertinoTextField(
            controller: _controller,
            readOnly: _saving,
            minLines: 4,
            maxLines: 8,
            style: widget.style,
            placeholder: widget.placeholder,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            smartDashesType: SmartDashesType.disabled,
            smartQuotesType: SmartQuotesType.disabled,
          ),
        ] else
          TextField(
            controller: _controller,
            readOnly: _saving,
            minLines: 4,
            maxLines: 8,
            style: widget.style,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: widget.placeholder,
            ),
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            smartDashesType: SmartDashesType.disabled,
            smartQuotesType: SmartQuotesType.disabled,
          ),
        if (widget.helper case final helper?) ...[
          const SizedBox(height: AppMetrics.smallGap),
          Text(helper, style: AppType.footnote),
        ],
        if (_error case final error?) ...[
          const SizedBox(height: AppMetrics.smallGap),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: AppType.footnote.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        ],
      ],
    );
    final accept = _saving
        ? const SizedBox.square(
            dimension: AppMetrics.iconSize,
            child: CircularProgressIndicator.adaptive(),
          )
        : Text(widget.accept);
    return PopScope(
      canPop: !_saving,
      child: AppUi.isIOS
          ? ios.CupertinoAlertDialog(
              title: Text(widget.title),
              content: content,
              actions: [
                if (widget.copy case final copy?)
                  ios.CupertinoDialogAction(
                    onPressed: _saving ? null : _copy,
                    child: Text(copy),
                  ),
                ios.CupertinoDialogAction(
                  onPressed: _saving ? null : _cancel,
                  child: Text(widget.cancel),
                ),
                ios.CupertinoDialogAction(
                  isDefaultAction: true,
                  onPressed: _saving ? null : _save,
                  child: accept,
                ),
              ],
            )
          : AlertDialog(
              title: Text(widget.title),
              content: SingleChildScrollView(child: content),
              actions: [
                if (widget.copy case final copy?)
                  TextButton.icon(
                    onPressed: _saving ? null : _copy,
                    icon: const Icon(
                      Icons.copy,
                      size: AppMetrics.preferenceGlyph,
                    ),
                    label: Text(copy),
                  ),
                TextButton(
                  onPressed: _saving ? null : _cancel,
                  child: Text(widget.cancel),
                ),
                FilledButton(onPressed: _saving ? null : _save, child: accept),
              ],
            ),
    );
  }
}
