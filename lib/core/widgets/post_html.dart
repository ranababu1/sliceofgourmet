import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import 'network_image.dart';

export '../post_body.dart';

/// Renders WordPress post HTML (paragraphs, headings, lists, images,
/// quotes, links) as native widgets in the app's style.
class PostHtml extends StatefulWidget {
  const PostHtml({super.key, required this.html, this.onLink, this.style});
  final String html;
  final void Function(Uri link)? onLink;

  /// Base paragraph style. Defaults to bodyLarge with relaxed leading.
  final TextStyle? style;

  @override
  State<PostHtml> createState() => _PostHtmlState();
}

const _blockTags = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'ul',
  'ol',
  'figure',
  'img',
  'blockquote',
  'div',
  'section',
  'article',
  'header',
  'footer',
  'hr',
  'table',
  'pre',
  'dl',
};

const _skipTags = {'script', 'style', 'noscript', 'iframe', 'svg', 'form'};

class _PostHtmlState extends State<PostHtml> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final doc = html_parser.parseFragment(widget.html);
    final blocks = _blocks(context, doc.nodes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }

  TextStyle _base(BuildContext context) =>
      widget.style ??
      Theme.of(context).textTheme.bodyLarge!.copyWith(height: 1.6);

  /// Block widgets for a run of sibling nodes. Loose inline nodes are
  /// gathered into paragraphs.
  List<Widget> _blocks(BuildContext context, List<dom.Node> nodes) {
    final out = <Widget>[];
    final inline = <dom.Node>[];

    void flush() {
      if (inline.isEmpty) return;
      final p = _paragraph(context, List.of(inline));
      if (p != null) out.add(p);
      inline.clear();
    }

    for (final n in nodes) {
      if (n is dom.Element) {
        final tag = n.localName ?? '';
        if (tag == 'iframe') {
          flush();
          final v = _video(context, n);
          if (v != null) out.add(v);
          continue;
        }
        if (_skipTags.contains(tag)) continue;
        if (n.classes.contains('sog-recipe')) continue;
        if (_blockTags.contains(tag)) {
          flush();
          out.addAll(_block(context, n));
          continue;
        }
      }
      inline.add(n);
    }
    flush();
    return out;
  }

  List<Widget> _block(BuildContext context, dom.Element e) {
    final cs = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    switch (e.localName) {
      case 'p':
      case 'pre':
        final p = _paragraph(context, e.nodes);
        return p == null ? const [] : [p];
      case 'h1':
      case 'h2':
        return [_heading(context, e, text.headlineSmall, top: 22)];
      case 'h3':
        return [_heading(context, e, text.titleLarge, top: 18)];
      case 'h4':
      case 'h5':
      case 'h6':
        return [
          _heading(
              context,
              e,
              text.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700, color: cs.primary),
              top: 16)
        ];
      case 'ul':
      case 'ol':
        return [_list(context, e, ordered: e.localName == 'ol')];
      case 'img':
        final img = _image(context, e, null);
        return img == null ? const [] : [img];
      case 'figure':
        final imgEl = e.querySelector('img');
        if (imgEl != null) {
          final caption = e.querySelector('figcaption')?.text.trim();
          final img = _image(context, imgEl, caption);
          return img == null ? const [] : [img];
        }
        return _blocks(context, e.nodes);
      case 'blockquote':
        final inner = _blocks(context, e.nodes);
        if (inner.isEmpty) return const [];
        return [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: cs.primary, width: 3)),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: inner),
          )
        ];
      case 'hr':
        return [Divider(height: 32, color: cs.outlineVariant)];
      default:
        return _blocks(context, e.nodes);
    }
  }

  /// YouTube or Vimeo embed as a tappable card (videos play in their app).
  Widget? _video(BuildContext context, dom.Element frame) {
    final src = Uri.tryParse(frame.attributes['src'] ?? '');
    if (src == null || !src.hasScheme) return null;
    final host = src.host.toLowerCase();
    Uri? watch;
    if (host.contains('youtube.com') || host.contains('youtube-nocookie.com')) {
      final segs = src.pathSegments;
      final i = segs.indexOf('embed');
      if (i >= 0 && i + 1 < segs.length) {
        watch = Uri.https('www.youtube.com', '/watch', {'v': segs[i + 1]});
      }
    } else if (host.contains('vimeo.com')) {
      final id = src.pathSegments.isEmpty ? null : src.pathSegments.last;
      if (id != null) watch = Uri.https('vimeo.com', '/$id');
    }
    if (watch == null) return null;
    final title = _clean(frame.attributes['title'] ?? '');
    final cs = Theme.of(context).colorScheme;
    final cb = widget.onLink;
    final link = watch;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Material(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: cb == null ? null : () => cb(link),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Icon(Icons.play_circle_fill_rounded, color: cs.primary, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Watch the video',
                        style: Theme.of(context).textTheme.titleSmall),
                    if (title.isNotEmpty)
                      Text(title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _heading(BuildContext context, dom.Element e, TextStyle? style,
      {required double top}) {
    final t = _clean(e.text);
    if (t.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 6),
      child: Text(t, style: style),
    );
  }

  Widget? _paragraph(BuildContext context, List<dom.Node> nodes,
      {TextStyle? style}) {
    final base = style ?? _base(context);
    final spans = _inline(context, nodes, base);
    if (!_hasText(spans)) return null;
    _trimEdges(spans);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text.rich(TextSpan(style: base, children: spans)),
    );
  }

  Widget _list(BuildContext context, dom.Element e, {required bool ordered}) {
    final cs = Theme.of(context).colorScheme;
    final base = _base(context);
    final items = e.children.where((c) => c.localName == 'li').toList();
    var n = 0;
    final rows = <Widget>[];
    for (final li in items) {
      final nested = li.children
          .where((c) => c.localName == 'ul' || c.localName == 'ol')
          .toList();
      final inlineNodes =
          li.nodes.where((x) => !nested.contains(x)).toList(growable: false);
      final spans = _inline(context, inlineNodes, base);
      if (!_hasText(spans) && nested.isEmpty) continue;
      _trimEdges(spans);
      n++;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 26,
              child: ordered
                  ? Text('$n.',
                      style: base.copyWith(
                          color: cs.primary, fontWeight: FontWeight.w700))
                  : Padding(
                      padding: EdgeInsets.only(
                          top:
                              (base.fontSize ?? 16) * (base.height ?? 1.4) / 2 -
                                  3.5),
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                            color: cs.primary, shape: BoxShape.circle),
                      ),
                    ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_hasText(spans))
                    Text.rich(TextSpan(style: base, children: spans)),
                  for (final l in nested)
                    _list(context, l, ordered: l.localName == 'ol'),
                ],
              ),
            ),
          ],
        ),
      ));
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: rows),
    );
  }

  Widget? _image(BuildContext context, dom.Element img, String? caption) {
    final url = _imageUrl(img);
    if (url == null) return null;
    final w = double.tryParse(img.attributes['width'] ?? '');
    final h = double.tryParse(img.attributes['height'] ?? '');
    final ratio = (w != null && h != null && w > 0 && h > 0) ? w / h : 4 / 3;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: ratio.clamp(0.6, 2.2),
            child: AppNetworkImage(
              url: url,
              borderRadius: BorderRadius.circular(18),
              cacheWidth: (width * dpr).round(),
            ),
          ),
          if (caption != null && caption.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(caption,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }

  static String? _imageUrl(dom.Element img) {
    for (final a in ['data-orig-file', 'data-src', 'src']) {
      final v = img.attributes[a]?.trim();
      if (v != null && v.startsWith('http')) return v;
    }
    final set = img.attributes['srcset'];
    if (set != null && set.isNotEmpty) {
      final last = set.split(',').last.trim().split(' ').first;
      if (last.startsWith('http')) return last;
    }
    return null;
  }

  List<InlineSpan> _inline(
      BuildContext context, List<dom.Node> nodes, TextStyle base,
      {TextStyle? style, Uri? link}) {
    final cs = Theme.of(context).colorScheme;
    final out = <InlineSpan>[];
    for (final n in nodes) {
      if (n is dom.Text) {
        final t =
            n.text.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ');
        if (t.isEmpty) continue;
        out.add(TextSpan(
          text: t,
          style: style,
          recognizer: link == null ? null : _tap(link),
        ));
      } else if (n is dom.Element) {
        final tag = n.localName ?? '';
        if (_skipTags.contains(tag)) continue;
        switch (tag) {
          case 'br':
            out.add(const TextSpan(text: '\n'));
          case 'strong':
          case 'b':
            out.addAll(_inline(context, n.nodes, base,
                style: (style ?? const TextStyle())
                    .copyWith(fontWeight: FontWeight.w700),
                link: link));
          case 'em':
          case 'i':
            out.addAll(_inline(context, n.nodes, base,
                style: (style ?? const TextStyle())
                    .copyWith(fontStyle: FontStyle.italic),
                link: link));
          case 'a':
            final href = Uri.tryParse(n.attributes['href']?.trim() ?? '');
            final usable = href != null &&
                (href.scheme == 'http' ||
                    href.scheme == 'https' ||
                    href.scheme == 'mailto');
            out.addAll(_inline(context, n.nodes, base,
                style: usable
                    ? (style ?? const TextStyle()).copyWith(
                        color: cs.primary,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                        decorationColor: cs.primary.withValues(alpha: 0.4))
                    : style,
                link: usable ? href : link));
          case 'img':
            break; // inline images are rare; block images handle figures
          default:
            out.addAll(
                _inline(context, n.nodes, base, style: style, link: link));
        }
      }
    }
    return out;
  }

  TapGestureRecognizer? _tap(Uri link) {
    final cb = widget.onLink;
    if (cb == null) return null;
    final r = TapGestureRecognizer()..onTap = () => cb(link);
    _recognizers.add(r);
    return r;
  }

  static bool _hasText(List<InlineSpan> spans) =>
      spans.any((s) => s is TextSpan && (s.text ?? '').trim().isNotEmpty);

  /// Drops leading/trailing whitespace and line breaks of a paragraph.
  static void _trimEdges(List<InlineSpan> spans) {
    while (spans.isNotEmpty &&
        spans.first is TextSpan &&
        ((spans.first as TextSpan).text ?? '').trim().isEmpty) {
      spans.removeAt(0);
    }
    while (spans.isNotEmpty &&
        spans.last is TextSpan &&
        ((spans.last as TextSpan).text ?? '').trim().isEmpty) {
      spans.removeLast();
    }
    if (spans.isEmpty) return;
    final f = spans.first as TextSpan;
    spans[0] = TextSpan(
        text: f.text?.trimLeft(),
        style: f.style,
        recognizer: f.recognizer,
        children: f.children);
    final l = spans.last as TextSpan;
    spans[spans.length - 1] = TextSpan(
        text: l.text?.trimRight(),
        style: l.style,
        recognizer: l.recognizer,
        children: l.children);
  }

  static String _clean(String s) =>
      s.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}
