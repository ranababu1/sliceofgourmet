import 'package:html/parser.dart' as html_parser;

/// Removes the recipe card block from a post body. The app already shows
/// the card natively, so only the story and the sections around it remain.
String stripRecipeCard(String html) {
  if (html.isEmpty || !html.contains('sog-recipe')) return html.trim();
  final doc = html_parser.parseFragment(html);
  for (final e in doc.querySelectorAll('section.sog-recipe, .sog-recipe')) {
    e.remove();
  }
  return doc.outerHtml.trim();
}

/// True when [html] has any text or image worth showing.
bool hasPostContent(String? html) {
  if (html == null || html.trim().isEmpty) return false;
  final doc = html_parser.parseFragment(html);
  if (doc.querySelector('img, iframe') != null) return true;
  return (doc.text ?? '').replaceAll('\u00a0', ' ').trim().isNotEmpty;
}

/// What the recipe screen shows: the intro at the top and the post body
/// under "About this recipe", with nothing said twice.
class PostParts {
  const PostParts(this.intro, this.body);
  final String intro;
  final String body;
}

String _norm(String s) => s
    .replaceAll('\u00a0', ' ')
    .toLowerCase()
    .replaceAll(RegExp(r'[\u2018\u2019\u201c\u201d]'), '')
    .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String _plain(String s) =>
    s.replaceAll('\u00a0', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

/// Removes body blocks that repeat what the top of the screen already
/// shows:
/// - a paragraph that starts with the intro (the summary is often the
///   first sentence of the story, the excerpt is its first words) becomes
///   the intro, so the top reads in full and the body skips it
/// - a paragraph already inside the intro
/// - headings and paragraphs repeated in the recipe notes
PostParts dedupePost(String? body, {String intro = '', String notes = ''}) {
  var top = intro.trim();
  if (body == null || body.trim().isEmpty) return PostParts(top, body ?? '');
  final doc = html_parser.parseFragment(body);
  var nIntro =
      _norm(top.replaceAll(RegExp(r'(\u2026|\.\.\.|\[\u2026\])$'), ''));
  final nNotes = _norm(notes);
  var promoted = false;

  for (final e in doc.querySelectorAll('p, h1, h2, h3, h4, h5, h6')) {
    final t = _norm(e.text);
    if (t.isEmpty) continue;
    if (e.localName == 'p' && nIntro.length >= 20) {
      if (!promoted && t.startsWith(nIntro)) {
        top = _plain(e.text);
        nIntro = t;
        promoted = true;
        e.remove();
        continue;
      }
      if (t.length >= 20 && nIntro.contains(t)) {
        e.remove();
        continue;
      }
    }
    if (nNotes.isNotEmpty && t.length >= 12 && nNotes.contains(t)) {
      e.remove();
    }
  }
  return PostParts(top, doc.outerHtml.trim());
}
