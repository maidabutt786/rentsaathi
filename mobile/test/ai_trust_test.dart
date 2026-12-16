import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rentsaathi/core/theme.dart';
import 'package:rentsaathi/models/listing.dart';
import 'package:rentsaathi/widgets/ai_trust.dart';

void main() {
  test('plain-word labels for overall and per-photo verdicts', () {
    expect(aiOverallLabel('verified'), 'Verified');
    expect(aiOverallLabel('suspicious'), 'Suspicious');
    expect(aiOverallLabel('high_risk'), 'High risk');
    expect(aiPhotoLabel(const AiImageResult(label: 'original')), 'Original photo');
    expect(aiPhotoLabel(const AiImageResult(label: 'fake_or_reused')), 'Fake / reused photo');
    expect(
      aiPhotoLabel(const AiImageResult(label: 'fake_or_reused', duplicateOf: 'x', similarity: 0.87)),
      'Duplicate of another listing (87% match)',
    );
  });

  testWidgets('AI card shows score, reasons and the basic-checks warning', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: AiTrustCard(
          ai: const AiAnalysis(
            status: 'done',
            fraudScore: 6.6,
            fraudLabel: 'verified',
            mode: 'bootstrap',
            reasons: ['All photos look original.'],
            images: [AiImageResult(label: 'original')],
          ),
          images: const [],
        ),
      ),
    ));
    expect(find.text('AI trust check'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('6.6 / 100'), findsOneWidget);
    expect(find.text('All photos look original.'), findsOneWidget);
    expect(find.textContaining('Trained model weights not found'), findsOneWidget);
  });

  testWidgets('AI card shows analyzing and error states without hiding the listing', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const Scaffold(body: AiTrustCard(ai: null)),
    ));
    expect(find.textContaining('Analyzing photos'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: AiTrustCard(
          ai: const AiAnalysis(status: 'error', error: 'AI service offline'),
          onRerun: () {},
        ),
      ),
    ));
    expect(find.text('Analysis unavailable'), findsOneWidget);
    expect(find.text('AI service offline'), findsOneWidget);
    expect(find.text('Re-run analysis'), findsOneWidget);
  });
}
