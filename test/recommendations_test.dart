import 'package:codlingo/domain/entities/issue_pick.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('IssuePick', () {
    test('reads the kind and the reason for each issue', () {
      final picks = IssuePick.fromRecommendations([
        {
          'repo_full_name': 'acme/widgets',
          'repo_url': 'https://github.com/acme/widgets',
          'repo_language': 'Python',
          'repo_stars': 800,
          'match_reason': 'Written in Python, your main language.',
          'issues': [
            {
              'issue_number': 11,
              'title': 'Export as CSV',
              'url': 'https://github.com/acme/widgets/issues/11',
              'labels': ['enhancement', 'help wanted'],
              'kind': 'feature',
              'why': 'Maintainers labeled it "help wanted".',
              'suggested_action': 'Build this feature',
            },
          ],
        },
      ]);

      expect(picks, hasLength(1));
      final pick = picks.single;
      expect(pick.kind, 'feature');
      expect(pick.why, 'Maintainers labeled it "help wanted".');
      expect(pick.suggestedAction, 'Build this feature');
      expect(pick.matchReason, 'Written in Python, your main language.');

      // The started issue is stored as JSON, so the new fields have to survive it.
      final restored = IssuePick.fromJson(pick.toJson());
      expect(restored.kind, 'feature');
      expect(restored.why, pick.why);
    });

    test('older saved picks without a kind still load', () {
      final pick = IssuePick.fromJson({
        'repo_full_name': 'acme/widgets',
        'issue_number': 3,
        'title': 'Old pick',
        'url': 'https://github.com/acme/widgets/issues/3',
      });
      expect(pick.kind, 'task');
      expect(pick.why, '');
    });
  });
}
