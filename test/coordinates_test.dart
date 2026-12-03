import 'package:flutter_test/flutter_test.dart';
import 'package:folio_thesis/models/research_models.dart';
import 'package:folio_thesis/utils/coordinates.dart';

void main() {
  group('Thesis coordinate resolution and approval shifting', () {
    const sampleText =
        'First paragraph shows the baseline results.\n\nThe researchers was observing rapid drift across sensors.';

    test('resolves exact line, column, paragraph, and UTF-16 offsets', () {
      final issues = resolveIssueCoordinates(
        sampleText,
        [
          const RawAiThesisIssue(
            type: 'agreement',
            originalText: 'The researchers was observing',
            suggestedText: 'The researchers were observing',
            explanation: 'Plural subject requires plural auxiliary verb.',
            approximateLine: 3,
          ),
        ],
      );

      expect(issues, hasLength(1));
      final issue = issues.first;
      expect(issue.type, 'agreement');
      expect(issue.coordinates.paragraph, 2);
      expect(issue.coordinates.line, 3);
      expect(issue.coordinates.startCol, 1);
      expect(
        sampleText.substring(
          issue.coordinates.startOffset,
          issue.coordinates.endOffset,
        ),
        'The researchers was observing',
      );
    });

    test('shifts subsequent issue offsets when an earlier fix is approved', () {
      const text = 'We was wrong here.\nLater, they goes home.';
      final issues = resolveIssueCoordinates(
        text,
        [
          const RawAiThesisIssue(
            type: 'agreement',
            originalText: 'We was',
            suggestedText: 'We were',
            explanation: 'Use plural past form.',
            approximateLine: 1,
          ),
          const RawAiThesisIssue(
            type: 'agreement',
            originalText: 'they goes',
            suggestedText: 'they go',
            explanation: 'Use plural present verb.',
            approximateLine: 2,
          ),
        ],
      );

      expect(issues, hasLength(2));
      final approved = applyThesisFixAtIssue(
        text,
        issues,
        issues.first.id,
      );

      expect(approved.nextText, 'We were wrong here.\nLater, they goes home.');
      expect(approved.nextIssues[0].status, 'approved');
      expect(approved.nextIssues[1].status, 'pending');
      expect(
        approved.nextText.substring(
          approved.nextIssues[1].coordinates.startOffset,
          approved.nextIssues[1].coordinates.endOffset,
        ),
        'they goes',
      );

      final reverted = revertThesisFixAtIssue(
        approved.nextText,
        approved.nextIssues,
        approved.nextIssues.first.id,
      );
      expect(reverted.nextText, text);
      expect(reverted.nextIssues[0].status, 'pending');
    });
  });
}
