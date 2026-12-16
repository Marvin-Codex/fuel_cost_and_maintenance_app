import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../domain/review.dart';

/// Bottom sheet for reviews - list existing reviews and create new ones
class ReviewSheet extends StatefulWidget {
  const ReviewSheet({
    super.key,
    required this.placeId,
    required this.placeName,
    required this.placeLat,
    required this.placeLng,
    required this.onSubmitReview,
    required this.onLoadReviews,
    required this.onVoteReviewHelpful,
    required this.onGetHelpfulCount,
    required this.onHasUserVotedHelpful,
    required this.currentUserId,
  });

  final String placeId;
  final String placeName;
  final double placeLat;
  final double placeLng;
  final Future<void> Function(Map<String, dynamic>) onSubmitReview;
  final Future<List<MapReview>> Function() onLoadReviews;
  final Future<void> Function(String reviewId, bool helpful) onVoteReviewHelpful;
  final Future<int> Function(String reviewId) onGetHelpfulCount;
  final Future<bool> Function(String reviewId, String userId) onHasUserVotedHelpful;
  final String currentUserId;

  @override
  State<ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<ReviewSheet> {
  final _formKey = GlobalKey<FormState>();
  final _reviewController = TextEditingController();
  int _rating = 5;
  bool _isSubmitting = false;
  bool _visitVerified = false;
  bool _checkingLocation = false;
  final List<MapReview> _reviews = [];
  bool _loadingReviews = true;
  final Map<String, int> _helpfulCounts = {};
  final Map<String, bool> _userVotedHelpful = {};

  @override
  void initState() {
    super.initState();
    _loadReviews();
    _checkVisitVerified();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadReviews() async {
    setState(() => _loadingReviews = true);
    try {
      final reviews = await widget.onLoadReviews();
      if (mounted) {
        setState(() {
          _reviews
            ..clear()
            ..addAll(reviews);
          _loadingReviews = false;
        });
        // Load vote counts for each review
        for (final review in reviews) {
          _loadVoteData(review.id);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _loadingReviews = false);
    }
  }

  Future<void> _loadVoteData(String reviewId) async {
    try {
      final count = await widget.onGetHelpfulCount(reviewId);
      final voted = await widget.onHasUserVotedHelpful(reviewId, widget.currentUserId);
      if (mounted) {
        setState(() {
          _helpfulCounts[reviewId] = count;
          _userVotedHelpful[reviewId] = voted;
        });
      }
    } catch (_) {}
  }

  Future<void> _checkVisitVerified() async {
    setState(() => _checkingLocation = true);
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      // Check if user is within 100m of place location
      final distance = Geolocator.distanceBetween(
        widget.placeLat,
        widget.placeLng,
        position.latitude,
        position.longitude,
      );
      setState(() {
        _visitVerified = distance <= 100; // Auto-verify if within 100m
        _checkingLocation = false;
      });
    } catch (e) {
      setState(() => _checkingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Text(
                      'Reviews for ${widget.placeName}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content
              Expanded(
                child: _loadingReviews
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        children: [
                          // Existing reviews
                          if (_reviews.isNotEmpty) ...[
                            const Text('Recent Reviews',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            ..._reviews.map((review) => _ReviewCard(
                            review: review,
                            helpfulCount: _helpfulCounts[review.id] ?? 0,
                            userVotedHelpful: _userVotedHelpful[review.id],
                            onVote: (helpful) => _handleVote(review.id, helpful),
                          )),
                            const SizedBox(height: 24),
                          ] else ...[
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.rate_review_outlined,
                                      size: 48,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'No reviews yet',
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Be the first to review this place!',
                                      style: Theme.of(context)
                                          .textTheme.bodyMedium
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                          // Write review form
                          const Text('Write a Review',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Rating
                                const Text('Your Rating'),
                                const SizedBox(height: 8),
                                Row(
                                  children: List.generate(5, (index) {
                                    return IconButton(
                                      icon: Icon(
                                        index < _rating
                                            ? Icons.star
                                            : Icons.star_border,
                                        color: Colors.amber,
                                        size: 32,
                                      ),
                                      onPressed: () =>
                                          setState(() => _rating = index + 1),
                                    );
                                  }),
                                ),
                                const SizedBox(height: 16),
                                // Review text
                                TextFormField(
                                  controller: _reviewController,
                                  decoration: const InputDecoration(
                                    labelText: 'Your Review',
                                    hintText:
                                        'Share your experience...',
                                    border: OutlineInputBorder(),
                                  ),
                                  maxLines: 4,
                                  validator: (value) =>
                                      value?.isEmpty ?? true
                                          ? 'Please write a review'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                // Verified visit checkbox
                                Row(
                                  children: [
                                    Checkbox(
                                      value: _visitVerified,
                                      onChanged: _checkingLocation
                                          ? null
                                          : (value) {
                                              setState(
                                                  () => _visitVerified = value!);
                                            },
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Verified Visit',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w500,
                                                ),
                                          ),
                                          Text(
                                            _checkingLocation
                                                ? 'Checking location...'
                                                : _visitVerified
                                                    ? 'GPS confirms you were at this place'
                                                    : 'Check to confirm you visited this place (GPS verification)',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!_visitVerified && !_checkingLocation)
                                      TextButton(
                                        onPressed: _checkVisitVerified,
                                        child: const Text('Verify Location'),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 24),
                                // Submit button
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: _isSubmitting
                                        ? null
                                        : _submitReview,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                                strokeWidth: 2),
                                          )
                                        : const Text('Submit Review'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _submitReview() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final payload = {
        'rating': _rating,
        'reviewText': _reviewController.text.trim(),
        'visitedVerified': _visitVerified,
      };

      await widget.onSubmitReview(payload);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleVote(String reviewId, bool helpful) async {
    // Optimistic update
    setState(() {
      if (helpful) {
        _helpfulCounts[reviewId] = (_helpfulCounts[reviewId] ?? 0) + 1;
      }
      _userVotedHelpful[reviewId] = helpful;
    });

    try {
      await widget.onVoteReviewHelpful(reviewId, helpful);
    } catch (e) {
      // Revert on error
      setState(() {
        _userVotedHelpful.remove(reviewId);
        if (helpful) {
          _helpfulCounts[reviewId] = (_helpfulCounts[reviewId] ?? 1) - 1;
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error voting: $e')),
        );
      }
    }
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.helpfulCount,
    required this.userVotedHelpful,
    required this.onVote,
  });

  final MapReview review;
  final int helpfulCount;
  final bool? userVotedHelpful;
  final ValueChanged<bool> onVote;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: Text(
                    review.userId.isNotEmpty
                        ? review.userId[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      color: Theme.of(context)
                          .colorScheme
                          .onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review.userId,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                      Row(
                        children: [
                          ...List.generate(5, (index) {
                            return Icon(
                              index < review.rating
                                  ? Icons.star
                                  : Icons.star_border,
                              color: Colors.amber,
                              size: 16,
                            );
                          }),
                          const SizedBox(width: 8),
                          if (review.visitedVerified)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: Colors.green),
                              ),
                              child: const Text(
                                'Verified Visit',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.green,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Text(
                  _formatDate(review.createdAt),
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
            if (review.reviewText.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(review.reviewText),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                _VoteButton(
                  icon: Icons.thumb_up,
                  count: helpfulCount,
                  isSelected: userVotedHelpful == true,
                  onTap: () => onVote(true),
                ),
                const SizedBox(width: 16),
                _VoteButton(
                  icon: Icons.thumb_down,
                  count: 0,
                  isSelected: userVotedHelpful == false,
                  onTap: () => onVote(false),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({
    required this.icon,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(
              count.toString(),
              style: TextStyle(
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}