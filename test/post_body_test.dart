import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sliceofgourmet/core/widgets/post_html.dart';
import 'package:sliceofgourmet/features/recipes/data/recipe.dart';

import 'fixture.dart';

RecipeDetail _withBody(String id) {
  final j = fixtureMap('recipe_$id.json');
  j['content'] = stripRecipeCard(
      '${fixtureMap('post_content_$id.json')['content']['rendered']}');
  return RecipeDetail.fromJson(j);
}

int _count(String hay, String needle) => needle.allMatches(hay).length;

void main() {
  group('stripRecipeCard', () {
    test('drops the card, keeps story and sections after it', () {
      final r = _withBody('3574');
      expect(r.bodyHtml, isNot(contains('sog-recipe')));
      expect(r.bodyHtml, isNot(contains('rc-ingredients')));
      expect(r.bodyHtml, contains('labor of love'));
      expect(r.bodyHtml, contains('Storage and reheating'));
    });
  });

  group('dedupePost', () {
    test('summary that opens the story: top shows the full paragraph once', () {
      final r = _withBody('2640');
      expect(r.intro, startsWith('Aaloo Paratha is my favorite'));
      final parts = dedupePost(r.bodyHtml, intro: r.intro, notes: r.notes);
      expect(parts.intro, startsWith('Aaloo Paratha is my favorite'));
      expect(parts.intro.length, greaterThan(r.intro.length));
      expect(parts.body, isNot(contains('Aaloo Paratha is my favorite')));
      expect(parts.body, contains('What to serve with aaloo paratha'));
    });

    test('a summary that differs from the story leaves both alone', () {
      final r = _withBody('3574');
      final parts = dedupePost(r.bodyHtml, intro: r.intro, notes: r.notes);
      expect(parts.intro, r.intro);
      expect(parts.body, contains('When I was a kid'));
      expect(parts.body, contains('labor of love'));
    });

    test('truncated excerpt is replaced by the paragraph it came from', () {
      const body = '<p>When I was a kid we always ate paya on special '
          'occasions. I would complain endlessly.</p><h2>FAQ</h2><p>Yes.</p>';
      final parts = dedupePost(body,
          intro: 'When I was a kid we always ate paya on special\u2026');
      expect(parts.intro, endsWith('I would complain endlessly.'));
      expect(_count(parts.body, 'When I was a kid'), 0);
      expect(parts.body, contains('FAQ'));
    });

    test('paragraph already inside a longer summary is dropped', () {
      const body = '<p>It truly was a labor of love for the family.</p>'
          '<p>Something new.</p>';
      final parts = dedupePost(body,
          intro: 'My mom made this for hours. It truly was a labor of love '
              'for the family. Now I use an Instant Pot.');
      expect(parts.body, isNot(contains('labor of love')));
      expect(parts.body, contains('Something new.'));
    });

    test('lines repeated in the notes are dropped from the body', () {
      const body = '<h4>Did you make this recipe?</h4>'
          '<p>Take a picture and please tag me at #sliceofgourmet.</p>'
          '<p>Serve hot.</p>';
      final parts = dedupePost(body,
          notes: 'Did you make this recipe? Take a picture and please tag me '
              'at #sliceofgourmet. Thanks!');
      expect(parts.body, isNot(contains('Did you make')));
      expect(parts.body, isNot(contains('Take a picture')));
      expect(parts.body, contains('Serve hot.'));
    });

    test('short intro never swallows body text', () {
      const body = '<p>Paya is great. More text here.</p>';
      final parts = dedupePost(body, intro: 'Paya');
      expect(parts.intro, 'Paya');
      expect(parts.body, contains('Paya is great'));
    });
  });

  testWidgets('YouTube embed shows a watch card', (tester) async {
    Uri? opened;
    const html = '<figure class="wp-block-embed"><div>'
        '<iframe src="https://www.youtube.com/embed/kPdRr5lItkY?feature=oembed"'
        ' title="Masala Milk Bombs"></iframe></div></figure>';
    expect(hasPostContent(html), isTrue);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: PostHtml(html: html, onLink: (u) => opened = u)),
    ));
    expect(find.text('Watch the video'), findsOneWidget);
    expect(find.text('Masala Milk Bombs'), findsOneWidget);
    await tester.tap(find.text('Watch the video'));
    expect(opened.toString(), 'https://www.youtube.com/watch?v=kPdRr5lItkY');
  });
}
