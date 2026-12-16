import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/favorite_service.dart';
import '../services/listing_service.dart';
import '../services/review_service.dart';
import '../services/saved_search_service.dart';
import '../services/visit_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final listingServiceProvider = Provider<ListingService>((ref) => ListingService());
final chatServiceProvider = Provider<ChatService>((ref) => ChatService());
final visitServiceProvider = Provider<VisitService>((ref) => VisitService());
final reviewServiceProvider = Provider<ReviewService>((ref) => ReviewService());
final favoriteServiceProvider = Provider<FavoriteService>((ref) => FavoriteService());
final savedSearchServiceProvider = Provider<SavedSearchService>((ref) => SavedSearchService());
