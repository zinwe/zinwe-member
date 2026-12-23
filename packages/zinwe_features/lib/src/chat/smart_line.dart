import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zinwe_api/zinwe_api.dart';
import 'package:zinwe_ui/zinwe_ui.dart';

import '../files/file_views.dart' show copyAndSay;
import '../files/files_repo.dart';
import 'classify.dart';

/// MB9b smart bubble body (L44): the words with their links, @mentions
/// and task mentions, then the cards: link previews (only when the server
/// gave one), phone / e-mail / sign-in code / address chips, code blocks.
class SmartLine extends ConsumerStatefulWidget {
  const SmartLine({
    required this.smart,
    this.onOpenLink,
    this.onOpenTask,
    super.key,
  });

  final Smart smart;

  /// https / tel / mailto / maps links. Null: links can't open.
  final ValueChanged<Uri>? onOpenLink;
  final ValueChanged<int>? onOpenTask;

  @override
  ConsumerState<SmartLine> createState() => _SmartLineState();
}

class _SmartLineState extends ConsumerState<SmartLine> {
  final Map<String, LinkPreview?> _previews = {};

  /// One recognizer per tappable token, made when the line changes (never
  /// in build, so a tap in flight keeps its recognizer).
  final Map<int, TapGestureRecognizer> _taps = {};

  @override
  void initState() {
    super.initState();
    _makeTaps();
    _askPreviews();
  }

  @override
  void didUpdateWidget(SmartLine old) {
    super.didUpdateWidget(old);
    if (!identical(old.smart, widget.smart)) {
      _makeTaps();
      _askPreviews();
    }
  }

  void _makeTaps() {
    for (final t in _taps.values) {
      t.dispose();
    }
    _taps.clear();
    final tokens = widget.smart.tokens;
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      final href = t.href;
      final id = t.taskId;
      if (href != null) {
        _taps[i] = TapGestureRecognizer()..onTap = () => _open(href);
      } else if (t.kind == SmartTokenKind.task && id != null) {
        _taps[i] = TapGestureRecognizer()
          ..onTap = () => widget.onOpenTask?.call(id);
      }
    }
  }

  void _askPreviews() {
    final files = ref.read(filesRepoProvider);
    for (final c in widget.smart.cards) {
      if (c.kind != SmartCardKind.link || _previews.containsKey(c.url)) {
        continue;
      }
      unawaited(
        files.preview(c.url).then((p) {
          if (mounted && p != null) setState(() => _previews[c.url] = p);
        }),
      );
    }
  }

  @override
  void dispose() {
    for (final t in _taps.values) {
      t.dispose();
    }
    super.dispose();
  }

  void _open(String href) {
    final uri = Uri.tryParse(href);
    final on = widget.onOpenLink;
    if (uri != null && on != null) on(uri);
  }

  @override
  Widget build(BuildContext context) {
    final view = bubbleView(widget.smart, _previews, cards: true);
    final link = ZinweType.chat.copyWith(
      color: ZinweColors.accentText,
      decoration: TextDecoration.underline,
    );
    final spans = <InlineSpan>[];
    final tokens = widget.smart.tokens;
    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      final href = t.href;
      final tap = widget.onOpenLink == null && t.kind != SmartTokenKind.task
          ? null
          : _taps[i];
      switch (t.kind) {
        case SmartTokenKind.url:
          if (view.carded.contains(href)) {
            spans.add(TextSpan(text: t.text));
          } else {
            spans.add(TextSpan(text: t.text, style: link, recognizer: tap));
          }
        case SmartTokenKind.email:
        case SmartTokenKind.phone:
          if (view.chipped.contains('${t.kind.name}${t.text}')) {
            spans.add(TextSpan(text: t.text));
          } else {
            spans.add(TextSpan(text: t.text, style: link, recognizer: tap));
          }
        case SmartTokenKind.mention:
          spans.add(
            TextSpan(
              text: t.text,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: ZinweColors.accentText,
              ),
            ),
          );
        case SmartTokenKind.task:
          final open = widget.onOpenTask != null;
          spans.add(
            TextSpan(
              text: t.text,
              style: open ? link : null,
              recognizer: open ? tap : null,
            ),
          );
        case SmartTokenKind.text:
          spans.add(TextSpan(text: t.text));
      }
    }
    final words = spans.isEmpty
        ? null
        : Text.rich(TextSpan(style: ZinweType.chat, children: spans));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ?words,
        for (final c in view.shown) ...[const SizedBox(height: 6), _card(c)],
      ],
    );
  }

  Widget _card(SmartCard c) => switch (c.kind) {
    SmartCardKind.link => ZinweLinkCard(
      url: c.url,
      title: _previews[c.url]?.title,
      site: _previews[c.url]?.site ?? c.host,
      onTap: widget.onOpenLink == null ? null : () => _open(c.url),
    ),
    SmartCardKind.code => ZinweCodeCard(
      code: c.code,
      onCopy: () => unawaited(copyAndSay(context, c.code)),
    ),
    _ => ZinweSmartChip(
      label: c.label,
      value: c.value,
      big: c.big,
      action: c.actLabel.isEmpty ? null : c.actLabel,
      onAction: c.actHref.isEmpty || widget.onOpenLink == null
          ? null
          : () => _open(c.actHref),
      onCopy: () => unawaited(copyAndSay(context, c.raw)),
    ),
  };
}
