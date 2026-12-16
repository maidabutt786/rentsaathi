import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/theme.dart';
import '../models/listing.dart';
import 'brand.dart';

String aiOverallLabel(String fraudLabel) {
  return switch (fraudLabel) {
    'verified' => 'Verified',
    'suspicious' => 'Suspicious',
    'high_risk' => 'High risk',
    _ => 'Checked',
  };
}

String aiPhotoLabel(AiImageResult? result) {
  if (result == null) return 'Checking…';
  if (result.isOriginal) return 'Original photo';
  if (result.duplicateOf != null && result.duplicateOf!.isNotEmpty) {
    return 'Duplicate of another listing (${(result.similarity * 100).toStringAsFixed(0)}% match)';
  }
  return 'Fake / reused photo';
}

class AiTrustCard extends StatelessWidget {
  const AiTrustCard({super.key, required this.ai, this.images = const [], this.onRerun, this.rerunning = false});

  final AiAnalysis? ai;
  final List<String> images;
  final VoidCallback? onRerun;
  final bool rerunning;

  @override
  Widget build(BuildContext context) {
    final analysis = ai;
    if (analysis == null || analysis.isPending) {
      return _shell(
        child: const Row(
          children: [
            SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 10),
            Expanded(child: Text('Analyzing photos… The listing stays visible while the check runs.')),
          ],
        ),
      );
    }
    if (analysis.isError) {
      return _shell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Analysis unavailable', style: TextStyle(fontWeight: FontWeight.w800, color: danger)),
            const SizedBox(height: 4),
            Text(analysis.error?.isNotEmpty == true ? analysis.error! : 'The image service did not answer.', style: const TextStyle(color: muted)),
            if (onRerun != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: rerunning ? null : onRerun,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(rerunning ? 'Re-running…' : 'Re-run analysis'),
              ),
            ],
          ],
        ),
      );
    }

    final label = aiOverallLabel(analysis.fraudLabel);
    final color = switch (analysis.fraudLabel) {
      'verified' => success,
      'suspicious' => warning,
      'high_risk' => danger,
      _ => muted,
    };

    return _shell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user_outlined, color: crimson, size: 20),
              const SizedBox(width: 8),
              const Expanded(child: Text('AI trust check', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              StatusPill(label: label, color: color),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: (analysis.fraudScore.clamp(0, 100)) / 100,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFF1E7E1),
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text('${analysis.fraudScore.toStringAsFixed(1)} / 100', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${analysis.isTrained ? 'Trained image model' : 'Basic checks'}'
            '${analysis.modelVersion.isNotEmpty ? ' · ${analysis.modelVersion}' : ''}',
            style: const TextStyle(color: muted, fontSize: 11),
          ),
          if (!analysis.isTrained)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Trained model weights not found: using basic checks only.', style: TextStyle(color: warning, fontSize: 11)),
            ),
          if (analysis.reasons.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...analysis.reasons.take(5).map((reason) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• ', style: TextStyle(color: crimson)),
                      Expanded(child: Text(reason, style: const TextStyle(fontSize: 12, color: muted))),
                    ],
                  ),
                )),
          ],
          if (analysis.duplicateOf != null && analysis.duplicateOf!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Duplicate of another listing (${(analysis.duplicateSimilarity * 100).toStringAsFixed(0)}% match)',
                style: const TextStyle(color: danger, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          if (images.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text('Photo by photo', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 6),
            SizedBox(
              height: 132,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final result = index < analysis.images.length ? analysis.images[index] : null;
                  return AiPhotoVerdict(url: images[index], result: result);
                },
              ),
            ),
          ],
          if (analysis.analyzedAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Checked ${DateFormat('d MMM yyyy, h:mm a').format(analysis.analyzedAt!.toLocal())}',
                style: const TextStyle(color: muted, fontSize: 10),
              ),
            ),
          if (onRerun != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: rerunning ? null : onRerun,
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(rerunning ? 'Re-running…' : 'Re-run analysis'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _shell({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: child,
    );
  }
}

class AiPhotoVerdict extends StatelessWidget {
  const AiPhotoVerdict({super.key, required this.url, this.result});

  final String url;
  final AiImageResult? result;

  @override
  Widget build(BuildContext context) {
    final original = result?.isOriginal ?? false;
    final color = result == null ? muted : (original ? success : danger);
    final label = aiPhotoLabel(result);
    return SizedBox(
      width: 106,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: url,
              width: 106,
              height: 78,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(
                width: 106,
                height: 78,
                color: const Color(0xFFF6ECE7),
                child: const Icon(Icons.broken_image_outlined, size: 18),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
          if (result != null && !original && result!.reasons.isNotEmpty)
            Text(result!.reasons.first, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 9)),
        ],
      ),
    );
  }
}
